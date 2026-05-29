trigger CaseComment on CaseComment (before insert, after insert, before update, after update, after delete) {
    if(trigger.isBefore){
        if(trigger.isInsert){
            CaseCommentTriggerHandler.beforeInsertCaseCommentTriggerHandler(trigger.new);
        }

        if(trigger.isUpdate){
            CaseCommentTriggerHandler.beforeUpdateCaseCommentTriggerHandler(trigger.new, trigger.oldMap);
        }
    }

    if(trigger.isAfter){
        if(trigger.isInsert){
            CaseCommentTriggerHandler.afterInsertCaseCommentTriggerHandler(trigger.new);
        }

        if(trigger.isUpdate){
            CaseCommentTriggerHandler.afterUpdateCaseCommentTriggerHandler(trigger.new, trigger.oldMap);
        }

        if(trigger.isDelete){
            CaseCommentTriggerHandler.afterDeleteCaseCommentTriggerHandler(trigger.old, trigger.oldMap);
        }
    }
}