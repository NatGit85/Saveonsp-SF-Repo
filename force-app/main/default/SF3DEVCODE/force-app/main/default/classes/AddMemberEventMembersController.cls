public without sharing class AddMemberEventMembersController {
    
    @AuraEnabled
    
    public static String getCount(String inputString,String recordId){
        try {
            Integer count = 0;
            List<Campaign> cList = [SELECT Id,Client_Account__c FROM Campaign WHERE Id=:recordId];
            Set<Id> existingContactId = new Set<Id>();
            for(CampaignMember cm:[SELECT Id,ContactId FROM CampaignMember WHERE CampaignId=:recordId]){
                existingContactId.add(cm.ContactId);
            }
            
            InputWrapper wrapper = (InputWrapper)JSON.deserialize(inputString,InputWrapper.class);

            Set<String> result = new Set<String>();
            List<Client_Member__c> cmList = new List<Client_Member__c>();
            if(cList.size()>0 && cList[0].Client_Account__c != null){
                cmList = [SELECT Id,Member__c,Member__r.Contact_Source__c,
                            Member__r.Patient_Status__c,Member__r.CreatedDate,
                            Member__r.Client_Go_Live_Date__c,Member__r.Drug_Add_Date__c
                            FROM Client_Member__c 
                            WHERE Member__c NOT IN : existingContactId
                            AND Active__c = true 
                            AND Client__c=:cList[0].Client_Account__c];
            }else{
                cmList = [SELECT Id,Member__c,Member__r.Contact_Source__c,
                            Member__r.Patient_Status__c,Member__r.CreatedDate,
                            Member__r.Client_Go_Live_Date__c,Member__r.Drug_Add_Date__c
                            FROM Client_Member__c 
                            WHERE Member__c NOT IN : existingContactId
                            AND Active__c = true];
            }
            for(Client_Member__c cm:cmList){
                if((String.isBlank(wrapper.contactSource) || (String.isNotBlank(wrapper.contactSource) && cm.Member__r.Contact_Source__c == wrapper.contactSource))
                   && (String.isBlank(wrapper.patientStatus) || (String.isNotBlank(wrapper.patientStatus) && cm.Member__r.Patient_Status__c == wrapper.patientStatus))
                   && (wrapper.goLiveDate == null || (wrapper.goLiveDate != null && cm.Member__r.Client_Go_Live_Date__c==wrapper.goLiveDate))
                   && (wrapper.drugDate == null || (wrapper.drugDate != null && cm.Member__r.Drug_Add_Date__c==wrapper.drugDate))
                   ){
                    result.add(cm.Member__c);
                }
            }
            return JSON.serialize(result);
        } catch (Exception e) {
            throw new AuraHandledException(e.getMessage());
        }
    }


public class InputWrapper {
        @AuraEnabled public String contactSource;
        @AuraEnabled public String patientStatus;
        @AuraEnabled public Date goLiveDate;
        @AuraEnabled public Date drugDate;
    }

    @AuraEnabled
    public static string addMembers(String recordId,String inputString,String contactIdSetString){
        try {
            CallCampaignWrapper wrapper = (CallCampaignWrapper)JSON.deserialize(inputString,CallCampaignWrapper.class);
            Set<String> contactIdSet = (Set<String>)JSON.deserialize(contactIdSetString,Set<String>.class);
            List<Contact> conList = new List<Contact>();
            List<CampaignMember> cmList = new List<CampaignMember>();
            List<String> conIdList = new List<String>();
            List<String> doNotCreatedConIdList = new List<String>();
            List<Contact> tempContactList = [SELECT Id,Name,Birthdate,HomePhone,MobilePhone,
                                            Call_Campaign__c,Call_Campaign__r.Name,Call_Campaign_Status__c
                                            FROM Contact 
                                            WHERE Id IN:contactIdSet];
            for(Contact con:tempContactList){
                if(con.HomePhone == null && con.MobilePhone == null){
                    conIdList.add(con.Id);
                }
                if(con.Call_Campaign__c != null && con.Call_Campaign__r.Name == 'WIP'
                   && (con.Call_Campaign_Status__c == 'LexisNexis' || con.Call_Campaign_Status__c == '3rd Call Completed' 
                        || con.Call_Campaign_Status__c == 'Contacted')){
                    doNotCreatedConIdList.add(con.Id);
                }
            }
            for(String conId:contactIdSet){
                if(!doNotCreatedConIdList.contains(conId)){
                    Contact con = new Contact();
                    con.Id = conId;
                    if(String.isNotBlank(wrapper.callCampaignId)){
                        con.Call_Campaign__c = wrapper.callCampaignId;
                    }
                    if(!conIdList.isEmpty() && conIdList.contains(conId)){
                        con.Call_Campaign_Status__c = 'LexisNexis';
                    }else{
                        con.Call_Campaign_Status__c = wrapper.callCampaignStatus;
                    }
                    if(String.isNotBlank(wrapper.callCampaignId)){
                        conList.add(con);
                    }
                }

                CampaignMember cm = new CampaignMember();
                cm.CampaignId = recordId;
                cm.ContactId = conId;
                cm.Status = 'Sent';
                cmList.add(cm);
            }
            if(!cmList.isEmpty()){
                insert cmList;
            }
            if(!conList.isEmpty()){
                Set<Id> failedIdSet = new Set<Id>();
                Database.SaveResult[] results = Database.update(conList, false);
                for(Integer i=0;i<results.size();i++){
                    if (results.get(i).isSuccess()){
                    }else if (!results.get(i).isSuccess()){
                        // DML operation failed
                        Database.Error error = results.get(i).getErrors().get(0);
                        String failedDML = error.getMessage();
                        failedIdSet.add(conList.get(i).Id);
                     }
                
                }
                if(!failedIdSet.isEmpty()){
                    List<Contact> returnList = new List<Contact>();
                    for(Contact con:tempContactList){
                        if(failedIdSet.contains(con.Id)){
                            returnList.add(con);
                        }
                    }
                    return JSON.serialize(returnList);
                }
            }
            return null;
        } catch (Exception e) {
            throw new AuraHandledException(e.getMessage());
        }
    }

     public class CallCampaignWrapper {
        @AuraEnabled public String callCampaignId;
        @AuraEnabled public String callCampaignStatus;
    }
}