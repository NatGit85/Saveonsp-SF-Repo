public class DeactivateMembers{
    //@InvocableMethod(label='Deactivate Members' description='Call this to deactivate all Client Members on the current Account.')
  	@AuraEnabled
    public static void deactivateMember(List<Id> accountIds) {
        try{
            List<Account> acctsList = new List<Account>();

            System.debug('accountIds value: ' + accountIds);

            for(Account acct: [SELECT Run_Deactivate_Members_Batch__c FROM Account WHERE Id in :accountIds]){
                acct.Run_Deactivate_Members_Batch__c = true;

                acctsList.add(acct);
            }

            System.debug('acctsList value: ' + acctsList);

            update acctsList;

            // Run the DeactivateMembersClientMembersBatch batch to get around the timeout errors we were previously hitting when doing all of the updates in this class.
            DeactivateMembersPrescribedDrugsBatch dmpdBatch = new DeactivateMembersPrescribedDrugsBatch();

            Integer batchSizeInt = Integer.valueOf(Label.Deactivate_Members_Batch_Size);

            Database.executeBatch(dmpdBatch, batchSizeInt);
        } catch(Exception e){
            throw new AuraHandledException(e.getMessage());
        }
    }

    @AuraEnabled(cacheable=true)
    public static List<Account> getAccountDetails(String accountId){
        try {
            List<Account> acctList = [SELECT Id,Name,(SELECT Id FROM Client_Members__r WHERE Member__r.Prescribed_Drugs_Enrolled__c >0) FROM Account WHERE Id=:accountId];

            return acctList;
        } catch (Exception e) {
            throw new AuraHandledException(e.getMessage());
        }
    }
}