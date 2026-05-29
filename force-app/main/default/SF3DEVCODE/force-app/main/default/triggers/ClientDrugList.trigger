/*
Name: ClientDrugList

Purpose: A Client Drug List trigger.

Introduced: May release 2025
*/

trigger ClientDrugList on Client_Drug_List__c (before insert, before update) {
    // Check if the ClientDrugListBatch batch job is running. If so, update the Client Drug Lists. If not, the trigger will update the Client Drug Lists.
    ApexClass clientDrugListBatchJob = [SELECT Id, Name FROM ApexClass WHERE Name = 'ClientDrugListBatch'];

    List<AsyncApexJob> runningBatchJobs = [SELECT Id FROM AsyncApexJob WHERE ApexClassId = :clientDrugListBatchJob.Id AND Status = 'Processing' AND JobType = 'BatchApex'];

    if(runningBatchJobs.size() == 0) {
        if (trigger.isBefore && trigger.isInsert) {
            ClientDrugListTriggerHandler.beforeInsertClientDrugListTriggerHandler(trigger.new);
        }

        if (trigger.isBefore && trigger.isUpdate) {
            ClientDrugListTriggerHandler.beforeUpdateClientDrugListTriggerHandler(trigger.new);
        }
    }
}