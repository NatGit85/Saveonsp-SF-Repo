trigger CaseTrigger on Case (before insert, after insert, before update) {
    if(trigger.isBefore) {
        if (trigger.isInsert) {
            if(CheckRecursiveTrigger.isBeforeInsertFirstTime) {
                CheckRecursiveTrigger.isBeforeInsertFirstTime = false;

                CaseTriggerHandler.beforeInsert(trigger.new);
            }
        }
    }

    if(trigger.isAfter) {
        if (trigger.isInsert) {
            if(CheckRecursiveTrigger.isAfterInsertFirstTime) {
                CheckRecursiveTrigger.isAfterInsertFirstTime = false;

                CaseTriggerHandler.afterInsert(trigger.newMap.keySet());
            }
        }
    }

    if(trigger.isBefore) {
        if(trigger.isUpdate){
            if(CheckRecursiveTrigger.isBeforeUpdateFirstTime) {
                CheckRecursiveTrigger.isBeforeUpdateFirstTime = false;

                CaseTriggerHandler.beforeUpdate(trigger.New, trigger.oldMap);
            }
        }
    }
}