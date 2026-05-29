trigger Benefit on Benefit__c (before insert, before update) {
    if(trigger.isBefore){
        if(trigger.isInsert){
            BenefitTriggerHandler.beforeInsertBenefitTriggerHandler(trigger.new);
        }

        if(trigger.isUpdate){
            BenefitTriggerHandler.beforeUpdateBenefitTriggerHandler(trigger.new);
        }
    }
}