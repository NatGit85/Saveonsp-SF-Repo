global with sharing class PrescribedDrugBatch implements Database.Batchable<sObject> {
    global Database.QueryLocator start(Database.BatchableContext bc) {
        String query = 'SELECT Reproductive_Drug__c, J_and_J_Drug__c, Drug__r.Reproductive_Drug__c, Drug__r.J_and_J_Drug__c ' +
                            'FROM Prescribed_Drug__c ' +
                            'WHERE ((Reproductive_Drug__c = TRUE AND Drug__r.Reproductive_Drug__c = FALSE) OR (Reproductive_Drug__c = FALSE AND Drug__r.Reproductive_Drug__c = TRUE)) OR ' +
                                    '((J_and_J_Drug__c = TRUE AND Drug__r.J_and_J_Drug__c = FALSE) OR (J_and_J_Drug__c = FALSE AND Drug__r.J_and_J_Drug__c = TRUE))';

        return Database.getQueryLocator(query);
    }

    global void execute(Database.BatchableContext bc, List<Prescribed_Drug__c> prescribedDrugsList){
        Set<Id> prescribedDrugIds = new Set<Id>();
        List<Prescribed_Drug__c> updatePrescribedDrugs = new List<Prescribed_Drug__c>();

        for(Prescribed_Drug__c pd: prescribedDrugsList){
            // Since the Drug's Reproductive_Drug__c doesn't match the Prescribed Drug's Reproductive_Drug__c, update the Prescribed Drug so its Reproductive_Drug__c matches the related Drug.
            if(pd.Drug__r.Reproductive_Drug__c){
                pd.Reproductive_Drug__c = true;
            } else{
                pd.Reproductive_Drug__c = false;
            }

            // Since the Drug's J_and_J_Drug__c doesn't match the Prescribed Drug's J_and_J_Drug__c, update the Prescribed Drug so its J_and_J_Drug__c matches the related Drug.
            if(pd.Drug__r.J_and_J_Drug__c){
                pd.J_and_J_Drug__c = true;
            } else{
                pd.J_and_J_Drug__c = false;
            }

            updatePrescribedDrugs.add(pd);
        }

        System.debug('updatePrescribedDrugs value: ' + updatePrescribedDrugs);

        // Update the Prescribed Drugs.
        List<Database.SaveResult> prescribedDrugsSrList = Database.update(updatePrescribedDrugs, false);
    }

    global void finish(Database.BatchableContext bc){
        System.debug('In Finish ==>');
    }
}