/*
Name: ClientDrugListTriggerHandler

Purpose: A trigger handler that checks for duplicate Client Drug Lists. If a duplicate is not found and the Client Drug List is Active, put it on the related Client Account.

Introduced: May release 2025

Modifications:
       SFT-3947: July 2025 release
                 As a Client Implementation user I need the Client Drug List field on the Client Account to be populated if there is only one Client Drug List record,
                 regardless of the start date, so that Account.Client_Drug_List__c always has a value for first, future dated drug lists.
*/

public with sharing class ClientDrugListTriggerHandler {
    public static void beforeInsertClientDrugListTriggerHandler(List<Client_Drug_List__c> newList){
        checkForDuplicates(newList);
        updateClientDrugLists(newList);
    }

    public static void beforeUpdateClientDrugListTriggerHandler(List<Client_Drug_List__c> newList){
        checkForDuplicates(newList);
        updateClientDrugLists(newList);
    }

    // Update the Client Account with either the Active or first Client Drug List Formulary__c.
    public static void updateClientDrugLists(List<Client_Drug_List__c> newList){
        Map<Id, Client_Drug_List__c> clientAccountIdsFormulariesMap = new Map<Id, Client_Drug_List__c>();
        List<Account> updateClientAccts = new List<Account>();
        List<Client_Drug_List__c> updateCDLs = new List<Client_Drug_List__c>();

        // Check if the ClientDrugListBatch batch job is running. If so, update the Client Drug Lists. If not, the trigger will update the Client Drug Lists.
        ApexClass clientDrugListBatchJob = [SELECT Id, Name FROM ApexClass WHERE Name = 'ClientDrugListBatch'];

        List<AsyncApexJob> runningBatchJobs = [SELECT Id FROM AsyncApexJob WHERE ApexClassId = :clientDrugListBatchJob.Id AND Status = 'Processing' AND JobType = 'BatchApex'];

        for(Client_Drug_List__c cdl: newList){
            if(cdl.Formulary__c != null && cdl.Client_Account__c != null){
                // Check to see if this Client Drug List should be put on the related Client Account.
                clientAccountIdsFormulariesMap.put(cdl.Client_Account__c, cdl);

                if(cdl.Start_Date__c <= Date.today() && cdl.End_Date__c >= Date.today() && cdl.Status__c != 'Inactive') {
                    // Update this Client Drug List to a Status of 'Active'.
                    if(cdl.Status__c != 'Active'){
                        cdl.Status__c = 'Active';

                        if(runningBatchJobs.size() > 0){
                            updateCDLs.add(cdl);
                        }
                    }
                } else if(cdl.End_Date__c < Date.today() && cdl.Status__c != 'Inactive'){
                    // Update this Client Drug List to a Status of 'Termed'.
                    if(cdl.Status__c != 'Termed'){
                        cdl.Status__c = 'Termed';

                        if(runningBatchJobs.size() > 0){
                            updateCDLs.add(cdl);
                        }
                    }
                }
            }
        }

        System.debug('updateCDLs value: ' + updateCDLs);
        System.debug('clientAccountIdsFormulariesMap value: ' + clientAccountIdsFormulariesMap);

        // Update the Client Drug Lists if this was called from a batch job.
        if(runningBatchJobs.size() > 0) {
            Database.update(updateCDLs);
        }

        for(Account acct: [SELECT Client_Formulary__c FROM Account WHERE Id in :clientAccountIdsFormulariesMap.keySet()]){
            Boolean updateAccount = false;

            if(acct.Client_Formulary__c == null){
                // When the first Client Drug List (regardless of dates or status) is created, populate the Client Drug List field (Client_Formulary__c) on the Client Account.
                acct.Client_Formulary__c = clientAccountIdsFormulariesMap.get(acct.Id).Formulary__c;

                updateAccount = true;
            } else if(acct.Client_Formulary__c != clientAccountIdsFormulariesMap.get(acct.Id).Formulary__c && clientAccountIdsFormulariesMap.get(acct.Id).Start_Date__c <= Date.today() &&
                        clientAccountIdsFormulariesMap.get(acct.Id).End_Date__c >= Date.today() && clientAccountIdsFormulariesMap.get(acct.Id).Status__c != 'Inactive'){
                acct.Client_Formulary__c = clientAccountIdsFormulariesMap.get(acct.Id).Formulary__c;

                updateAccount = true;
            }

            // Only update this Account if the Client Drug List or Client Drug List Start Date have been updated.
            if(updateAccount){
                updateClientAccts.add(acct);
            }
        }

        System.debug('updateClientAccts value: ' + updateClientAccts);

        // Update the Client Accounts.
        update updateClientAccts;
    }

    // Check to make sure there isn't an active, duplicate Client Drug List.
    public static void checkForDuplicates(List<Client_Drug_List__c> newList){
        Set<Id> clientAccountIds = new Set<Id>();
        List<Client_Drug_List__c> duplicateClientDrugLists = new List<Client_Drug_List__c>();
        Map<Id, Client_Drug_List__c> clientDrugListsMap = new Map<Id, Client_Drug_List__c>();
        Map<Id, Client_Drug_List__c> clientAcctIdsCDLMap = new Map<Id, Client_Drug_List__c>();

        for(Client_Drug_List__c cdl: newList){
            // Check if the Start and End Dates are populated.
            if(cdl.Start_Date__c != null && cdl.End_Date__c != null) {
                clientDrugListsMap.put(cdl.Id, cdl);
                clientAcctIdsCDLMap.put(cdl.Client_Account__c, cdl);

                System.debug('cdl.Start_Date__c value: ' + cdl.Start_Date__c);
                System.debug('cdl.End_Date__c value: ' + cdl.End_Date__c);
            }
        }

        System.debug('clientDrugListsMap value: ' + clientDrugListsMap);
        System.debug('clientAccountIds value: ' + clientAccountIds);

        for(Client_Drug_List__c checkCDL: [SELECT Client_Account__c, Start_Date__c, End_Date__c, Formulary__c
                                                FROM Client_Drug_List__c
                                                WHERE Id NOT IN :clientDrugListsMap.keySet() AND Client_Account__c IN :clientAcctIdsCDLMap.keySet()]){
            if(clientAcctIdsCDLMap.containsKey(checkCDL.Client_Account__c)){
                System.debug('checkCDL value: ' + checkCDL);

                Client_Drug_List__c checkCDLDups = clientAcctIdsCDLMap.get(checkCDL.Client_Account__c);

                System.debug('checkCDLDups value: ' + checkCDLDups);

                if(((checkCDLDups.Start_Date__c >= checkCDL.Start_Date__c && checkCDLDups.Start_Date__c <= checkCDL.End_Date__c) || (checkCDLDups.End_Date__c >= checkCDL.Start_Date__c && checkCDLDups.End_Date__c <= checkCDL.End_Date__c) || (checkCDLDups.Start_Date__c < checkCDL.Start_Date__c && checkCDLDups.End_Date__c > checkCDL.End_Date__c)) && checkCDLDups.Start_Date__c != null && checkCDLDups.End_Date__c != null){
                    // This Client Drug List's Start and End Dates overlap an existing one, so throw an error.
                    duplicateClientDrugLists.add(checkCDLDups);
                }
            }
        }

        System.debug('duplicateClientDrugLists value: ' + duplicateClientDrugLists);

        for(Client_Drug_List__c cdlDup: duplicateClientDrugLists){
            cdlDup.addError('A matching Client Drug List already exists within this Start and End Date range. Please modify the existing one.');
        }
    }
}