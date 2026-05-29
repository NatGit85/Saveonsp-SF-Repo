trigger DrugAnnualMaxAdjustment on Drug_Annual_Max_Adjustment__c (after insert, after update) {
    if(trigger.isAfter){
        if(trigger.isInsert){
            DrugAnnualMaxAdjustmentHandler.afterInsertDrugAnnualMaxAdjustmentHandler(trigger.new);
        }

        if(trigger.isUpdate){
            DrugAnnualMaxAdjustmentHandler.afterUpdateDrugAnnualMaxAdjustmentHandler(trigger.new);
        }
    }
}