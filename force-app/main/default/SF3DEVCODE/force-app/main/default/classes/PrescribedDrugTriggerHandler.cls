/*********************************************************************************
* Name: PrescribedDrugTriggerHandler
* Created by Seven Points {Date Created 12/28/2020} 
----------------------------------------------------------------------------------
* Purpose/Methods:/ 
* This is the trigger handler for the Prescribed Drug object.  It will do the following:
* 1. BI/BU - Set the instructions for enrollment
----------------------------------------------------------------------------------
* Unit Test: PrescribedDrugController_Test
----------------------------------------------------------------------------------  
* History:
* VERSION   DEVELOPER NAME          DATE                DETAIL
* 1.0       Seven Points Cons.      12/28/2020          Initial creation
*********************************************************************************/
public without sharing class PrescribedDrugTriggerHandler {
    
    /**************************************************
    *   This is the Before Insert constructor
    **************************************************/
    public static void OnBeforeInsert(List<Prescribed_Drug__c> triggerNew) {
        setPrescribedDrugName(triggerNew, new Map<Id, Prescribed_Drug__c>());
    }

    /**************************************************
    *   This is the Before update constructor
    **************************************************/
    public static void OnBeforeUpdate(List<Prescribed_Drug__c> triggerNew, Map<Id, Prescribed_Drug__c> triggerOldMap) {
        setPrescribedDrugName(triggerNew, triggerOldMap);
    }

    /**************************************************
    *   This method will set the name of the Prescribed Drug records based on the related Drug
    **************************************************/
    private static void setPrescribedDrugName(List<Prescribed_Drug__c> records, Map<Id, Prescribed_Drug__c> oldRecords) {
        Map<Id, Drug__c> drugMap = new Map<Id, Drug__c>();

        for(Prescribed_Drug__c pd : records) {
            if(oldRecords.size() == 0) {
                if(String.isNotBlank(pd.Drug__c)) {
                    drugMap.put(pd.Drug__c, new Drug__c());
                }
            } else if (oldRecords.containsKey(pd.Id)) {
                Prescribed_Drug__c oldRec = oldRecords.get(pd.Id);

                if(String.isNotBlank(pd.Drug__c) && oldRec.Drug__c <> pd.Drug__c) {
                    drugMap.put(pd.Drug__c, new Drug__c());
                }
            }
        }

        for(Drug__c d : [SELECT Id, Name, Additional_Notes_Member__c FROM Drug__c WHERE Id in: drugMap.keySet()]) {
            drugMap.put(d.Id, d);
        }

        for(Prescribed_Drug__c pd : records) {
            if(String.isNotBlank(pd.Drug__c) && drugMap.containsKey(pd.Drug__c)) {
                pd.Copay_Enrollment_Instructions__c = drugMap.get(pd.Drug__c).Additional_Notes_Member__c;
            }
        }
    }
}