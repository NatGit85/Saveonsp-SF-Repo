global class DeactivateMembersContactsBatch implements Database.Batchable<sObject> {
    global Database.QueryLocator start(Database.BatchableContext bc) {
        String query = 'SELECT Patient_Status__c FROM Contact WHERE Client__r.Run_Deactivate_Members_Batch__c = TRUE';

        return Database.getQueryLocator(query);
    }

    global void execute(Database.BatchableContext bc, List<Contact> contactsList) {
        List<Contact> membersList = new List<Contact>();

        System.debug('contactsList value: ' + contactsList);

        for(Contact c: contactsList){
            c.Patient_Status__c = 'Excluded';

            membersList.add(c);
        }

        System.debug('membersList value: ' + membersList);

        update membersList;
    }

    global void finish(Database.BatchableContext bc) {
        // Run the DeactivateMembersAcctContRelationBatch batch and update the related Account Contact Relationships.
        DeactivateMembersAcctContRelationBatch dmpdBatch = new DeactivateMembersAcctContRelationBatch();

        Integer batchSizeInt = Integer.valueOf(Label.Deactivate_Members_Batch_Size);

        Database.executeBatch(dmpdBatch, batchSizeInt);
    }
}