global with sharing class DrugAnnualMaxAdjustmentBatch  implements Database.Batchable<sObject> {
    global Database.QueryLocator start(Database.BatchableContext bc) {
        String query = 'SELECT Drug__c ' + 'FROM Drug_Annual_Max_Adjustment__c WHERE Drug__c != null';

        return Database.getQueryLocator(query);
    }

    global void execute(Database.BatchableContext bc, List<Drug_Annual_Max_Adjustment__c> damaList){
        // Call the same logic used in the DrugAnnualMaxAdjustment trigger, which will update its related Drug.
        DrugAnnualMaxAdjustmentHandler.calculateDrugAnnualMaxAdjustments(damaList);
    }

    global void finish(Database.BatchableContext bc){
        System.debug('In Finish ==>');
    }
}