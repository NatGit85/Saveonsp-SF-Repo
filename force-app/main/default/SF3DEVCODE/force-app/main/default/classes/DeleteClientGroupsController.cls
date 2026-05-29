public with sharing class DeleteClientGroupsController {
   @AuraEnabled(cacheable=true)
    public static List<Client_Group__c> getClientGroupMembers(String accountId) {
        // Add logic to fetch client group members based on the account Id
        return [SELECT Id, Name, Type__c, Benefit_Service_Offering__c FROM Client_Group__c WHERE Client_Account__c = :accountId AND Pre_GoLive__c = TRUE and Post_GoLive__c = FALSE];
    }

    @AuraEnabled
    public static void deleteClientGroups(List<String> selectedClientGroupIds) {
        delete [SELECT Id FROM Client_Group__c WHERE Id IN :selectedClientGroupIds];
    }
}