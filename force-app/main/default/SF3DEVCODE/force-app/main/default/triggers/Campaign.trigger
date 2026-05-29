trigger Campaign on Campaign (after update) {
    if(trigger.isAfter && trigger.isUpdate){
        CampaignTriggerHandler.afterUpdateCampaignTriggerHandler(trigger.new, trigger.oldMap);
    }
}