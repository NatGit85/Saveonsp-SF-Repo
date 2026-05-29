trigger Account on Account (before insert, before update, before delete ) {
    if(trigger.isBefore && trigger.isInsert){
        AccountTriggerHandler.beforeInsertAccountTriggerHandler(trigger.New);
    }

    if(trigger.isBefore && trigger.isUpdate){
        AccountTriggerHandler.beforeUpdateAccountTriggerHandler(trigger.New, trigger.oldMap);
    }

    if(trigger.isBefore && trigger.isDelete){
       AccountTriggerHandler.beforeDeleteAccountTriggerHandler(trigger.Old, trigger.oldMap);
    }
}