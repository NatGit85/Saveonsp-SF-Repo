global class DeactivateMembersPrescribedDrugsBatch implements Database.Batchable<sObject> {
    global Database.QueryLocator start(Database.BatchableContext bc) {
        String query = 'SELECT Enrollment_Status__c FROM Prescribed_Drug__c WHERE Contact__r.Client__r.Run_Deactivate_Members_Batch__c = TRUE';

        return Database.getQueryLocator(query);
    }

    global void execute(Database.BatchableContext bc, List<Prescribed_Drug__c> pdsList) {
        List<Prescribed_Drug__c> prescribedDrugsList = new List<Prescribed_Drug__c>();

        System.debug('pdsList value: ' + pdsList);

        for(Prescribed_Drug__c pd: pdsList){
            pd.Enrollment_Status__c = 'Not Eligible';

            prescribedDrugsList.add(pd);
        }

        System.debug('prescribedDrugsList value: ' + prescribedDrugsList);

        update prescribedDrugsList;
    }

    global void finish(Database.BatchableContext bc) {
        // Run the DeactivateMembersAcctContRelationBatch batch and update the related Account Contact Relationships.
        DeactivateMembersClientMembersBatch dmcmBatch = new DeactivateMembersClientMembersBatch();

        Integer batchSizeInt = Integer.valueOf(Label.Deactivate_Members_Batch_Size);

        Database.executeBatch(dmcmBatch, batchSizeInt);
    }
}