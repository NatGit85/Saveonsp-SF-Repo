global with sharing class ClaimTertiaryBatch  implements Database.Batchable<sObject> {
    global Database.QueryLocator start(Database.BatchableContext bc) {
        String query = 'SELECT ContactId, Drug__c, Tertiary_Claim__c, Tertiary_Claim_Adjudication_Date__c, Status, Approved_Amount__c, Date_of_Service__c, Tertiary_ID__c, Contact.Tertiary_ID__c, CDL_Claim__c ' +
                            'FROM Case ' +
                            'WHERE Status = \'Approved Payment Pending\'';

        return Database.getQueryLocator(query);
    }

    global void execute(Database.BatchableContext bc, List<Case> caseList){
        String tertiaryRecordTypeId =  Schema.SObjectType.Claim__c.getRecordTypeInfosByDeveloperName().get('Tertiary').getRecordTypeId();
        Set<Id> contactIds = new Set<Id>();
        Set<Id> drugIds = new Set<Id>();
        Case c = new Case();
        Claim__c claim = new Claim__c();
        Date caseClaimDateStart = System.today();
        Date caseClaimDateEnd = System.today();
        Decimal adjudicatedLowAmount = 0;
        Decimal adjudicatedHighAmount = 0;
        Integer claimDateRangeInDays = Integer.valueOf(Label.Claim_Date_Range_in_Days);
        Boolean updateCaseAndTertiaryClaim = false;

        // This batch only processes one Case at a time, so take that Case out of the list.
        c = caseList[0];

        if(c.ContactId != null){
            contactIds.add(c.ContactId);
        }

        if(c.Drug__c != null){
            drugIds.add(c.Drug__c);
        }

        if(c.Date_of_Service__c != null){
            caseClaimDateStart = c.Date_of_Service__c.addDays(-claimDateRangeInDays);
            caseClaimDateEnd = c.Date_of_Service__c.addDays(claimDateRangeInDays);
        }

        System.debug('c.Id value: ' + c.Id);
        System.debug('c.Approved_Amount__c value: ' + c.Approved_Amount__c);

        if(c.Approved_Amount__c != null){
            adjudicatedLowAmount = c.Approved_Amount__c - Decimal.valueOf(Label.Claim_Adjudicated_Amount_Range_in_Dollars);
            adjudicatedHighAmount = c.Approved_Amount__c + Decimal.valueOf(Label.Claim_Adjudicated_Amount_Range_in_Dollars);
        }

        System.debug('contactIds value: ' + contactIds);
        System.debug('drugIds value: ' + drugIds);
        System.debug('caseClaimDateStart value: ' + caseClaimDateStart);
        System.debug('caseClaimDateEnd value: ' + caseClaimDateEnd);
        System.debug('adjudicatedLowAmount value: ' + adjudicatedLowAmount);
        System.debug('adjudicatedHighAmount value: ' + adjudicatedHighAmount);
        System.debug('Integer.valueOf(Label.Claim_Date_Range_in_Days) value: ' + Integer.valueOf(Label.Claim_Date_Range_in_Days));
        System.debug('Decimal.valueOf(Label.Claim_Adjudicated_Amount_Range_in_Dollars) value: ' + Decimal.valueOf(Label.Claim_Adjudicated_Amount_Range_in_Dollars));

        for(Claim__c clm :[SELECT Patient__c, Adjudicated_Amount__c, Drug__c, Date_of_Service__c, Tertiary_Claim_Processed__c, Patient__r.Tertiary_ID__c, Related_CDL_Claim__c
                                FROM Claim__c
                                WHERE ((Patient__c in :contactIds AND Patient__c != NULL AND Drug__c in :drugIds AND Date_of_Service__c >= :caseClaimDateStart AND
                                        Date_of_Service__c <= :caseClaimDateEnd AND Adjudicated_Amount__c >= :adjudicatedLowAmount AND Adjudicated_Amount__c <= :adjudicatedHighAmount) OR
                                        (Related_CDL_Claim__c = :c.CDL_Claim__c AND Related_CDL_Claim__c != NULL)) AND
                                        RecordTypeId =: tertiaryRecordTypeId AND Finance_Review__c != 'Deleted Claim' AND Tertiary_Claim_Processed__c = FALSE ORDER BY Date_of_Service__c ASC]){
            System.debug('clm value: ' + clm);

            claim = clm;

            // Mark the Tertiary Claim as processed so it is not part of the batch the next time this job runs.
            claim.Tertiary_Claim_Processed__c = true;

            updateCaseAndTertiaryClaim = true;

            // Relate the Case to the Tertiary Claim and update it to Closed.
            c.Tertiary_Claim__c = claim.Id;
            c.Tertiary_Claim_Adjudication_Date__c = Date.today();
            c.Status = 'Closed';
            c.Close_Reason__c = 'Resolved';

            break;
        }

        System.debug('c value: ' + c);
        System.debug('claim value: ' + claim);
        System.debug('updateCaseAndTertiaryClaim value: ' + updateCaseAndTertiaryClaim);

        // Update the Case and Tertiary Claim so they are not processed again.
        if(updateCaseAndTertiaryClaim){
            update c;

            update claim;
        }
    }

    global void finish(Database.BatchableContext bc){
        System.debug('In Finish ==>');
    }
}