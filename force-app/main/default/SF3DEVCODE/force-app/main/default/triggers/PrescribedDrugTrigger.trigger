/*********************************************************************************
* Name: PrescribedDrugTrigger
* Created by Seven Points {Date Created 12/28/2020} 
----------------------------------------------------------------------------------
* Purpose/Methods:/ 
* This is the trigger that will fire on the Prescribed Drug object.  Actions are handled inside of the trigger handler.
----------------------------------------------------------------------------------
* Unit Test: TBD
----------------------------------------------------------------------------------  
* History:
* VERSION   DEVELOPER NAME          DATE                DETAIL
* 1.0       Seven Points Cons.      12/28/2020          Initial creation
*********************************************************************************/
trigger PrescribedDrugTrigger on Prescribed_Drug__c (before insert, before update) {

    Boolean shouldExecute = UtilityClass.executeTrigger('PrescribedDrugTrigger', true);

    if(shouldExecute == true) {
        if(Trigger.isBefore){ 
            if(Trigger.isInsert){
                PrescribedDrugTriggerHandler.onBeforeInsert(trigger.new); 
            }else if(Trigger.isUpdate){
                PrescribedDrugTriggerHandler.onBeforeUpdate(trigger.new, Trigger.oldMap); 
            }
        }
    }
}