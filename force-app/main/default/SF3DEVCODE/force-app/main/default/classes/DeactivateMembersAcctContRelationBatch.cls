global class DeactivateMembersAcctContRelationBatch implements Database.Batchable<sObject> {
    global Database.QueryLocator start(Database.BatchableContext bc) {
        String query = 'SELECT Account.Client_Termination_Date__c, IsActive, EndDate FROM AccountContactRelation WHERE Account.Run_Deactivate_Members_Batch__c = TRUE AND IsActive = TRUE';

        return Database.getQueryLocator(query);
    }

    global void execute(Database.BatchableContext bc, List<AccountContactRelation> acctContRelationsList) {
        List<AccountContactRelation> acrsList = new List<AccountContactRelation>();

        System.debug('acctContRelationsList value: ' + acctContRelationsList);

        for(AccountContactRelation acr: acctContRelationsList){
            acr.IsActive = false;
            acr.EndDate = acr.Account.Client_Termination_Date__c;

            acrsList.add(acr);
        }

        System.debug('acrsList value: ' + acrsList);

        update acrsList;
    }

    global void finish(Database.BatchableContext bc) {
        // Run the DeactivateMembersResetAccountsBatch batch and update the related Accounts, which will prevent the related records from being updated again.
        DeactivateMembersResetAccountsBatch dmraBatch = new DeactivateMembersResetAccountsBatch();

        Integer batchSizeInt = Integer.valueOf(Label.Deactivate_Members_Batch_Size);

        Database.executeBatch(dmraBatch, batchSizeInt);
    }
}