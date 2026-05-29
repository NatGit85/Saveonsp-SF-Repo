global class StagingBatch implements Database.Batchable<sObject> {

    @InvocableMethod(label='Run Staging Batch Job')
    public static void runStagingBatch() {
        Integer batchSize = 1;
        Database.executeBatch(new StagingBatch(), batchSize);
    }

    global Database.QueryLocator start(Database.BatchableContext bc) {
        String query = 'SELECT Id, Name, CreatedDate, CreatedById, Status__c, Report_Date__c, Patient_ID__c, First_Name__c, Last_Name__c,'+
                'DOB__c, RX_NO__c, Ship_Date__c, Description__c, Quantity__c, Days_Supply__c, Invoice__c, CC_NO__c, Current_Invoice_Payor__c, CPA_Policy_NO__c, CPA_Group__c,'+
                'Bin__c, SOSP_Policy_NO__c, SOSP_Group__c, INV_Unpaid__c, Request_Type__c, Transaction_Date_and_Time__c, Transaction_Status__c, Rej_Code_1__c,'+
                'Rej_Code_1_Desc__c, Resp_Copay__c,Resp_Disp_fee__c, Resp_Total__c, Resp_Message__c, Addln_MSG_Info__c, Addln_MSG_Info_2__c, Addln_MSG_Info_3__c,'+
                'Addln_MSG_Info_4__c, Addln_MSG_Info_5__c, Rej_Code_2__c, Rej_Code_2_desc__c, Rej_Code_3__c, Rej_Code_3_Desc__c, Rej_Code_4__c, Rej_Code_4_Desc__c,'+
                'Rej_Code_5__c, Rej_Code_5_Desc__c, SOSP_TX_ID__c, SOSP_TX_Date__c, SOSP_TX_Status__c, SOSP_Rej_Code_1__c, SOSP_Rej_Code_1_Desc__c, SOSP_Res_Copay__c,'+
                'SOSP_Resp_Disp_Fee__c, SOSP_RespTotal__c, SOSP_Response_Message__c, SOSP_ADDLN_MSG_INFO__c, SOSP_Addln_Msg_Info_3__c, SOSP_Addln_Msg_Info_2__c, SOSP_Addln_Msg_Info_4__c,'+
                'SOSP_Addln_Msg_Info_5__c, SOSP_Rej_Code_2_Desc__c, SOSP_Rej_Code_2__c, SOSP_Rej_Code_3__c, SOSP_Rej_Code_3_Desc__c, SOSP_Rej_Code_4__c, SOSP_Rej_Code_4_Desc__c,'+
                'SOSP_Rej_Code_5__c, Case__c, SOSP_Rej_Code_5_Desc__c, Credit_Card__c, Credit_Card_Exp__c, NDC_NO__c, NDC_name__c, Staging_Error_Type__c,' +
                'payment_status__c,payment_method__c,case_status__c,approved_amount__c,denial_reason__c,other_denial_reason__c,saveonsp_instructions_for_pharmacy__c,' +
                'auto_decisioning_notes__c,auto_decisioning_internal_notes__c,case_req_amt__c,' +
                'Primary_payor__c,CPA_Name__c,Card_Charge_Amount__c FROM Staging__c WHERE Status__c = \'New\'';

        return Database.getQueryLocator(query);
    }

    global void execute(Database.BatchableContext bc, List<Staging__c> stagingList){
        List<Staging__c> stagingListUpdate = new List<Staging__c>();
        List<Case> caseListToInsert = new List<Case>();
        List<String> invNumsSplitList = new List<String>();
        Staging__c stag = stagingList[0];
        Boolean isDuplicate = false;
        Boolean isError = false;
        Id contId;
        String invNum, invNumWithWildcard, invNumWithHyphen, conId, subject;
        
        // Query for the Case record type ID with the name "Dataload".
        Id recordTypeId = [SELECT Id FROM RecordType WHERE SObjectType = 'Case' AND DeveloperName = 'Dataload' LIMIT 1].Id;

        System.debug('stagingList value: ' + stagingList);

        if(String.isNotBlank(stag.Invoice__c)) {
            // Ignore the characters to the right of the hyphen when checking for duplicates.
            invNumsSplitList = stag.Invoice__c.split('-');

            invNum = invNumsSplitList[0];

            invNumWithWildcard = invNum + '%';

            invNumWithHyphen = invNum + '-';

            System.debug('invNumsSplitList value: ' + invNumsSplitList);
            System.debug('invNum value: ' + invNum);
            System.debug('invNumWithWildcard value: ' + invNumWithWildcard);
            System.debug('invNumWithHyphen value: ' + invNumWithHyphen);

            // Removed Staging's Invoice__c duplicate check on 5/31/23. We only commented out the code in case they would like it added back in.
            /*List<Staging__c> existingStagingList = [SELECT Invoice__c FROM Staging__c WHERE Invoice__c LIKE :invNumWithWildcard AND Status__c != 'New'];

            System.debug('existingStagingList value: ' + existingStagingList);
            System.debug('existingStagingList.size() value: ' + existingStagingList.size());

            for(Staging__c existStag: existingStagingList){
                // Ignore the characters to the right of the hyphen when checking for duplicates.
                if(invNum == existStag.Invoice__c || existStag.Invoice__c.startsWith(invNumWithHyphen)){
                    stag.Status__c = 'Duplicate';

                    stagingListUpdate.add(stag);

                    isDuplicate = true;

                    break;
                }
            }*/

            List<Case> existingCasesList = [SELECT Invoice_Number__c, Rx_Number__c FROM Case WHERE (Invoice_Number__c LIKE :invNumWithWildcard AND Invoice_Number__c <> NULL) OR (Rx_Number__c = :stag.RX_NO__c AND Rx_Number__c <> NULL)];

            // Check to see if a Case was already manually created.  If so, mark this Staging as a Duplicate.
            for(Case existingCase: existingCasesList){
                if(existingCase.Rx_Number__c == stag.RX_NO__c){
                    // Check the RX Number on the Case and mark it as a duplicate if the Staging’s RX NO matches.
                    stag.Status__c = 'Duplicate';
                    stag.Case__c = existingCase.Id;

                    stagingListUpdate.add(stag);

                    isDuplicate = true;

                    break;
                } // Ignore the characters to the right of the hyphen when checking for duplicates.
                /*else if(invNum == existingCase.Invoice_Number__c || existingCase.Invoice_Number__c.startsWith(invNumWithHyphen)){
                    stag.Status__c = 'Duplicate';

                    stagingListUpdate.add(stag);

                    isDuplicate = true;

                    break;
                }*/
            }

            System.debug('existingCasesList value: ' + existingCasesList);
            System.debug('existingCasesList.size() value: ' + existingCasesList.size());
        }

        // Check to see if this should be marked as an Error.
        if(String.isNotBlank(stag.SOSP_Policy_NO__c) && stagingListUpdate.size() == 0){
            if(stag.SOSP_Policy_NO__c.startsWithIgnoreCase('SASP')){
                stag.Staging_Error_Type__c = 'Prime Record';
                stag.Status__c = 'Error';

                stagingListUpdate.add(stag);

                isError = true;
            }
        }

        if(String.isNotBlank(stag.SOSP_Policy_NO__c)) {
            List<Contact> existingCon = [SELECT FirstName, LastName, Birthdate FROM Contact WHERE Tertiary_ID__c = :stag.SOSP_Policy_NO__c OR Eversana_Tertiary__c = :stag.SOSP_Policy_NO__c OR ARX_Tertiary__c = :stag.SOSP_Policy_NO__c];

            System.debug('existingCon value: ' + existingCon);

            if(!existingCon.isEmpty()) {
                // Check the Contact's First Name, Last Name and Date of Birth to see if this truly is a matching Contact.
                if(existingCon[0].LastName == stag.Last_Name__c || (existingCon[0].FirstName == stag.First_Name__c && existingCon[0].Birthdate == stag.DOB__c)){
                    contId = existingCon[0].Id;
                    subject = 'Accredo Inquiry: ' + existingCon[0].FirstName + ' ' + existingCon[0].LastName;

                    conId = existingCon[0].Id;
                } else {
                    // Member Not Found, so update the Staging and do not create a Case.
                    stag.Status__c = 'Error';
                    stag.Staging_Error_Type__c = 'Member Not Found';

                    stagingListUpdate.add(stag);

                    isError = true;
                }
            } else {
                // Member Not Found, so update the Staging and do not create a Case.
                stag.Status__c = 'Error';
                stag.Staging_Error_Type__c = 'Member Not Found';

                stagingListUpdate.add(stag);

                isError = true;
            }
        }

        System.debug('isDuplicate value: ' + isDuplicate);
        System.debug('isError value: ' + isError);
        System.debug('stag.Status__c value: ' + stag.Status__c);
        System.debug('stag.Staging_Error_Type__c value: ' + stag.Staging_Error_Type__c);

        // Go through the normal process if this isn't a duplicate or error.
        if(!isDuplicate && !isError && stagingListUpdate.size() == 0) {
            if(String.isBlank(stag.SOSP_Policy_NO__c) && String.isBlank(stag.Last_Name__c)) {
                stag.Staging_Error_Type__c = 'Missing Member Information';
                stag.Status__c = 'Error';

                stagingListUpdate.add(stag);
            } else if(String.isBlank(stag.NDC_NO__c)) {
                stag.Staging_Error_Type__c = 'Missing Drug Information';
                stag.Status__c = 'Error';

                stagingListUpdate.add(stag);
            } else{
                Case c = new Case();

                c.OwnerId = [SELECT Id FROM Group where Name = 'Data Load Cases' and Type = 'Queue'].Id;
                c.recordtypeid = recordTypeId;
                c.ContactId = contId;
                c.Subject = subject;
                c.Origin = 'Data Load';
                c.Status = 'New';
                c.Type = stag.Request_Type__c;
                c.Report_Date__c = stag.Report_Date__c;
                c.Patient_ID__c = stag.Patient_ID__c;
                c.First_Name__c = stag.First_Name__c;
                c.Last_Name__c = stag.Last_Name__c;
                c.Date_of_Birth__c = stag.DOB__c;
                c.Rx_Number__c = stag.RX_NO__c;
                c.Date_of_Service__c = stag.Ship_Date__c;
                c.Description = stag.Description__c;
                c.Drug__c = stag.NDC_NO__c;
                c.Quantity__c = stag.Quantity__c;
                c.Days_Supply__c = stag.Days_Supply__c;
                c.Invoice_Number__c = stag.Invoice__c;
                c.Cost_Center_Number__c = stag.CC_NO__c;
                c.Current_Invoice_Payor__c = stag.Current_Invoice_Payor__c;
                c.CPA_Policy_NO__c = stag.CPA_Policy_NO__c;
                c.CoPay_Program_Group__c = stag.CPA_Group__c;
                c.CoPay_Program_Bin__c = stag.Bin__c;
                c.Tertiary_ID__c = stag.SOSP_Policy_NO__c;
                c.Tertiary_Group__c = stag.SOSP_Group__c;
                c.invoice_unpaid__c = stag.INV_Unpaid__c;
                c.Requested_Amount__c = stag.case_req_amt__c;
                c.SOSP_Transaction_Date__c = stag.SOSP_TX_Date__c;
                c.SOSP_Transaction_Status__c = stag.SOSP_TX_Status__c;
                c.SOSP_Rejection_Code__c = stag.SOSP_Rej_Code_1__c;
                c.SOSP_Rejection_Description__c = stag.SOSP_Rej_Code_1_Desc__c;
                c.CoPay_Program_Credit_Card_Number__c = stag.Credit_Card__c;
                c.CoPay_Program_Credit_Card_Exp_Date__c = stag.Credit_Card_Exp__c;
                c.Visible_in_Pharmacy_Portal__c = true;
                c.Selected_Pharmacy__c = 'Accredo';
                c.payment_status__c = stag.payment_status__c;
                c.payment_method__c = stag.payment_method__c;
                c.status = stag.case_status__c;
                c.approved_amount__c = stag.approved_amount__c;
                c.denial_reason__c = stag.denial_reason__c;
                c.other_denial_reason__c = stag.other_denial_reason__c;
                c.saveonsp_instructions_for_pharmacy__c = stag.saveonsp_instructions_for_pharmacy__c;
                String ndcNumber = stag.ndc_name__c;
                c.auto_decisioning_notes__c = stag.auto_decisioning_notes__c;
                c.auto_decisioning_internal_notes__c = stag.auto_decisioning_internal_notes__c;

                if(ndcNumber != null) {
                    // Remove hyphens from the ndc_number__c field value
                    c.ndc_number__c = ndcNumber.replace('-', '');
                }

                c.PRIMARY_PAYOR__c = stag.Primary_Payor__c;
                c.CPA_NAME__c = stag.CPA_Name__c;
                c.Card_Charge_Amount__c = stag.Card_Charge_Amount__c;
                c.Transaction_Date_and_Time__c = stag.Transaction_Date_and_Time__c;
                c.Transaction_Status__c = stag.Transaction_Status__c;
                c.Rej_Code_1__c = stag.Rej_Code_1__c;
                c.Rej_Code_1_Desc__c = stag.Rej_Code_1_desc__c;
                c.Resp_Copay__c = stag.Resp_Copay__c;
                c.Resp_Disp_Fee__c = stag.Resp_Disp_Fee__c;
                c.Resp_Total__c = stag.Resp_Total__c;
                c.Resp_Message__c = stag.Resp_Message__c;
                c.Addln_MSG_Info__c = stag.Addln_MSG_Info__c;
                c.Addln_MSG_Info_2__c = stag.Addln_MSG_Info_2__c;
                c.Addln_MSG_Info_3__c = stag.Addln_MSG_Info_3__c;
                c.Addln_MSG_Info_4__c = stag.Addln_MSG_Info_4__c;
                c.Addln_MSG_Info_5__c = stag.Addln_MSG_Info_5__c;
                c.Rej_Code_2__c = stag.Rej_Code_2__c;
                c.Rej_Code_2_Desc__c = stag.Rej_Code_2_Desc__c;
                c.Rej_Code_3__c = stag.Rej_Code_3__c;
                c.Rej_Code_3_Desc__c = stag.Rej_Code_3_Desc__c;
                c.Rej_Code_4__c = stag.Rej_Code_4__c;
                c.Rej_Code_4_Desc__c = stag.Rej_Code_4_Desc__c;
                c.Rej_Code_5__c = stag.Rej_Code_5__c;
                c.Rej_Code_5_Desc__c = stag.Rej_Code_5_Desc__c;
                c.SOSP_TX_Id__c = stag.SOSP_TX_Id__c;

                System.debug('c value: ' + c);
                System.debug('stag.SOSP_Policy_NO__c value: ' + stag.SOSP_Policy_NO__c);

                // We removed this logic because of the request in SFT-3731.
                /*if(String.isNotBlank(conId)) {
                    String cdlRecordTypeId = Schema.SObjectType.Claim__c.getRecordTypeInfosByDeveloperName().get('CDL').getRecordTypeId();

                    List<Claim__c> claimsList = [ SELECT Id
                                                    FROM Claim__c
                                                    WHERE RecordTypeId = :cdlRecordTypeId AND Patient__c = :conId AND Drug__c = :stag.NDC_NO__c AND Date_of_Service__c = :stag.Ship_Date__c AND Expected_Amount__c = :stag.INV_Unpaid__c
                    ];

                    System.debug('claimsList value: ' + claimsList);

                    // Only relate this Case to the CDL Claim if 1 is found. A manual process is in place to update the Case's CDL Claim if more than one match is found.
                    if(claimsList.size() == 1) {
                        c.CDL_Claim__c = claimsList[0].Id;
                    }
                }*/

                caseListToInsert.add(c);
            }
        }

        if(!caseListToInsert.isEmpty()){
            try{
                insert caseListToInsert;

                stag.Status__c = 'Processed';
                stag.Case__c = caseListToInsert[0].Id;

                stagingListUpdate.add(stag);
            } catch(exception e) {
                String stringErrorMessage = e.getMessage();

                stringErrorMessage = stringErrorMessage.substringBetween('FIELD_CUSTOM_VALIDATION_EXCEPTION, ' , ': [');

                System.debug('stringErrorMessage value: ' + stringErrorMessage);

                // Update the Staging record with a Status__c of Error and check if the custom validation exception was because of the RX_Number_must_follow_format_rule.
                stag.Status__c = 'Error';

                if(stringErrorMessage != null && stringErrorMessage != ''){
                    if(stringErrorMessage.contains('Invalid RX Number')) {
                        stag.Staging_Error_Type__c = 'Invalid RX Number';
                    } else{
                        stag.Staging_Error_Type__c = stringErrorMessage;
                    }
                } else{
                    stag.Staging_Error_Type__c = stringErrorMessage;
                }

                stagingListUpdate.add(stag);
            }
        }

        System.debug('stagingListUpdate value: ' + stagingListUpdate);

        update stag;
    }

    global void finish(Database.BatchableContext bc){
        System.debug('in finish==>');
    }
}