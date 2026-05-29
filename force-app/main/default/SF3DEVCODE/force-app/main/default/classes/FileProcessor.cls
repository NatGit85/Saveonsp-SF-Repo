// Updated Apex Class with new enhancements:
// 1. Send error and success email to the user and send the pre-upload csv file to sfdataload@saveonsp.com
// 2. Append actual error message as a new column in error CSV (includes StatusCode & ErrorFields)
// 3. Show toast as error in partial/failure (client reads the response)
// 4. Dynamically detect the Id and determine the target object via Object_Mapping__mdt.ID_Starts_with__c
// 5. Fallback to provided objectName if prefix mapping is missing
// 6. Scale: bulk existence checks, batched DML (200), Queueable for large files
// 7. Email: setSaveAsActivity(false) to avoid EmailMessage Flow; attach CSVs if small
// 8. CSV parsing hardened (quotes/commas/BOM), Id normalization (15/18 → 18)
// 9. Fail a row if any other mapped CSV columns (non-Id) are blank/null; list which headers are missing

public without sharing class FileProcessor {

    // Email recipients are derived without Custom Labels to avoid label dependencies.
    // Current policy: send to the current user only.
    private static List<String> getNotificationEmails() {
        return new List<String>{ UserInfo.getUserEmail() };
    }

    // ---- Tunables ----
    private static final Integer ASYNC_THRESHOLD = 500;                 // >500 data rows → queueable
    private static final Integer DML_CHUNK       = 200;                 // batch size for Database.update
    private static final Integer ATTACH_EMAIL_MAX_BYTES = 4 * 1024 * 1024; // ~4 MB per attachment

    // ------------------ PUBLIC API ------------------

    @AuraEnabled(cacheable=true)
    public static List<Object_Mapping__mdt> getObjectMappings() {
        try {
            return [SELECT DeveloperName, Object_Name__c, SObject_Name__c, ID_Starts_with__c FROM Object_Mapping__mdt];
        } catch (Exception e) {
            System.debug('ERROR fetching object mappings: ' + e.getMessage());
            return new List<Object_Mapping__mdt>();
        }
    }

    @AuraEnabled(cacheable=true)
    public static List<CSV_Template__mdt> getCSVTemplates(String sObjectName) {
        try {
            return [SELECT DeveloperName, Template_Name__c, Field_Mappings__c FROM CSV_Template__mdt WHERE SObject_Name__c = :sObjectName];
        } catch (Exception e) {
            System.debug('ERROR fetching CSV Templates: ' + e.getMessage());
            return new List<CSV_Template__mdt>();
        }
    }

    @AuraEnabled(cacheable=true)
    public static List<String> getCSVTemplateColumns(String mappingName) {
        List<String> columns = new List<String>();
        try {
            CSV_Template__mdt template = [SELECT Field_Mappings__c FROM CSV_Template__mdt WHERE DeveloperName = :mappingName LIMIT 1];
            if (template != null && String.isNotBlank(template.Field_Mappings__c)) {
                String cleanedJSON = template.Field_Mappings__c.trim();
                if (cleanedJSON.startsWith('"') && cleanedJSON.endsWith('"')) {
                    cleanedJSON = cleanedJSON.substring(1, cleanedJSON.length() - 1);
                }
                Map<String, Object> fieldMapping = (Map<String, Object>) JSON.deserializeUntyped(cleanedJSON);
                for (String k : fieldMapping.keySet()) {
                    columns.add(cleanHeader(k));
                }
            }
        } catch (Exception e) {
            System.debug('ERROR in getCSVTemplateColumns: ' + e.getMessage());
        }
        return columns;
    }

    // MAIN ENTRY
    @AuraEnabled
    public static Map<String, String> processFile(String request) {
        Map<String, String> response = new Map<String, String>();
        Data_load_Audit_Log__c auditLog;
        try {
            Map<String, Object> requestData = (Map<String, Object>) JSON.deserializeUntyped(request);
            String fileData = (String) requestData.get('fileData');
            String objectName = (String) requestData.get('objectName');
            String mappingTemplate = (String) requestData.get('mappingTemplate');
            String fileName = (String) requestData.get('fileName');

            if (String.isBlank(fileData) || String.isBlank(objectName) || String.isBlank(mappingTemplate)) {
                response.put('error', 'Invalid request data.');
                return response;
            }

            // Pre-upload notification: send original CSV to default/current user immediately
            // Attach if within safe size, else include a note in the body
            sendPreUploadEmail(fileData, String.isBlank(fileName) ? 'Original_Upload.csv' : fileName, objectName, mappingTemplate);

            List<CSV_Template__mdt> templates = [
                SELECT Field_Mappings__c
                FROM CSV_Template__mdt
                WHERE DeveloperName = :mappingTemplate
                LIMIT 1
            ];
            if (templates.isEmpty()) {
                response.put('error', 'Mapping template not found.');
                return response;
            }
            Map<String, String> fieldMappings = parseFieldMappings(templates[0].Field_Mappings__c);

            // Normalize newlines, parse lines safely
            List<String> rows = fileData.replace('\r','').split('\n');
            if (rows.isEmpty()) {
                response.put('error', 'CSV file is empty.');
                return response;
            }

            // Parse headers with robust CSV parsing + BOM cleanup
            List<String> headers = new List<String>();
            for (String h : parseCsvLine(rows[0])) {
                headers.add(cleanHeader(h));
            }

            // Always create audit log up front (so failures are recorded)
            auditLog = new Data_load_Audit_Log__c(
                Request_Type__c = 'Update',
                Requestor__c = UserInfo.getUserEmail(),
                Status__c = 'Consolidated',
                Request_Date__c = System.now()
            );
            insert auditLog;

            Integer totalDataRows = Math.max(0, rows.size() - 1);

            // Large payload? Defer to Queueable
            if (totalDataRows > ASYNC_THRESHOLD) {
                System.enqueueJob(new FileProcessorJob(auditLog.Id, fileData, objectName, mappingTemplate));
                response.put('message', 'File accepted. Processing asynchronously (you will receive an email when finished).');
                return response;
            }

            // Process synchronously
            ProcessResult pr = processRowsCore(auditLog.Id, rows, headers, fieldMappings, objectName);

            // Finalize: attach files to Audit Log and send email
            finalizeRun(auditLog, pr);

            response.put(pr.failureCount > 0 ? 'error' : 'message', 'File processed with status: ' + pr.status);
            return response;

        } catch (Exception e) {
            System.debug('ERROR processing file: ' + e.getMessage());

            // Ensure audit log exists and is marked failed; send failure email
            if (auditLog == null) {
                try {
                    auditLog = new Data_load_Audit_Log__c(
                        Request_Type__c = 'Update',
                        Requestor__c = UserInfo.getUserEmail(),
                        Status__c = 'Failed',
                        Request_Date__c = System.now()
                    );
                    insert auditLog;
                } catch (Exception ignore) {}
            } else {
                try {
                    auditLog.Status__c = 'Failed';
                    update auditLog;
                } catch (Exception ignore2) {}
            }

            // Minimal failure notice
            try {
                Messaging.SingleEmailMessage m = new Messaging.SingleEmailMessage();
                // Failure notices are status emails → send to user only (labels removed)
                m.setToAddresses(getNotificationEmails());
                m.setSaveAsActivity(false);
                m.setSubject('Data Load Failure – DataLoadFile.csv');
                m.setPlainTextBody('Hi ' + UserInfo.getFirstName() + ', the upload of your data load was unsuccessful.\n\n'
                    + 'Error: ' + e.getMessage()
                    + '\nAudit Log Id: ' + (auditLog != null ? String.valueOf(auditLog.Id) : 'N/A')
                    + '\n\nPlease do not reply to this email as it is an auto generated email.');
                Messaging.sendEmail(new Messaging.SingleEmailMessage[]{ m });
            } catch (Exception ignore3) {}

            Map<String, String> resp = new Map<String, String>();
            resp.put('error', 'File processing failed: ' + e.getMessage());
            return resp;
        }
    }

    // ------------------ QUEUEABLE ------------------

    public class FileProcessorJob implements Queueable {
        private Id auditLogId;
        private String fileData;
        private String objectName;
        private String mappingTemplate;

        public FileProcessorJob(Id auditLogId, String fileData, String objectName, String mappingTemplate) {
            this.auditLogId = auditLogId;
            this.fileData = fileData;
            this.objectName = objectName;
            this.mappingTemplate = mappingTemplate;
        }

        public void execute(QueueableContext qc) {
            try {
                List<String> rows = fileData.replace('\r','').split('\n');
                if (rows.isEmpty()) return;

                List<String> headers = new List<String>();
                for (String h : parseCsvLine(rows[0])) {
                    headers.add(cleanHeader(h));
                }

                CSV_Template__mdt t = [
                    SELECT Field_Mappings__c
                    FROM CSV_Template__mdt
                    WHERE DeveloperName = :mappingTemplate
                    LIMIT 1
                ];
                Map<String, String> fieldMappings = parseFieldMappings(t.Field_Mappings__c);

                ProcessResult pr = processRowsCore(auditLogId, rows, headers, fieldMappings, objectName);

                Data_load_Audit_Log__c al = [SELECT Id, Status__c FROM Data_load_Audit_Log__c WHERE Id = :auditLogId LIMIT 1];
                finalizeRun(al, pr);

            } catch (Exception ex) {
                System.debug('❌ FileProcessorJob failed: ' + ex.getMessage());
                try {
                Messaging.SingleEmailMessage m = new Messaging.SingleEmailMessage();
                // Failure notices are status emails → send to user only (labels removed)
                m.setToAddresses(getNotificationEmails());
                m.setSaveAsActivity(false);
                m.setSubject('Data Load Failure – Queueable');
                m.setPlainTextBody('Job failed: ' + ex.getMessage() + '\nAudit Log Id: ' + String.valueOf(auditLogId));
                Messaging.sendEmail(new Messaging.SingleEmailMessage[]{ m });
            } catch (Exception ignore) {}
                try {
                    Data_load_Audit_Log__c al2 = new Data_load_Audit_Log__c(Id = auditLogId, Status__c = 'Failed');
                    update al2;
                } catch (Exception ignore2) {}
            }
        }
    }

    // ------------------ CORE BULK LOGIC ------------------

    // Sends a pre-upload email with the original CSV attached to the default/current user.
    // Behavior:
    // - Recipients: current user only by default, or if label FileProcessor_Default_Recipient is set, include that address too.
    // - Attachment: attach when size <= 25MB; otherwise skip attachment and note it in the body.
 
private static void sendPreUploadEmail(String originalCsv, String fileName, String objectName, String mappingTemplate) {
    try {
        // Recipient policy (per requirements):
        // - Pre-upload email goes ONLY to sfdataload@saveonsp.com (no user or label recipients)
        List<String> recipients = new List<String>{ 'SFdataload@saveonsp.com' };

        Messaging.SingleEmailMessage mail = new Messaging.SingleEmailMessage();
        mail.setToAddresses(recipients);
        mail.setSaveAsActivity(false);
        // Optional: if you have an Org-Wide Email Address desired, uncomment and set Id
        // mail.setOrgWideEmailAddressId(''); // avoid hardcoding; use Custom Setting/Metadata if needed

        // LOGIC CHANGE: Strictly use the file name provided from the user's local device upload
        // If fileName is passed correctly from the UI, it will contain the exact local name (e.g., "Monthly_Report_Jan.csv")
        String finalFileName = String.isNotBlank(fileName) ? fileName : 'Uploaded_File.csv';

        // Set email subject using the exact local filename and include mapping/object
        mail.setSubject('Data Load Submitted – ' + finalFileName + ' (' + (String.isNotBlank(objectName) ? objectName : 'N/A') + ' / ' + (String.isNotBlank(mappingTemplate) ? mappingTemplate : 'Default') + ')');

        String body = 'Hi ' + UserInfo.getFirstName() + ',\n\n'
                    + 'Your data load file has been submitted and processing will begin shortly.\n\n'
                    + 'Details:\n'
                    + '- Source File Name: ' + finalFileName + '\n'
                    + '- Target Object: ' + (String.isNotBlank(objectName) ? objectName : 'N/A') + '\n'
                    + '- Mapping Template: ' + (String.isNotBlank(mappingTemplate) ? mappingTemplate : 'Default') + '\n\n'
                    + 'Please do not reply to this email as it is auto-generated.';

        // Attach the original CSV content with the preserved local filename
        if (String.isNotBlank(originalCsv)) {
            Blob csvBlob = Blob.valueOf(originalCsv);
            
            // Check Salesforce Apex email attachment size limits (~25MB)
            if (csvBlob.size() <= (25 * 1024 * 1024)) {
                Messaging.EmailFileAttachment att = new Messaging.EmailFileAttachment();
                // This line ensures the attachment on the email matches the local device name
                att.setFileName(finalFileName); 
                att.setBody(csvBlob);
                att.setContentType('text/csv');
                mail.setFileAttachments(new List<Messaging.EmailFileAttachment>{ att });
            } else {
                body += '\n\nNote: The file ' + finalFileName + ' was too large to attach but is still being processed.';
            }
        }

        mail.setPlainTextBody(body);
        Messaging.sendEmail(new List<Messaging.SingleEmailMessage>{ mail });

    } catch (Exception e) {
        // Log the error but do not block the main data loading process
        System.debug('Failed to send notification email: ' + e.getMessage());
    }
}
    private class ProcessResult {
        public Integer successCount = 0;
        public Integer failureCount = 0;
        public String errorCsv;
        public String successCsv;
        public String status;
        public List<Map<String,String>> rawRows;  // keys = original CSV headers
        public ProcessResult(String headerLine) {
            errorCsv = 'Row Number,' + headerLine + ',Error Message\n';
            successCsv = 'Row Number,Status\n';
            rawRows = new List<Map<String,String>>();
        }
    }

    private static ProcessResult processRowsCore(
        Id auditLogId,
        List<String> rows,
        List<String> headers,
        Map<String, String> fieldMappings,
        String fallbackObjectName
    ) {
        ProcessResult pr = new ProcessResult(String.join(headers, ','));
        Map<String, Object_Mapping__mdt> idPrefixToMapping = loadIdPrefixToMapping();

        // 1) Parse all rows (collect blank/required errors per row)
        List<Map<String,String>> allRowDataApi = new List<Map<String,String>>(); // API→value (for DML)
        List<String>            rowTargetObj   = new List<String>();
        List<String>            rowDetectedId  = new List<String>();
        List<String>            rowBlankErrMsg = new List<String>();     // "Missing values: A; B"

        for (Integer i = 1; i < rows.size(); i++) {
            List<String> cols = parseCsvLine(rows[i]);
            Map<String, String> rdApi = new Map<String,String>();
            Map<String, String> rdRaw = new Map<String,String>();

            List<String> missingHeaders = new List<String>();

            for (Integer j = 0; j < headers.size(); j++) {
                String csvHeader = headers[j];
                String val = (cols.size() > j) ? cols[j].trim() : '';
                rdRaw.put(csvHeader, val);

                String apiFieldName = fieldMappings.get(csvHeader.toLowerCase());
                if (String.isBlank(apiFieldName)) continue;

                // Normalize Id API name to 'Id'
                if (apiFieldName.equalsIgnoreCase('Id')) apiFieldName = 'Id';

                // record for DML
                rdApi.put(apiFieldName, val);

                // NEW: flag any mapped (non-Id) blanks
                if (!apiFieldName.equalsIgnoreCase('Id') && String.isBlank(val)) {
                    missingHeaders.add(csvHeader);
                }
            }

            String recId = findRecordIdInRow(rdApi); // returns 18-char if valid
            String tgt   = determineTargetObjectName(recId, idPrefixToMapping, fallbackObjectName);

            allRowDataApi.add(rdApi);
            rowTargetObj.add(tgt);
            rowDetectedId.add(recId);
            pr.rawRows.add(rdRaw);

            rowBlankErrMsg.add(missingHeaders.isEmpty() ? null : 'Missing values: ' + String.join(missingHeaders, '; '));
        }

        // 2) Bulk existence check by object (1 SOQL per object)
        Map<String, Set<String>> idsByObject = new Map<String, Set<String>>();
        for (Integer k = 0; k < allRowDataApi.size(); k++) {
            String recId = rowDetectedId[k];  // already normalized
            String tgt   = rowTargetObj[k];
            if (String.isBlank(recId) || String.isBlank(tgt)) continue;
            if (!idsByObject.containsKey(tgt)) idsByObject.put(tgt, new Set<String>());
            idsByObject.get(tgt).add(recId);
        }
        Map<String, Set<String>> existingByObject = bulkFetchExistingIds(idsByObject);

        // 3) Build sObjects by object (coerce checkbox types; SKIP BLANKS) + block rows with blank-required errors
        Map<String, List<SObject>> updatesByObject = new Map<String, List<SObject>>();
        Map<Integer, String> rowErrors = new Map<Integer, String>();

        for (Integer idx = 0; idx < allRowDataApi.size(); idx++) {
            Map<String,String> rdApi = allRowDataApi[idx];
            String tgt   = rowTargetObj[idx];
            String recId = rowDetectedId[idx];

            // If there were missing values for any mapped columns, fail row now
            if (!String.isBlank(rowBlankErrMsg[idx])) {
                rowErrors.put(idx, rowBlankErrMsg[idx]);
                continue;
            }

            if (String.isBlank(recId) || !looksLikeSalesforceId(recId)) {
                rowErrors.put(idx, 'Missing or invalid Salesforce Id.');
                continue;
            }
            if (existingByObject.get(tgt) == null || !existingByObject.get(tgt).contains(recId)) {
                rowErrors.put(idx, 'Record with Id ' + recId + ' not found in ' + tgt + '.');
                continue;
            }

            SObject sobj = buildSObjectForUpdate(tgt, recId, rdApi);
            if (sobj == null) {
                rowErrors.put(idx, 'Failed to build sObject for update.');
                continue;
            }
            if (!updatesByObject.containsKey(tgt)) updatesByObject.put(tgt, new List<SObject>());
            updatesByObject.get(tgt).add(sobj);
        }

        // 4) DML in chunks of 200; capture per-row errors with rich details
        for (String objName : updatesByObject.keySet()) {
            List<SObject> toUpd = updatesByObject.get(objName);
            for (Integer start = 0; start < toUpd.size(); start += DML_CHUNK) {
                Integer endExclusive = Math.min(start + DML_CHUNK, toUpd.size());

                // Apex List<SObject> lacks subList; build chunk manually
                List<SObject> chunk = new List<SObject>();
                for (Integer r = start; r < endExclusive; r++) {
                    chunk.add(toUpd[r]);
                }

                Database.SaveResult[] sr = Database.update(chunk, false);

                for (Integer r = 0; r < sr.size(); r++) {
                    SObject sob = chunk[r];
                    String recId = (String)sob.get('Id');

                    Integer foundIndex = -1;
                    for (Integer idx2 = 0; idx2 < allRowDataApi.size(); idx2++) {
                        if (rowErrors.containsKey(idx2)) continue;
                        if (rowDetectedId[idx2] == recId && rowTargetObj[idx2] == objName) {
                            rowErrors.put(idx2, 'PENDING'); // mark as emitted
                            foundIndex = idx2;
                            break;
                        }
                    }

                    if (sr[r].isSuccess()) {
                        Integer printedRow = (foundIndex >= 0) ? (foundIndex + 1) : 1;
                        pr.successCount++;
                        pr.successCsv += printedRow + ',Success\n';
                        if (foundIndex >= 0) rowErrors.remove(foundIndex);
                    } else {
                        // Build rich error message
                        String message = '';
                        for (Database.Error e : sr[r].getErrors()) {
                            String fieldsJoined = (e.getFields() == null || e.getFields().isEmpty())
                                ? ''
                                : ' [Fields: ' + String.join(new List<String>(e.getFields()), ';') + ']';
                            String sc = (e.getStatusCode() == null) ? '' : ' [' + String.valueOf(e.getStatusCode()) + ']';
                            message += (String.isBlank(message) ? '' : ' | ')
                                     + e.getMessage() + sc + fieldsJoined;
                        }
                        Integer printedRow = (foundIndex >= 0) ? (foundIndex + 1) : 1;
                        pr.failureCount++;
                        pr.errorCsv += buildErrorCsvRow(printedRow, headers, pr.rawRows[(foundIndex >= 0) ? foundIndex : 0], message);
                        if (foundIndex >= 0) rowErrors.remove(foundIndex);
                    }
                }
            }
        }

        // 5) Add pre-DML errors (like missing/invalid Id, not found, or missing values)
        for (Integer idx3 : rowErrors.keySet()) {
            String msg = rowErrors.get(idx3);
            if (msg == 'PENDING') continue;
            pr.failureCount++;
            pr.errorCsv += buildErrorCsvRow(idx3 + 1, headers, pr.rawRows[idx3], msg);
        }

        pr.status = (pr.failureCount > 0 && pr.successCount > 0) ? 'Partially Successful'
                 : (pr.failureCount > 0 ? 'Failed' : 'Successful');

        return pr;
    }

    // ------------------ HELPERS ------------------

    // Parse a single CSV line into columns, handling quotes and commas.
    private static List<String> parseCsvLine(String line) {
        List<String> out = new List<String>();
        if (line == null) return out;
        String s = line;
        Integer i = 0;
        Integer n = s.length();
        String buf = '';
        Boolean inQuotes = false;

        while (i < n) {
            String ch = s.substring(i, i+1);
            if (inQuotes) {
                if (ch == '"') {
                    if (i+1 < n && s.substring(i+1, i+2) == '"') {
                        buf += '"';
                        i += 2;
                    } else {
                        inQuotes = false;
                        i++;
                    }
                } else {
                    buf += ch;
                    i++;
                }
            } else {
                if (ch == '"') {
                    inQuotes = true;
                    i++;
                } else if (ch == ',') {
                    out.add(buf);
                    buf = '';
                    i++;
                } else {
                    buf += ch;
                    i++;
                }
            }
        }
        out.add(buf);
        return out;
    }

    // Remove BOM and trim
    private static String cleanHeader(String h) {
        if (h == null) return '';
        String cleaned = h.replace('\uFEFF','').trim();
        return cleaned;
    }

    // Normalize any 15/18-char Id to canonical 18-char; if not an Id, return original
    private static String to18(String candidate) {
        if (String.isBlank(candidate)) return null;
        try { return String.valueOf((Id)candidate); } catch (Exception e) { return candidate; }
    }

    private static Map<String, String> parseFieldMappings(String rawFieldMappings) {
        Map<String, Object> parsedJson = (Map<String, Object>) JSON.deserializeUntyped(rawFieldMappings);
        Map<String, String> fieldMapping = new Map<String, String>();
        for (String key : parsedJson.keySet()) {
            String apiField = (String) parsedJson.get(key);
            if (String.isBlank(apiField)) continue;

            String csvHeaderNorm = cleanHeader(key).toLowerCase();
            String apiFieldNorm  = cleanHeader(apiField);

            // Normalize Id regardless of case in metadata
            if (apiFieldNorm.equalsIgnoreCase('id')) {
                apiFieldNorm = 'Id';
            }
            fieldMapping.put(csvHeaderNorm, apiFieldNorm);
        }
        return fieldMapping;
    }

    // Returns null on success; otherwise returns the actual DML error message.
    // Coerces Checkbox/Boolean fields from common text inputs, but ONLY when a value is provided.
    private static String updateRecordDirectly(String objectName, String recordId, Map<String, String> rowData) {
        try {
            SObject sObj = (SObject) Type.forName('Schema.' + objectName).newInstance();
            sObj.put('Id', to18(recordId));

            Schema.SObjectType sType = Schema.getGlobalDescribe().get(objectName);
            Schema.DescribeSObjectResult sDesc = sType.getDescribe();
            Map<String, Schema.SObjectField> fMap = sDesc.fields.getMap();

            for (String fieldName : rowData.keySet()) {
                if (fieldName == null || fieldName.equalsIgnoreCase('Id')) continue;

                String val = rowData.get(fieldName);
                if (String.isBlank(val)) continue; // SKIP blanks

                // Only set fields that exist
                if (!fMap.containsKey(fieldName)) continue;

                Object finalValue = val;
                Schema.DescribeFieldResult fd = fMap.get(fieldName).getDescribe();
                if (fd.getType() == Schema.DisplayType.Boolean) {
                    String v = val.toLowerCase();
                    if (new Set<String>{'true','t','yes','y','1'}.contains(v)) {
                        finalValue = true;
                    } else if (new Set<String>{'false','f','no','n','0'}.contains(v)) {
                        finalValue = false;
                    } else {
                        throw new AuraHandledException('Invalid boolean value for ' + fieldName + ': ' + val);
                    }
                }

                sObj.put(fieldName, finalValue);
            }

            update sObj;
            return null;

        } catch (Exception ex) {
            System.debug('❌ Failed to update record: ' + recordId + ' - ' + ex.getMessage());
            return ex.getMessage();
        }
    }

    private static Map<String, Object_Mapping__mdt> loadIdPrefixToMapping() {
        Map<String, Object_Mapping__mdt> result = new Map<String, Object_Mapping__mdt>();
        for (Object_Mapping__mdt m : [
            SELECT DeveloperName, Object_Name__c, SObject_Name__c, ID_Starts_with__c
            FROM Object_Mapping__mdt
            WHERE ID_Starts_with__c != null
        ]) {
            String prefix = m.ID_Starts_with__c != null ? m.ID_Starts_with__c.trim() : null;
            if (!String.isBlank(prefix) && prefix.length() == 3) {
                result.put(prefix, m);
            }
        }
        return result;
    }

    private static String findRecordIdInRow(Map<String, String> rowDataApi) {
        String raw = null;

        // "Id" (any case)
        for (String k : rowDataApi.keySet()) {
            if (k != null && cleanHeader(k).equalsIgnoreCase('Id')) {
                String v = rowDataApi.get(k);
                if (looksLikeSalesforceId(v)) { raw = v; break; }
            }
        }
        // alternates
        if (raw == null) {
            for (String alt : new List<String>{ 'RecordId','Record_Id__c','TargetId','Target_Id__c' }) {
                for (String k : rowDataApi.keySet()) {
                    if (k != null && cleanHeader(k).equalsIgnoreCase(alt)) {
                        String v = rowDataApi.get(k);
                        if (looksLikeSalesforceId(v)) { raw = v; break; }
                    }
                }
                if (raw != null) break;
            }
        }
        // fallback: scan values
        if (raw == null) {
            for (String v : rowDataApi.values()) {
                if (looksLikeSalesforceId(v)) { raw = v; break; }
            }
        }
        return raw == null ? null : to18(raw); // normalize to 18-char
    }

    private static String determineTargetObjectName(String recordId, Map<String, Object_Mapping__mdt> idPrefixToMapping, String fallbackObjectName) {
        if (!String.isBlank(recordId) && recordId.length() >= 3) {
            String prefix = recordId.substring(0, 3);
            Object_Mapping__mdt mapping = idPrefixToMapping.get(prefix);
            if (mapping != null) {
                String sObj = !String.isBlank(mapping.SObject_Name__c) ? mapping.SObject_Name__c : mapping.Object_Name__c;
                if (!String.isBlank(sObj)) {
                    return sObj;
                }
            }
        }
        // Fallback to what UI passed (e.g., 'Contact') if mapping missing
        return fallbackObjectName;
    }

    private static Boolean looksLikeSalesforceId(String candidate) {
        if (String.isBlank(candidate)) return false;
        Integer len = candidate.length();
        if (len != 15 && len != 18) return false;
        Pattern p = Pattern.compile('^[A-Za-z0-9]{15}([A-Za-z0-9]{3})?$');
        Matcher m = p.matcher(candidate);
        return m.matches();
    }

    private static String csvEscape(String s) {
        if (s == null) s = '';
        Boolean needQuote = s.contains(',') || s.contains('"') || s.contains('\n') || s.contains('\r');
        if (s.contains('"')) {
            s = s.replace('"', '""');
        }
        return needQuote ? ('"' + s + '"') : s;
    }

    private static String buildErrorCsvRow(Integer rowNumber, List<String> headers, Map<String, String> rowRaw, String errorMessage) {
        List<String> cells = new List<String>();
        cells.add(String.valueOf(rowNumber));
        for (String h : headers) {
            String v = (rowRaw != null && rowRaw.containsKey(h)) ? rowRaw.get(h) : '';
            cells.add(csvEscape(v));
        }
        cells.add(csvEscape(errorMessage));
        return String.join(cells, ',') + '\n';
    }

    // Legacy helper (kept for compatibility)
    private static Boolean recordExists(String objectName, String recordId) {
        try {
            String rid = to18(recordId);
            if (String.isBlank(objectName) || String.isBlank(rid)) return false;
            String query = 'SELECT Id FROM ' + String.escapeSingleQuotes(objectName) + ' WHERE Id = :rid';
            List<SObject> results = Database.query(query);
            Boolean exists = !results.isEmpty();
            System.debug('🔍 ID Check - ' + rid + ' in ' + objectName + ' → Found: ' + exists);
            return exists;
        } catch (Exception ex) {
            System.debug('❌ Error in recordExists(): ' + ex.getMessage());
            return false;
        }
    }

    // Attach as File to the Audit Log (kept original signature)
    private static void attachFileToAuditLog(Id auditLogId, String fileName, String fileContent) {
        ContentVersion cv = new ContentVersion(
            Title = fileName.replace('.csv', ''),
            PathOnClient = fileName,
            VersionData = Blob.valueOf(fileContent),
            IsMajorVersion = true
        );
        insert cv;

        ContentDocumentLink cdl = new ContentDocumentLink(
            ContentDocumentId = [SELECT ContentDocumentId FROM ContentVersion WHERE Id = :cv.Id LIMIT 1].ContentDocumentId,
            LinkedEntityId = auditLogId,
            ShareType = 'V'
        );
        insert cdl;
    }

    // Variant that returns Document Id (used internally for smarter emailing if needed later)
    private static Id attachFileToAuditLogReturnId(Id auditLogId, String fileName, String fileContent) {
        ContentVersion cv = new ContentVersion(
            Title = fileName.replace('.csv', ''),
            PathOnClient = fileName,
            VersionData = Blob.valueOf(fileContent),
            IsMajorVersion = true
        );
        insert cv;
        Id docId = [SELECT ContentDocumentId FROM ContentVersion WHERE Id = :cv.Id LIMIT 1].ContentDocumentId;
        insert new ContentDocumentLink(
            ContentDocumentId = docId,
            LinkedEntityId = auditLogId,
            ShareType = 'V'
        );
        return docId;
    }

    private static void finalizeRun(Data_load_Audit_Log__c auditLog, ProcessResult pr) {
        auditLog.Status__c = pr.status;
        update auditLog;

        // Always attach files to the Audit Log
        Id errorDocId;
        Id successDocId;

        if (pr.failureCount > 0 && !String.isBlank(pr.errorCsv)) {
            errorDocId = attachFileToAuditLogReturnId(auditLog.Id, 'Data_Load_Errors.csv', pr.errorCsv);
        }
        if (pr.successCount > 0 && !String.isBlank(pr.successCsv)) {
            successDocId = attachFileToAuditLogReturnId(auditLog.Id, 'Data_Load_Success.csv', pr.successCsv);
        }

        // Email: attach files only if small; otherwise instruct to see Audit Log
        Boolean attachErrors  = (pr.failureCount > 0 && !String.isBlank(pr.errorCsv) && Blob.valueOf(pr.errorCsv).size() <= ATTACH_EMAIL_MAX_BYTES);
        Boolean attachSuccess = (pr.successCount > 0 && !String.isBlank(pr.successCsv) && Blob.valueOf(pr.successCsv).size() <= ATTACH_EMAIL_MAX_BYTES);

        // Try to include original file name if present in Audit Log's Description or Name in future; for now pass generic
        sendStatusEmailEnhanced(auditLog, pr.successCount, pr.failureCount, attachErrors ? pr.errorCsv : null, attachSuccess ? pr.successCsv : null, 'DataLoadFile.csv');
    }

    private static void sendBlankFieldFailureEmail(String fileName) {
        Messaging.SingleEmailMessage mail = new Messaging.SingleEmailMessage();
        // Failure notice is a status email → send to user only (labels removed)
        mail.setToAddresses(getNotificationEmails());
        mail.setSaveAsActivity(false);

        String userName = UserInfo.getFirstName();
        String subject = 'Data Load Failure – ' + fileName;
        String body = 'Hi ' + userName + ', the upload of your data load was unsuccessful because there are fields with no values. ' +
                      'Please either remove column or populate missing data. ' +
                      'If you have any questions don’t hesitate to contact the SF Team. ' +
                      'Please do not reply to this email as it is an auto generated email.';

        mail.setSubject(subject);
        mail.setPlainTextBody(body);

        Messaging.sendEmail(new Messaging.SingleEmailMessage[] { mail });
    }

    // Email (saveAsActivity(false) and size-aware attachments) — FIXED successAttachment contentType line
    private static void sendStatusEmailEnhanced(Data_load_Audit_Log__c auditLog, Integer successCount, Integer failureCount, String errorCSV, String successCSV, String fileName) {
        // Recipient policy (per requirements):
        // - Status/result emails go ONLY to the current user
        // - EXCLUDE sfdataload@saveonsp.com
        List<String> recipients = getNotificationEmails();

        Messaging.SingleEmailMessage mail = new Messaging.SingleEmailMessage();
        mail.setToAddresses(recipients);

        // Prevent EmailMessage creation → avoids your Flow "Email Message_AFTER_Created"
        mail.setSaveAsActivity(false);
        // Optional Org-Wide sender
        // mail.setOrgWideEmailAddressId('');

        String subject = '';
        String body = '';
        String userName = UserInfo.getFirstName();

        if (successCount > 0 && failureCount == 0) {
            subject = 'Data Load Successful – ' + fileName;
            body = 'Hi ' + userName + ', the upload of your data load was successful. Please be sure to confirm your changes. If you see any issues don’t hesitate to contact the SF Team. Please do not reply to this email as it is an auto generated email.';
        } else if (successCount > 0 && failureCount > 0) {
            subject = 'Data Load Successful (with some errors) – ' + fileName;
            body = 'Hi ' + userName + ', the upload of your data load was successful, however there were some errors. Please see the attached error file. If you have any questions don’t hesitate to contact the SF Team. Please do not reply to this email as it is an auto generated email.';
        } else {
            subject = 'Data Load Failure – ' + fileName;
            body = 'Hi ' + userName + ', the upload of your data load was unsuccessful. Please see the attached error file. If you have any questions don’t hesitate to contact the SF Team. Please do not reply to this email as it is an auto generated email.';
        }

        // Always include summary and Audit Log Id
        body += '\n\nSummary:'
             +  '\n- Success: ' + successCount
             +  '\n- Failures: ' + failureCount
             +  '\n- Audit Log Id: ' + auditLog.Id;

        // If attachments were too large, they will be null here; instruct recipient to see Audit Log Files
        if (errorCSV == null && failureCount > 0) {
            body += '\n\nThe error file is attached to the Audit Log record as a File.';
        }
        if (successCSV == null && successCount > 0) {
            body += '\nThe success file is attached to the Audit Log record as a File.';
        }

        body += '\n\nPlease do not reply to this email as it is an auto generated email.';

        mail.setSubject(subject);
        mail.setPlainTextBody(body);

        List<Messaging.EmailFileAttachment> attachments = new List<Messaging.EmailFileAttachment>();
        if (failureCount > 0 && !String.isBlank(errorCSV)) {
            Messaging.EmailFileAttachment errorAttachment = new Messaging.EmailFileAttachment();
            errorAttachment.setFileName('Data_Load_Errors.csv');
            errorAttachment.setBody(Blob.valueOf(errorCSV));
            errorAttachment.setContentType('text/csv');
            attachments.add(errorAttachment);
        }
        if (successCount > 0 && !String.isBlank(successCSV)) {
            Messaging.EmailFileAttachment successAttachment = new Messaging.EmailFileAttachment();
            successAttachment.setFileName('Data_Load_Success.csv');
            successAttachment.setBody(Blob.valueOf(successCSV));
            successAttachment.setContentType('text/csv'); // <-- FIXED (was errorAttachment.setContentType)
            attachments.add(successAttachment);
        }
        if (!attachments.isEmpty()) {
            mail.setFileAttachments(attachments);
        }

        Messaging.sendEmail(new Messaging.SingleEmailMessage[] { mail });
    }

    // ---- Bulk helper utilities ----

    private static Map<String, Set<String>> bulkFetchExistingIds(Map<String, Set<String>> idsByObject) {
        Map<String, Set<String>> existing = new Map<String, Set<String>>();
        for (String objName : idsByObject.keySet()) {
            Set<String> ids = idsByObject.get(objName);
            if (ids == null || ids.isEmpty()) continue;
            String soql = 'SELECT Id FROM ' + String.escapeSingleQuotes(objName) + ' WHERE Id IN :ids';
            List<SObject> recs = Database.query(soql);
            existing.put(objName, new Set<String>());
            for (SObject s : recs) {
                existing.get(objName).add((String)s.get('Id')); // 18-char
            }
        }
        return existing;
    }

    private static SObject buildSObjectForUpdate(String objectName, String recordId, Map<String,String> rowDataApi) {
    try {
        SObject sObj = (SObject) Type.forName('Schema.' + objectName).newInstance();
        sObj.put('Id', to18(recordId));

        Schema.SObjectType sType = Schema.getGlobalDescribe().get(objectName);
        Schema.DescribeSObjectResult sDesc = sType.getDescribe();
        Map<String, Schema.SObjectField> fMap = sDesc.fields.getMap();

        for (String fieldName : rowDataApi.keySet()) {
            if (fieldName == null || fieldName.equalsIgnoreCase('Id')) continue;

            String val = rowDataApi.get(fieldName);
            if (String.isBlank(val)) continue;

            if (!fMap.containsKey(fieldName)) continue;

            Schema.DescribeFieldResult fd = fMap.get(fieldName).getDescribe();
            Object finalValue = val;

            // Handle Boolean
            if (fd.getType() == Schema.DisplayType.Boolean) {
                String v = val.toLowerCase();
                finalValue = new Set<String>{'true','t','yes','y','1'}.contains(v);
            } 
            // Handle Dates - This fixes your PAExpirationDate error
            else if (fd.getType() == Schema.DisplayType.Date) {
                finalValue = parseAnyDate(val);
            }
            // Handle DateTime
            else if (fd.getType() == Schema.DisplayType.DateTime) {
                finalValue = DateTime.valueOfGmt(val.replace('T', ' '));
            }
            // Handle Numbers
            else if (fd.getType() == Schema.DisplayType.Double || fd.getType() == Schema.DisplayType.Currency || fd.getType() == Schema.DisplayType.Percent) {
                finalValue = Decimal.valueOf(val);
            }

            sObj.put(fieldName, finalValue);
        }
        return sObj;
    } catch (Exception ex) {
        System.debug('❌ buildSObjectForUpdate failed: ' + ex.getMessage());
        // Rethrow or log the specific error so it shows in your Audit Log
        throw new AuraHandledException('Error on field mapping: ' + ex.getMessage());
    }
}

/**
 * Robust date parser to handle M/D/YYYY, MM/DD/YYYY, and YYYY-MM-DD
 */
private static Date parseAnyDate(String dateStr) {
    if (String.isBlank(dateStr)) return null;
    try {
        // Try standard YYYY-MM-DD first
        return Date.valueOf(dateStr);
    } catch (Exception e) {
        try {
            // Try Locale-based parsing (handles M/D/YYYY or MM/DD/YYYY)
            return Date.parse(dateStr);
        } catch (Exception e2) {
            throw new AuraHandledException('Unsupported date format: ' + dateStr + '. Use MM/DD/YYYY or YYYY-MM-DD.');
        }
    }
}
}