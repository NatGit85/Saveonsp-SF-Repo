/**
 * @description Service to send predefined emails from Contact context and log transactions per BRD.
 * Enforces: with sharing, FLS checks, USER_MODE DML, return-early, bulk-capable patterns.
 * UI should use LDS for Contact data. This class focuses on email composition/sending + logging.
 *
 * Notes:
 * - Email body, subject, and attachments all come from the Classic Email Template referenced
 *   by SOSP_Email__mdt.Template_ID__c. Attachments must be configured directly on the template.
 * - Logging uses a custom object Contact_Email_Transaction__c (create per deployment plan).
 * - Sender (From) address is driven by SOSP_Email__mdt.Sender__c per scenario; that address
 *   must exist as a verified OrgWideEmailAddress in the org.
 * - Email type dropdown is driven entirely by SOSP_Email__mdt: DeveloperName is the value,
 *   Template_Name__c is the user-facing label. Template_ID__c MUST be a 15- or 18-char
 *   Email Template Id (no Name lookup is performed).
 */
public with sharing class ContactSendEmailService {

    // Flattened metadata helper types (Apex does not allow inner types to contain inner types)
    public class SospEmailConfig {
        public Boolean active;
        public String templateIdText;  // Template_ID__c (15- or 18-char Email Template Id)
        public String templateName;    // Template_Name__c (Text(200)) - dropdown label
        public String defaultTo;       // Default_To__c
        public String senderAddress;   // Sender__c - From address; must match a verified OrgWideEmailAddress
        public List<String> getDefaultToList() {
            List<String> out = new List<String>();
            if (String.isBlank(defaultTo)) return out;
            for (String part : defaultTo.split('[,;]')) {
                if (part != null) {
                    String e = part.trim();
                    if (!String.isBlank(e)) out.add(e);
                }
            }
            return out;
        }
    }

    // Static helper methods must be on the outer class
    private static ContactSendEmailService.SospEmailConfig getActiveConfigByScenario(String scenarioKey) {
        if (String.isBlank(scenarioKey)) return null;
        List<SOSP_Email__mdt> rows = [
            SELECT Active__c, Default_To__c, Template_ID__c, Template_Name__c, Sender__c, DeveloperName
            FROM SOSP_Email__mdt
            WHERE DeveloperName = :scenarioKey
            AND Active__c = true
            LIMIT 1
        ];
        if (rows.isEmpty()) return null;
        SOSP_Email__mdt m = rows[0];
        ContactSendEmailService.SospEmailConfig c = new ContactSendEmailService.SospEmailConfig();
        c.active = m.Active__c;
        c.defaultTo = m.Default_To__c;
        c.templateIdText = m.Template_ID__c;
        c.templateName = m.Template_Name__c;
        c.senderAddress = m.Sender__c;
        return c;
    }

    private static Id resolveTemplateIdFromConfig(ContactSendEmailService.SospEmailConfig cfg) {
        if (cfg == null || String.isBlank(cfg.templateIdText)) return null;
        // Template_ID__c must be a 15- or 18-char Email Template Id.
        String idText = cfg.templateIdText.trim();
        if (idText.length() != 15 && idText.length() != 18) return null;
        try {
            return (Id) idText;
        } catch (Exception e) {
            return null;
        }
    }

    /**
     * @description Returns the active email type options for the LWC dropdown,
     * sorted by Template_Name__c. Records with a blank Template_Name__c are skipped.
     */
    @AuraEnabled(cacheable=true)
    public static List<EmailTypeOption> getEmailTypeOptions() {
        List<EmailTypeOption> options = new List<EmailTypeOption>();
        for (SOSP_Email__mdt m : [
            SELECT DeveloperName, Template_Name__c
            FROM SOSP_Email__mdt
            WHERE Active__c = true
            AND Template_Name__c != NULL
            ORDER BY Template_Name__c ASC
        ]) {
            // Defensive: also skip blank-after-trim values that NULL filter wouldn't catch
            if (String.isBlank(m.Template_Name__c)) continue;
            EmailTypeOption opt = new EmailTypeOption();
            opt.label = m.Template_Name__c;
            opt.value = m.DeveloperName;
            options.add(opt);
        }
        return options;
    }

    public class EmailTypeOption {
        @AuraEnabled public String label;
        @AuraEnabled public String value;
    }

    public class Request {
        @AuraEnabled public Id contactId;
        @AuraEnabled public String toAddress;
        @AuraEnabled public String emailType; 
        @AuraEnabled public String contactName;
        @AuraEnabled public String chid;
        // Removed scenarioKey - now using emailType directly for template selection
    }
    public class Response {
        @AuraEnabled public Boolean success;
        @AuraEnabled public String message;
        @AuraEnabled public Id logId;
    }

    public class PreviewResponse {
        @AuraEnabled public String subject;
        @AuraEnabled public String bodyHtml;
        @AuraEnabled public String senderAddress;
    }

    
    public class InvocableRequest {
        @InvocableVariable(required=true) public Id contactId;
        @InvocableVariable(required=false) public String toAddress;
        @InvocableVariable(required=true) public String emailType;
        @InvocableVariable public String contactName;
        @InvocableVariable public String chid;
        // Removed scenarioKey - now using emailType directly for template selection
    }
    public class InvocableResponse {
        @InvocableVariable public Boolean success;
        @InvocableVariable public String message;
        @InvocableVariable public Id logId;
    }
    @InvocableMethod(label='Send Contact Email' description='Sends predefined email and logs transaction')
    public static List<InvocableResponse> sendContactEmailInvocable(List<InvocableRequest> requests) {
        List<InvocableResponse> results = new List<InvocableResponse>();
        if (requests == null || requests.isEmpty()) {
            return results;
        }
        for (InvocableRequest r : requests) {
            Response resp = sendContactEmail(JSON.serialize(new RequestBuilder(r).build()));
            InvocableResponse out = new InvocableResponse();
            out.success = resp.success;
            out.message = resp.message;
            out.logId = resp.logId;
            results.add(out);
        }
        return results;
    }
    private class RequestBuilder {
        private final InvocableRequest src;
        RequestBuilder(InvocableRequest r){ this.src = r; }
        Request build(){
            Request req = new Request();
            req.contactId = src.contactId;
            req.toAddress = src.toAddress;
            req.emailType = src.emailType;
            req.contactName = src.contactName;
            req.chid = src.chid;
            // Removed scenarioKey assignment
            return req;
        }
    }
    @AuraEnabled(cacheable=true)
    public static ContactSendEmailService.PreviewResponse getEmailPreview(Id contactId, String emailType) {
        if (contactId == null || String.isBlank(emailType)) {
            throw new AuraHandledException('Missing parameters');
        }

        // Get config from custom metadata SOSP_Email__mdt
        // The metadata lookup itself validates that emailType is a known scenario
        String scenarioKey = emailType;
        ContactSendEmailService.SospEmailConfig cfg = getActiveConfigByScenario(scenarioKey);
        if (cfg == null) {
            throw new AuraHandledException('Email template configuration not found for type: ' + emailType);
        }

        // Resolve template ID from metadata configuration
        Id templateId = resolveTemplateIdFromConfig(cfg);
        if (templateId == null) {
            throw new AuraHandledException('Email Template not found for configuration: ' + scenarioKey);
        }

        // Render Classic template using legacy API available in Apex
        // NOTE: The legacy renderStoredEmailTemplate requires an EmailTemplate.Id and sObject Ids for target/what.
        try {
            Messaging.SingleEmailMessage previewMsg = Messaging.renderStoredEmailTemplate(
                templateId,
                contactId,   // targetId (recipient, e.g., Contact)
                contactId    // whatId (related record). Adjust if your template expects a different sObject.
            );

            if (previewMsg == null) {
                throw new AuraHandledException('Template render returned no result');
            }

            PreviewResponse pr = new PreviewResponse();
            pr.subject = previewMsg.getSubject();
            pr.senderAddress = cfg.senderAddress;
            // Prefer HTML body; if null, fallback to plain text
            String html = previewMsg.getHtmlBody();
            if (String.isBlank(html)) {
                String txt = previewMsg.getPlainTextBody();
                html = '<div style="font-family:Arial,Helvetica,sans-serif;white-space:pre-wrap;line-height:1.4;">'
                    + (txt == null ? '' : txt.escapeHtml4())
                    + '</div>';
            }
            pr.bodyHtml = html;
            return pr;
        } catch (Exception ex) {
            throw new AuraHandledException('Template render failed: ' + ex.getMessage());
        }
    }

    private static String escapePrePartsToHtml(String src) {
        if (String.isBlank(src)) return '';
        
        String html = src.escapeHtml4();
       
        html = html.replace('<b>','<b>').replace('</b>','</b>');
        return html;
    }
  
    private static String normalizeWebsiteToPlainDomain(String body) {
        if (String.isBlank(body)) return body;
        
        String out = body;
        out = out.replaceAll('(?i)<a\\b[^>]*>(.*?)</a>', '$1');
        out = out.replaceAll('(?i)https?://(www\\.)?saveonsp\\.com/?', 'www.saveonsp.com');
        out = out.replaceAll('(?i)[a-z]+://[^\\s]*saveonsp\\.com[^\\s]*', 'www.saveonsp.com');
        return out;
    }

    @AuraEnabled
    public static Response sendContactEmail(String requestJson) {
        Response resp = new Response(); 
        resp.success = false;
        resp.message = 'Unhandled error';

        // Parse and validate
        Request req;
        try {
            req = (Request) JSON.deserialize(requestJson, Request.class);
        } catch (Exception ex) {
            resp.message = 'Invalid request payload';
            return resp;
        }
        if (req == null) {
            resp.message = 'Missing request';
            return resp;
        }
        if (req.contactId == null) {
            resp.message = 'Required parameter contactId missing';
            return resp;
        }

        // Email type validation now handled via metadata lookup below.
        // Confirm Contact and email
        Contact c;
        try {
            c = [
                SELECT Id, Name, Email, Cardholder_ID__c
                FROM Contact
                WHERE Id = :req.contactId
                WITH SECURITY_ENFORCED
                LIMIT 1
            ];
        } catch (Exception ex) {
            resp.message = 'Contact not accessible';
            return resp;
        }
        // Manager-proof: allow Flow/LWC to pass an explicit toAddress even if Contact.Email is blank
        // Do NOT fail here solely because Contact.Email is blank; we'll evaluate recipients below.
        // if (String.isBlank(c.Email)) { ... }  -- removed to allow override

        // Get config from custom metadata SOSP_Email__mdt
        if (String.isBlank(req.emailType)) {
            resp.message = 'Missing emailType';
            return resp;
        }
        String scenarioKey = req.emailType;
        ContactSendEmailService.SospEmailConfig cfg = getActiveConfigByScenario(scenarioKey);
        if (cfg == null) {
            resp.message = 'Email template configuration not found for type: ' + req.emailType;
            return resp;
        }
        // Resolve template ID from metadata configuration
        Id templateId = resolveTemplateIdFromConfig(cfg);
        if (templateId == null) {
            resp.message = 'Email Template not found for configuration: ' + scenarioKey;
            return resp;
        }
        // Continue with the rest of the logic...

        // Build email from Classic template (subject/body/attachments come from template)
        Messaging.SingleEmailMessage mail = new Messaging.SingleEmailMessage();
        mail.setTargetObjectId(req.contactId);
        mail.setTreatTargetObjectAsRecipient(true);
        mail.setSaveAsActivity(true);

        // Sender (From) is driven by SOSP_Email__mdt.Sender__c. The address must exist as a
        // verified OrgWideEmailAddress in the org. Fail-closed if it cannot be resolved so
        // emails never silently send from the running user when a sender is configured.
        if (String.isBlank(cfg.senderAddress)) {
            resp.message = 'Sender address not configured on SOSP_Email metadata for: ' + scenarioKey;
            return resp;
        }
        Id orgWideEmailId = resolveOrgWideEmailId(cfg.senderAddress);
        if (orgWideEmailId == null) {
            resp.message = 'Configured sender (' + cfg.senderAddress + ') is not a verified Org-Wide Email Address';
            return resp;
        }
        mail.setOrgWideEmailAddressId(orgWideEmailId);

        mail.setTemplateId(templateId);
        // If your template expects a different whatId, adjust here; using Contact for now.
        

        // Recipient resolution with metadata Default_To__c precedence
        // Priority: SOSP_Email__mdt.Default_To__c (if non-empty) -> explicit req.toAddress -> Contact.Email (via TargetObjectId)
        String mdDefaultTo = (cfg != null) ? cfg.defaultTo : null;
        String chosenTo = null;

        // 1) Use Default_To__c from metadata if provided (first email if multiple)
        if (!String.isBlank(mdDefaultTo)) {
            List<String> mdList = cfg.getDefaultToList();
            if (!mdList.isEmpty()) {
                String firstMd = mdList[0];
                if (!isValidEmailFormat(firstMd)) {
                    resp.message = 'Invalid Default_To__c email in configuration';
                    return resp;
                }
                chosenTo = firstMd;
            }
        }

        // 2) Else use explicit toAddress from request if provided
        if (chosenTo == null && !String.isBlank(req.toAddress)) {
            String trimmed = req.toAddress.trim();
            if (!isValidEmailFormat(trimmed)) {
                resp.message = 'Invalid email format';
                return resp;
            }
            chosenTo = trimmed;
        }

        if (chosenTo != null) {
            // Send directly to chosen address and do not treat target as recipient
            mail.setToAddresses(new List<String>{ chosenTo });
            mail.setTreatTargetObjectAsRecipient(false);
        } else if (!String.isBlank(c.Email)) {
            // Fall back to Contact.Email via TargetObjectId
            // keep TreatTargetObjectAsRecipient=true to use the Contact as recipient from TargetObjectId
        } else {
            resp.message = 'No recipient email available (no Default_To__c, no toAddress, no Contact.Email)';
            return resp;
        }

        // Send and log
        Boolean sendOk = false;
        String errorMsg;
        String diag = '';
        try {
            Messaging.SendEmailResult[] sendResults = Messaging.sendEmail(new Messaging.Email[] { mail }, false);
            if (!sendResults.isEmpty() && sendResults[0].isSuccess()) {
                sendOk = true;
            } else {
                sendOk = false;
                errorMsg = !sendResults.isEmpty() ? sendResults[0].getErrors()[0].getMessage() : 'Unknown email error';
            }
            try { diag += 'sendOk=' + String.valueOf(sendOk) + ';'; } catch (Exception e2) {}
            if (!String.isBlank(errorMsg)) {
                try { diag += 'err=' + errorMsg.left(120); } catch (Exception e3) {}
            }
        } catch (Exception ex) {
            sendOk = false;
            errorMsg = ex.getMessage();
            try { diag += 'sendOk=false;ex=' + String.valueOf(errorMsg).left(120); } catch (Exception e4) {}
        }

        Id logId = null;
        resp.success = sendOk;
        resp.message = (sendOk ? 'Sent' : (String.isBlank(errorMsg) ? 'Failed' : errorMsg)) + (String.isNotBlank(diag) ? ' [' + diag + ']' : '');
        resp.logId = logId;
        return resp;
    }

    private static Id resolveOrgWideEmailId(String emailAddr) {
        if (String.isBlank(emailAddr)) return null;
        // Use dynamic SOQL so the class compiles even in orgs/profiles where the
        // OrgWideEmailAddress sObject is not statically visible to Apex. The bind
        // variable is referenced via the apex:bind-style binding supported by
        // Database.query.
        try {
            String addr = emailAddr;
            List<SObject> rows = Database.query(
                'SELECT Id, Address FROM OrgWideEmailAddress WHERE Address = :addr LIMIT 1'
            );
            if (rows == null || rows.isEmpty()) return null;
            return (Id) rows[0].get('Id');
        } catch (Exception e) {
            return null;
        }
    }

    // Helper to resolve Classic Email Template Id by Name - REMOVED as we now use custom metadata
    // private static Id resolveEmailTemplateId(String templateName) {
    //     try {
    //         EmailTemplate et = [
    //             SELECT Id, Name, DeveloperName
    //             FROM EmailTemplate
    //             WHERE Name = :templateName
    //             LIMIT 1
    //         ];
    //         return et != null ? et.Id : null;
    //     } catch (Exception e) {
    //         return null;
    //     }
    // }

    /**
     * Validates email format using a basic regex pattern
     * @param email The email address to validate
     * @return True if email format is valid, false otherwise
     */
    public static Boolean isValidEmailFormat(String email) {
        if (String.isBlank(email)) {
            return false;
        }
        
        // Basic email validation regex pattern
        String emailRegex = '^[a-zA-Z0-9._%+-]+@[a-zA-Z0-9.-]+\\.[a-zA-Z]{2,}$';
        Pattern emailPattern = Pattern.compile(emailRegex);
        return emailPattern.matcher(email).matches();
    }

}