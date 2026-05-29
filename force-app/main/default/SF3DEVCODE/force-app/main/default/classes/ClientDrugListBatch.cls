/*
Name: ClientDrugListBatch

Purpose: An apex batch job that checks the Active Client Drug Lists and puts the matching Client Drug List on the related Client Account.

Introduced: May release 2025

Modifications:
       SFT-3947: July 2025 release
                 As a Client Implementation user I need the Client Drug List field on the Client Account to be populated if there is only one Client Drug List record,
                 regardless of the start date, so that Account.Client_Drug_List__c always has a value for first, future dated drug lists.
*/

global with sharing class ClientDrugListBatch  implements Database.Batchable<sObject> {
    global Database.QueryLocator start(Database.BatchableContext bc) {
        String query = 'SELECT Formulary__c, Client_Account__c, Start_Date__c, End_Date__c, Status__c ' +
                            'FROM Client_Drug_List__c ' +
                            'WHERE ((Start_Date__c <= TODAY AND End_Date__c >= TODAY) OR (End_Date__c < TODAY)) AND Status__c != \'Inactive\'';

        return Database.getQueryLocator(query);
    }

    global void execute(Database.BatchableContext bc, List<Client_Drug_List__c> clientDrugLists) {
        List<Client_Drug_List__c> updateCDLs = new List<Client_Drug_List__c>();

        System.debug('clientDrugLists value: ' + clientDrugLists);

        // Update the Client Accounts with the Active Client Drug Lists' Formulary__c.
        ClientDrugListTriggerHandler.updateClientDrugLists(clientDrugLists);
    }

    global void finish(Database.BatchableContext bc){
        System.debug('In Finish ==>');
    }
}