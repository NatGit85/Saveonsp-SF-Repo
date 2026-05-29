trigger ClientMemberTrigger on Client_Member__c (before insert, before update, after insert, after update) {
    if(trigger.isBefore && trigger.isInsert){
        ClientMemberTriggerHandler.beforeInsertClientMemberTriggerHandler(trigger.new);
    }

    if(trigger.isBefore && trigger.isUpdate){
        ClientMemberTriggerHandler.beforeUpdateClientMemberTriggerHandler(trigger.new);
    }

    if(trigger.isAfter && trigger.isInsert){
        ClientMemberTriggerHandler.afterInsertClientMemberTriggerHandler(trigger.new);
    }

    if(trigger.isAfter && trigger.isUpdate){
        ClientMemberTriggerHandler.afterUpdateClientMemberTriggerHandler(trigger.new, trigger.oldMap);
    }
}