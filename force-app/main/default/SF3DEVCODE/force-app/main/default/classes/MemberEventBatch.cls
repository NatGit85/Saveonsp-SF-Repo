/*
Name: MemberEventBatch

Purpose:  An APEX batch job to evaluate contacts and add them to Member Events (Campaigns) based on attributes on the contact record.  This job
          will also create new Member Events if it does not find a matching member event based on the contacts attribute.
          
Notes: Custom Labels:
        - Days_Since_Contact_Last_Modified: is an integer value and specifies the number of days the processor should look back when selecting
        contacts.  For example, a Days_Since_Contact_Last_Modified = 3 will cause the processor to include all contacts modified in the past 3 days.
        - Member_Event_Batch_Size: specifies the batch size for the job.
        - Days_to_Add_to_Member_Event_Effective_Date: When searching for a matching Member Event Effective Date, this sets the range of days to match on.
        - Days_in_the_Past: When searching for a matching Member Event Effective Date, this sets the amount of days to look in the past. Any dates more
            than this amount of days in the past will be ignored.

        - To run the batch job manually from the dev console, enter the following in the anonymous window:
        Integer batchSize = Integer.valueOf(Label.Member_Event_Batch_Size);
        MemberEventBatch meBatch = new MemberEventBatch();
        Database.executeBatch(meBatch, batchSize);

        - The following dates are listed in priority when finding a match for Member Events: Member Go Live Date, Benefit's Service Offering Start Date, Client Go Live Date.
        - Add 30 days (Label.Days_to_Add_to_Member_Event_Effective_Date) to the Campaign's Effective_Date__c, which is used to get a range for finding matching Campaigns.
            This ensures duplicate Member Events are not created if the Contacts have a date range within 30 days of the Campaign.

Introduced: July release 2024

Modifications:
       SFT-3671: September 2024 release
                 Removed the logic for setting the contact.Call_Campaign and contact.Call_Campaign_Status fields.
       SFT-3859: May 2025 release
                 Updated the ME Processor logic to dynamically create an ME with Subtype of "Migrating" if one doesn't already exist and add members.
       SFT-3951: November 2025 release
                 Updated the ME Processor logic to include the Subtype of "Client Drug List Adjustments - Add" and "Client Drug List Change - Add" when the
                 Type is "Drug List Change". This will prevent the issue we are running into where members are being linked to the matching ME Effective Date,
                 the Type = "Drug List Change", and the Subtype = "Client Drug List Adjustments - Removal".
       SFT-4118: April 2026 release
                 Excluded contacts with Contact_Source__c = "Migrating" or "Benefit Replacement" from processing by filtering them
                 out in the query. Removed Migrating and Benefit Replacement subtype logic from the New Live matching and creation
                 code paths in the execute method.
*/

global with sharing class MemberEventBatch implements Database.Batchable<sObject> {
    global Database.QueryLocator start(Database.BatchableContext bc) {
        Id memberRecTypeId = Schema.getGlobalDescribe().get('Contact').getDescribe().getRecordTypeInfosByName().get('Member').getRecordTypeId();

        // The Days_Since_Contact_Last_Modified Custom Label controls the number of days to look back when searching for Contacts.
        Date daysSinceContactLastModifiedDate = System.today().addDays(-Integer.valueOf(Label.Days_Since_Contact_Last_Modified));

        System.debug('daysSinceContactLastModifiedDate value: ' + daysSinceContactLastModifiedDate);

        String query = 'SELECT Client__c, Contact_Source__c, Benefit__c, Benefit__r.Name, Benefit__r.Service_Offering_Start_Date__c, Client_Go_Live_Date__c, Member_Go_Live_Date__c, Drug_Add_Date__c, Drug_Removal_Date__c, Drug_Removal_Drug__c, Call_Campaign__c, Call_Campaign__r.Name, ' +
                            'Call_Campaign_Status__c, HomePhone, MobilePhone ' +
                            'FROM Contact ' +
                            'WHERE ' + 'RecordTypeId = :memberRecTypeId AND Benefit__c != null AND Contact_Source__c != \'Benefit Replacement\' AND Contact_Source__c != \'Migrating\' AND (Drug_Add_Date__c != null OR (Drug_Removal_Date__c != null AND Drug_Removal_Drug__c != null) OR (Contact_Source__c != \'New\' AND Contact_Source__c != \'WIP\' ' +
                            'AND (Client_Go_Live_Date__c != null OR Member_Go_Live_Date__c != null))) AND LastModifiedDate > :daysSinceContactLastModifiedDate ' +
                            'ORDER BY Benefit__c, Member_Go_Live_Date__c, Client_Go_Live_Date__c, Drug_Add_Date__c';

        return Database.getQueryLocator(query);
    }

    global void execute(Database.BatchableContext bc, List<Contact> contactsList){
        List<Campaign> existingCampaigns = new List<Campaign>();
        List<Campaign> insertCampaigns = new List<Campaign>();
        List<CampaignMember> insertCampaignMembers = new List<CampaignMember>();
        List<Contact> updatedContacts = new List<Contact>();
        Set<Id> benefitIds = new Set<Id>();
        Map<String, Id> memberCampaignsMap = new Map<String, Id>();

        System.debug('contactsList.size() value: ' + contactsList.size());

        for(Contact c: contactsList){
            // Add all Benefit Ids to the Set and use them to find existing Campaigns.
            benefitIds.add(c.Benefit__c);

            System.debug('c.Client_Go_Live_Date__c value: ' + c.Client_Go_Live_Date__c);
            System.debug('c.Member_Go_Live_Date__c value: ' + c.Member_Go_Live_Date__c);
            System.debug('c.Benefit__r.Service_Offering_Start_Date__c value: ' + c.Benefit__r.Service_Offering_Start_Date__c);
            System.debug('c.Drug_Add_Date__c value: ' + c.Drug_Add_Date__c);
            System.debug('c.Drug_Removal_Date__c value: ' + c.Drug_Removal_Date__c);
            System.debug('c.Drug_Removal_Drug__c value: ' + c.Drug_Removal_Drug__c);
        }

        System.debug('benefitIds value: ' + benefitIds);

        for(Campaign camp: [SELECT Benefit__c, Effective_Date__c, Type, Sub_Type__c
                                FROM Campaign
                                WHERE Benefit__c in :benefitIds and Effective_Date__c != null]){
            existingCampaigns.add(camp);
        }

        System.debug('existingCampaigns.size() value: ' + existingCampaigns.size());
        System.debug('existingCampaigns value: ' + existingCampaigns);

        // Get all of the existing Member Campaigns, which will be used to update the Contacts with.
        /*for(Member_Campaigns__c mc: [SELECT Name FROM Member_Campaigns__c]){
            memberCampaignsMap.put(mc.Name, mc.Id);
        }*/

        for(Contact c2: contactsList){
            Date campaignEffectiveDate;
            String campaignType, campaignSubType, masterId;
            Boolean existingNewLiveCampaign = false;
            Boolean existingDrugAddCampaign = false;
            Boolean existingDrugRemovalCampaign = false;
            Boolean drugAtDateInPast = true;
            Boolean drugRemovalDateInPast = true;
            Boolean updateContact = false;
            Boolean oldMemberGoLiveDate = false;
            Boolean oldBenefitServiceOfferingStartDate = false;
            Boolean oldClientGoLiveDate = false;

            // Check if this Contact is in an active WIP Call Campaign. If not, update its Call_Campaign__c and Call_Campaign_Status__c.
            if(c2.Call_Campaign__r.Name == 'WIP' && c2.Call_Campaign_Status__c != '3rd Call Completed' && c2.Call_Campaign_Status__c != 'Contacted'){
                // Don't make any updates to this Contact because it is in an active WIP Call Campaign.
            } /*else{
                if (memberCampaignsMap.get('Go Live') != null){
                    if (c2.Call_Campaign__c != memberCampaignsMap.get('Go Live')) {
                        //c2.Call_Campaign__c = memberCampaignsMap.get('Go Live');

                        //updateContact = true;
                    }
                }

                if(c2.HomePhone != null || c2.MobilePhone != null) {
                    if(c2.Call_Campaign_Status__c != '1st Call Ready'){
                        //c2.Call_Campaign_Status__c = '1st Call Ready';

                        //updateContact = true;
                    }
                } else if(c2.Call_Campaign_Status__c != 'LexisNexis'){
                    //c2.Call_Campaign_Status__c = 'LexisNexis';

                    //updateContact = true;
                }
            }*/

            // Check to see which dates are more than 90 days in the past.
            if(c2.Member_Go_Live_Date__c != null){
                if(c2.Member_Go_Live_Date__c < System.today().addDays(-Integer.valueOf(Label.Days_in_the_Past))){
                    oldMemberGoLiveDate = true;
                }
            }

            // Check to see which dates are more than 90 days in the past.
            if(c2.Benefit__r.Service_Offering_Start_Date__c != null){
                if(c2.Benefit__r.Service_Offering_Start_Date__c < System.today().addDays(-Integer.valueOf(Label.Days_in_the_Past))){
                    oldBenefitServiceOfferingStartDate = true;
                }
            }

            // Check to see which dates are more than 90 days in the past.
            if(c2.Client_Go_Live_Date__c != null){
                if(c2.Client_Go_Live_Date__c < System.today().addDays(-Integer.valueOf(Label.Days_in_the_Past))){
                    oldClientGoLiveDate = true;
                }
            }

            System.debug('oldMemberGoLiveDate value: ' + oldMemberGoLiveDate);
            System.debug('oldBenefitServiceOfferingStartDate value: ' + oldBenefitServiceOfferingStartDate);
            System.debug('oldClientGoLiveDate value: ' + oldClientGoLiveDate);

            // Set the Campaign Effective Date based on the priority of the fields being populated.
            if(c2.Member_Go_Live_Date__c != null && !oldMemberGoLiveDate){
                campaignEffectiveDate = c2.Member_Go_Live_Date__c;
            } else if(c2.Benefit__r.Service_Offering_Start_Date__c != null && !oldBenefitServiceOfferingStartDate){
                campaignEffectiveDate = c2.Benefit__r.Service_Offering_Start_Date__c;
            } else if(c2.Client_Go_Live_Date__c != null && !oldClientGoLiveDate){
                campaignEffectiveDate = c2.Client_Go_Live_Date__c;
            }

            System.debug('campaignEffectiveDate value: ' + campaignEffectiveDate);

            masterId = c2.Benefit__c + '' + campaignEffectiveDate;

            // Check for a matching, existing Campaign.
            for(Campaign camp2: existingCampaigns){
                // Add 30 days to the Campaign's Effective_Date__c, which is used to get a range for finding matching Campaigns.
                Date maxEffectiveDate;

                if(camp2.Effective_Date__c != null) {
                    maxEffectiveDate = camp2.Effective_Date__c.addDays(Integer.valueOf(Label.Days_to_Add_to_Member_Event_Effective_Date));
                } else{
                    // Skip this Campaign's matching logic because the Effective Date is null.
                    continue;
                }

                System.debug('camp2 value: ' + camp2);
                System.debug('camp2.Effective_Date__c value: ' + camp2.Effective_Date__c);
                System.debug('maxEffectiveDate value: ' + maxEffectiveDate);
                System.debug('c2.Contact_Source__c value: ' + c2.Contact_Source__c);
                System.debug('c2.Member_Go_Live_Date__c value: ' + c2.Member_Go_Live_Date__c);
                System.debug('c2.Benefit__r.Service_Offering_Start_Date__c value: ' + c2.Benefit__r.Service_Offering_Start_Date__c);
                System.debug('c2.Client_Go_Live_Date__c value: ' + c2.Client_Go_Live_Date__c);

                if(c2.Benefit__c == camp2.Benefit__c){
                    if(c2.Contact_Source__c == 'Lookback - New GL' || c2.Contact_Source__c == 'Lookback Lag - New GL' || c2.Contact_Source__c == 'New Lives - Post GL'){
                        // Check if the Member's Member_Go_Live_Date__c is within the 30 day range and this is a New Live Campaign.
                        if(c2.Member_Go_Live_Date__c != null && !oldMemberGoLiveDate) {
                            if(c2.Member_Go_Live_Date__c >= camp2.Effective_Date__c && c2.Member_Go_Live_Date__c <= maxEffectiveDate && camp2.Type == 'New Live') {
                                if(camp2.Sub_Type__c == 'Go Live' || camp2.Sub_Type__c == 'Enrollment Level Change' || camp2.Sub_Type__c == 'New Population to Plan/New Groups' || camp2.Sub_Type__c == 'Benefit Addition') {
                                    // Matching New Live Campaign found, so now insert a new CampaignMember.
                                    CampaignMember cm = new CampaignMember(
                                            CampaignId = camp2.Id,
                                            ContactId = c2.Id
                                    );

                                    insertCampaignMembers.add(cm);

                                    existingNewLiveCampaign = true;
                                }
                            }
                        } else if(c2.Benefit__r.Service_Offering_Start_Date__c != null && !oldBenefitServiceOfferingStartDate){
                            // Check if the Member's Benefit__r.Service_Offering_Start_Date__c is within the 30 day range and this is a New Live Campaign.
                            if(c2.Benefit__r.Service_Offering_Start_Date__c >= camp2.Effective_Date__c && c2.Benefit__r.Service_Offering_Start_Date__c <= maxEffectiveDate && camp2.Type == 'New Live') {
                                if(camp2.Sub_Type__c == 'Go Live' || camp2.Sub_Type__c == 'Enrollment Level Change' || camp2.Sub_Type__c == 'New Population to Plan/New Groups' || camp2.Sub_Type__c == 'Benefit Addition') {
                                    // Matching New Live Campaign found, so now insert a new CampaignMember.
                                    CampaignMember cm = new CampaignMember(
                                            CampaignId = camp2.Id,
                                            ContactId = c2.Id
                                    );

                                    insertCampaignMembers.add(cm);

                                    existingNewLiveCampaign = true;
                                }
                            }
                        } else if(c2.Client_Go_Live_Date__c != null && !oldClientGoLiveDate){
                            // Check if the Member's Client_Go_Live_Date__c is within the 30 day range and this is a New Live Campaign.
                            if(c2.Client_Go_Live_Date__c >= camp2.Effective_Date__c && c2.Client_Go_Live_Date__c <= maxEffectiveDate && camp2.Type == 'New Live') {
                                if(camp2.Sub_Type__c == 'Go Live' || camp2.Sub_Type__c == 'Enrollment Level Change' || camp2.Sub_Type__c == 'New Population to Plan/New Groups' || camp2.Sub_Type__c == 'Benefit Addition') {
                                    // Matching New Live Campaign found, so now insert a new CampaignMember.
                                    CampaignMember cm = new CampaignMember(
                                            CampaignId = camp2.Id,
                                            ContactId = c2.Id
                                    );

                                    insertCampaignMembers.add(cm);

                                    existingNewLiveCampaign = true;
                                }
                            }
                        }
                    }

                    if(c2.Drug_Add_Date__c != null) {
                        // Check if there is an existing Drug Add Campaign.
                        if(c2.Drug_Add_Date__c == camp2.Effective_Date__c && camp2.Type == 'Drug List Change' && (camp2.Sub_Type__c == 'Client Drug List Adjustments - Add' || camp2.Sub_Type__c == 'Client Drug List Change - Add')) {
                            // Matching Drug Add Campaign found, so now insert a new CampaignMember.
                            CampaignMember cm = new CampaignMember(
                                    CampaignId = camp2.Id,
                                    ContactId = c2.Id
                            );

                            insertCampaignMembers.add(cm);

                            existingDrugAddCampaign = true;

                            // Check if this Contact is in an active WIP Call Campaign. If not, update its Call_Campaign__c and Call_Campaign_Status__c.
                            if(c2.Call_Campaign__r.Name == 'WIP' && c2.Call_Campaign_Status__c != '3rd Call Completed' && c2.Call_Campaign_Status__c != 'Contacted'){
                                // Don't make any updates to this Contact because it is in an active WIP Call Campaign.
                            } /*else{
                                if(memberCampaignsMap.get('Drug Add') != null){
                                    if(c2.Call_Campaign__c != memberCampaignsMap.get('Drug Add')) {
                                        //c2.Call_Campaign__c = memberCampaignsMap.get('Drug Add');

                                        //updateContact = true;
                                    }
                                }
                            }*/
                        }
                    }

                    // Check if there is an existing Drug Removal Campaign.
                    // Both Drug_Removal_Date__c and Drug_Removal_Drug__c must be populated to process a drug removal.
                    if(c2.Drug_Removal_Date__c != null && c2.Drug_Removal_Drug__c != null) {
                        if(c2.Drug_Removal_Date__c == camp2.Effective_Date__c && camp2.Type == 'Drug List Change' && camp2.Sub_Type__c == 'Client Drug List Change - Removal') {
                            // Matching Drug Removal Campaign found, so now insert a new CampaignMember.
                            CampaignMember cm = new CampaignMember(
                                    CampaignId = camp2.Id,
                                    ContactId = c2.Id
                            );

                            insertCampaignMembers.add(cm);

                            existingDrugRemovalCampaign = true;
                        }
                    }
                }
            }

            System.debug('existingNewLiveCampaign value: ' + existingNewLiveCampaign);
            System.debug('existingDrugAddCampaign value: ' + existingDrugAddCampaign);
            System.debug('existingDrugRemovalCampaign value: ' + existingDrugRemovalCampaign);

            // If an existing Go Live Campaign isn't found, insert a new Campaign and then the Campaign Member.
            if(!existingNewLiveCampaign && (c2.Contact_Source__c == 'Lookback - New GL' || c2.Contact_Source__c == 'Lookback Lag - New GL' || c2.Contact_Source__c == 'New Lives - Post GL') && (c2.Member_Go_Live_Date__c != null || c2.Client_Go_Live_Date__c != null || c2.Benefit__r.Service_Offering_Start_Date__c != null)){
                if(c2.Contact_Source__c == 'Lookback - New GL' || c2.Contact_Source__c == 'New Lives - Post GL'){
                    campaignSubType = 'Go Live';
                } else if(c2.Contact_Source__c == 'Lookback Lag - New GL'){
                    campaignSubType = 'LAG';
                } else{
                    campaignSubType = 'Go Live';
                }

                System.debug('campaignType value: ' + campaignType);
                System.debug('campaignSubType value: ' + campaignSubType);

                if(campaignEffectiveDate != null) {
                    // Insert the new Campaign.
                    Campaign camp = new Campaign(
                            Name = c2.Benefit__r.Name,
                            Client_Account__c = c2.Client__c,
                            Benefit__c = c2.Benefit__c,
                            Effective_Date__c = campaignEffectiveDate,
                            Type = 'New Live',
                            Sub_Type__c = campaignSubType,
                            Master_ID__c = masterId
                    );

                    insert camp;

                    insertCampaigns.add(camp);

                    existingCampaigns.add(camp);

                    // Insert the new CampaignMember.
                    CampaignMember cm = new CampaignMember(
                            CampaignId = camp.Id,
                            ContactId = c2.Id
                    );

                    insertCampaignMembers.add(cm);
                }
            }

            // If an existing Drug Add Campaign isn't found, insert a new Campaign and then the Campaign Member.
            if(!existingDrugAddCampaign && c2.Drug_Add_Date__c != null){
                // Make sure the Campaign's Drug Add Date is after the Member_Go_Live_Date__c and Client_Go_Live_Date__c and Benefit__r.Service_Offering_Start_Date__c.
                if(c2.Member_Go_Live_Date__c != null && c2.Client_Go_Live_Date__c != null && c2.Benefit__r.Service_Offering_Start_Date__c != null){
                    if(c2.Drug_Add_Date__c > c2.Member_Go_Live_Date__c && c2.Drug_Add_Date__c > c2.Client_Go_Live_Date__c && c2.Drug_Add_Date__c > c2.Benefit__r.Service_Offering_Start_Date__c){
                        drugAtDateInPast = false;
                    }
                } else if(c2.Member_Go_Live_Date__c != null){
                    if(c2.Drug_Add_Date__c > c2.Member_Go_Live_Date__c){
                        drugAtDateInPast = false;
                    }
                } else if(c2.Benefit__r.Service_Offering_Start_Date__c != null){
                    if(c2.Drug_Add_Date__c > c2.Benefit__r.Service_Offering_Start_Date__c){
                        drugAtDateInPast = false;
                    }
                } else if(c2.Client_Go_Live_Date__c != null){
                    if(c2.Drug_Add_Date__c > c2.Client_Go_Live_Date__c){
                        drugAtDateInPast = false;
                    }
                }

                if(!drugAtDateInPast) {
                    // Insert the new Campaign.
                    Campaign camp = new Campaign(
                            Name = c2.Benefit__r.Name,
                            Client_Account__c = c2.Client__c,
                            Benefit__c = c2.Benefit__c,
                            Effective_Date__c = c2.Drug_Add_Date__c,
                            Type = 'Drug List Change',
                            Sub_Type__c = 'Client Drug List Change - Add',
                            Master_ID__c = c2.Benefit__c + '' + c2.Drug_Add_Date__c
                    );

                    insert camp;

                    insertCampaigns.add(camp);

                    existingCampaigns.add(camp);

                    // Insert the new CampaignMember.
                    CampaignMember cm = new CampaignMember(
                            CampaignId = camp.Id,
                            ContactId = c2.Id
                    );

                    insertCampaignMembers.add(cm);

                    // Check if this Contact is in an active WIP Call Campaign. If not, update its Call_Campaign__c and Call_Campaign_Status__c.
                    if(c2.Call_Campaign__r.Name == 'WIP' && c2.Call_Campaign_Status__c != '3rd Call Completed' && c2.Call_Campaign_Status__c != 'Contacted'){
                        // Don't make any updates to this Contact because it is in an active WIP Call Campaign.
                    } /*else{
                        if(memberCampaignsMap.get('Drug Add') != null){
                            if(c2.Call_Campaign__c != memberCampaignsMap.get('Drug Add')) {
                                //c2.Call_Campaign__c = memberCampaignsMap.get('Drug Add');

                                //updateContact = true;
                            }
                        }
                    }*/
                }
            }

            // If an existing Drug Removal Campaign isn't found, insert a new Campaign and then the Campaign Member.
            // Both Drug_Removal_Date__c and Drug_Removal_Drug__c must be populated to process a drug removal.
            if(!existingDrugRemovalCampaign && c2.Drug_Removal_Date__c != null && c2.Drug_Removal_Drug__c != null){
                // Make sure the Campaign's Drug Removal Date is after the Member_Go_Live_Date__c and Client_Go_Live_Date__c and Benefit__r.Service_Offering_Start_Date__c.
                if(c2.Member_Go_Live_Date__c != null && c2.Client_Go_Live_Date__c != null && c2.Benefit__r.Service_Offering_Start_Date__c != null){
                    if(c2.Drug_Removal_Date__c > c2.Member_Go_Live_Date__c && c2.Drug_Removal_Date__c > c2.Client_Go_Live_Date__c && c2.Drug_Removal_Date__c > c2.Benefit__r.Service_Offering_Start_Date__c){
                        drugRemovalDateInPast = false;
                    }
                } else if(c2.Member_Go_Live_Date__c != null){
                    if(c2.Drug_Removal_Date__c > c2.Member_Go_Live_Date__c){
                        drugRemovalDateInPast = false;
                    }
                } else if(c2.Benefit__r.Service_Offering_Start_Date__c != null){
                    if(c2.Drug_Removal_Date__c > c2.Benefit__r.Service_Offering_Start_Date__c){
                        drugRemovalDateInPast = false;
                    }
                } else if(c2.Client_Go_Live_Date__c != null){
                    if(c2.Drug_Removal_Date__c > c2.Client_Go_Live_Date__c){
                        drugRemovalDateInPast = false;
                    }
                }

                if(!drugRemovalDateInPast) {
                    // Insert the new Campaign.
                    Campaign camp = new Campaign(
                            Name = c2.Benefit__r.Name,
                            Client_Account__c = c2.Client__c,
                            Benefit__c = c2.Benefit__c,
                            Effective_Date__c = c2.Drug_Removal_Date__c,
                            Type = 'Drug List Change',
                            Sub_Type__c = 'Client Drug List Change - Removal',
                            Master_ID__c = c2.Benefit__c + '' + c2.Drug_Removal_Date__c
                    );

                    insert camp;

                    insertCampaigns.add(camp);

                    existingCampaigns.add(camp);

                    // Insert the new CampaignMember.
                    CampaignMember cm = new CampaignMember(
                            CampaignId = camp.Id,
                            ContactId = c2.Id
                    );

                    insertCampaignMembers.add(cm);
                }
            }

            // Check if this Contact should be updated.
            if(updateContact){
                updatedContacts.add(c2);
            }
        }

        System.debug('existingCampaigns.size() after Contact for loop value: ' + existingCampaigns.size());
        System.debug('existingCampaigns after Contact for loop value: ' + existingCampaigns);
        System.debug('insertCampaignMembers.size() value: ' + insertCampaignMembers.size());
        System.debug('insertCampaignMembers value: ' + insertCampaignMembers);
        System.debug('updatedContacts.size() value: ' + updatedContacts.size());
        System.debug('updatedContacts value: ' + updatedContacts);

        // Insert new Campaigns.
        //List<Database.SaveResult> cSrList = Database.insert(insertCampaigns, false);
        //insert insertCampaigns;

        // Insert Campaign Members and ignore duplicates.
        List<Database.SaveResult> cmSrList = Database.insert(insertCampaignMembers, false);

        //insert insertCampaignMembers;

        // Update Contacts.
        //List<Database.SaveResult> conSrList = Database.update(updatedContacts, false);
        //update updatedContacts;
    }

    global void finish(Database.BatchableContext bc){
        System.debug('In Finish ==>');
    }
}