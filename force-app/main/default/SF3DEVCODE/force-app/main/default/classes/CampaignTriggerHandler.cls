/*********************************************************************************
* Name: CampaignTriggerHandler
* Created by Truenorth
----------------------------------------------------------------------------------
* Purpose/Methods:/
* Campaign trigger handler used to update related Contacts when certain dates are updated
----------------------------------------------------------------------------------
* Unit Test: CampaignTriggerHandlerTest
----------------------------------------------------------------------------------
* History:
* VERSION   DEVELOPER NAME          DATE                DETAIL
* 1.0       Truenorth               07/31/2024          Initial creation
*********************************************************************************/

public without sharing class CampaignTriggerHandler {
    public static void afterUpdateCampaignTriggerHandler(List<Campaign> newList, Map<Id, Campaign> oldMap){
        updateContacts(newList, oldMap);
    }

    public static void updateContacts(List<Campaign> newList, Map<Id, Campaign> oldMap){
        Set<Id> campaignIds = new Set<Id>();

        for(Campaign cam: newList){
            if(cam.Letter_1_Mailed_Date__c != oldMap.get(cam.Id).Letter_1_Mailed_Date__c){
                campaignIds.add(cam.Id);
            }
        }

        System.debug('campaignIds value: ' + campaignIds);

        // Update the Contacts in the future to avoid hitting Salesforce limits.
        if(!System.isFuture() && !System.isBatch()) {
            updateContactsFuture(campaignIds);
        }
    }

    // Update the Contacts in the future to avoid hitting Salesforce limits.
    @Future
    public static void updateContactsFuture(Set<Id> campaignIds){
        Map<Id, CampaignMember> contactIdsCampaignMembersMap = new Map<Id, CampaignMember>();
        List<Contact> updateContacts = new List<Contact>();

        System.debug('campaignIds value: ' + campaignIds);

        for(CampaignMember cm: [SELECT CampaignId, ContactId, Campaign.Letter_1_Mailed_Date__c, Campaign.Type
                                    FROM CampaignMember
                                    WHERE CampaignId IN :campaignIds AND ContactId != NULL]){
            contactIdsCampaignMembersMap.put(cm.ContactId, cm);
        }

        System.debug('contactIdsCampaignMembersMap value: ' + contactIdsCampaignMembersMap);

        for(Contact con: [SELECT Latest_New_Live_Letter_Mailed_Date__c, Latest_Drug_Add_Letter_Mailed_Date__c FROM Contact WHERE Id IN :contactIdsCampaignMembersMap.keySet()]){
            if(contactIdsCampaignMembersMap.get(con.Id) != null){
                if(contactIdsCampaignMembersMap.get(con.Id).Campaign.Type != null){
                    if(contactIdsCampaignMembersMap.get(con.Id).Campaign.Type == 'New Live'){
                        // Update the Latest_New_Live_Letter_Mailed_Date__c since this is a New Live Member Event.
                        con.Latest_New_Live_Letter_Mailed_Date__c = contactIdsCampaignMembersMap.get(con.Id).Campaign.Letter_1_Mailed_Date__c;
                    }

                    if(contactIdsCampaignMembersMap.get(con.Id).Campaign.Type == 'Drug List Change'){
                        // Update the Latest_Drug_Add_Letter_Mailed_Date__c since this is a Drug Add Member Event.
                        con.Latest_Drug_Add_Letter_Mailed_Date__c = contactIdsCampaignMembersMap.get(con.Id).Campaign.Letter_1_Mailed_Date__c;
                    }
                }

                updateContacts.add(con);
            }
        }

        System.debug('updateContacts.size() value: ' + updateContacts.size());
        System.debug('updateContacts value: ' + updateContacts);

        // Update Contacts.
        List<Database.SaveResult> conSrList = Database.update(updateContacts, false);
    }
}