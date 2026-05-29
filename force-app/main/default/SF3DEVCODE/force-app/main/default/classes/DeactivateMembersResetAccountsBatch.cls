global class DeactivateMembersResetAccountsBatch implements Database.Batchable<sObject> {
    global Database.QueryLocator start(Database.BatchableContext bc) {
        String query = 'SELECT Run_Deactivate_Members_Batch__c FROM Account WHERE Run_Deactivate_Members_Batch__c = TRUE';

        return Database.getQueryLocator(query);
    }

    global void execute(Database.BatchableContext bc, List<Account> acctsList) {
        List<Account> accountsToUpdateList = new List<Account>();

        System.debug('acctsList value: ' + acctsList);

        for(Account acct: acctsList){
            acct.Run_Deactivate_Members_Batch__c = false;

            accountsToUpdateList.add(acct);
        }

        System.debug('accountsToUpdateList value: ' + accountsToUpdateList);

        update accountsToUpdateList;
    }

    global void finish(Database.BatchableContext bc) {
        System.debug('The Deactivate Members batch jobs have completed running.');
    }
}