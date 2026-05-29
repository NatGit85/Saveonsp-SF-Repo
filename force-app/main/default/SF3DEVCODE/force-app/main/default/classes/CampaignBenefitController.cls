public with sharing class CampaignBenefitController {

    // 🔎 Search campaigns by name
    @AuraEnabled(cacheable=true)
    public static List<Campaign> searchCampaigns(String searchTerm) {
        try {
            if (String.isEmpty(searchTerm)) {
                return new List<Campaign>();
            }
            searchTerm = '%' + searchTerm + '%';
            return [
                SELECT Id, Name, Type, Sub_Type__c, TypeFormula__c, 
                       Benefit__r.Name, Status, Effective_Date__c, 
                       Benefit__c, Client_Account__c
                FROM Campaign 
                WHERE Name LIKE :searchTerm 
                LIMIT 50
            ];
        } catch (Exception e) {
            System.debug('Error fetching campaigns: ' + e.getMessage());
            return new List<Campaign>();
        }
    }

    // ✅ NEW: Get Benefit Id from Campaign (used to auto-populate benefitId)
    @AuraEnabled(cacheable=true)
    public static Id getCampaignBenefit(Id campaignId) {
        if (String.isBlank(campaignId)) return null;

        try {
            Campaign c = [
                SELECT Benefit__c 
                FROM Campaign 
                WHERE Id = :campaignId 
                LIMIT 1
            ];
            return c.Benefit__c;
        } catch (Exception e) {
            System.debug('Error fetching Benefit__c from Campaign: ' + e.getMessage());
            return null;
        }
    }

    // 🔎 Get benefit name by Id
    @AuraEnabled(cacheable=true)
    public static String getBenefitName(String benefitId) {
        if (String.isEmpty(benefitId)) return null;
        try {
            Benefit__c benefit = [
                SELECT Name 
                FROM Benefit__c 
                WHERE Id = :benefitId 
                LIMIT 1
            ];
            return benefit.Name;
        } catch (Exception e) {
            System.debug('Error fetching benefit name: ' + e.getMessage());
            return null;
        }
    }

    // 🔎 Search Contacts with multiple filters
    @AuraEnabled(cacheable=true)
    public static List<Contact> searchContacts(
        String contactSource, 
        String goLiveDate, 
        String patientStatus, 
        String drugAddDate, 
        String benefitId, 
        String lastName, 
        String clientAccountId,
        String campaignId,
        Boolean fetchAllMembers
    ) {
        try {
            Set<Id> existingCampaignMemberIds = new Set<Id>();

            // 📝 Exclude already added campaign members
            if (!String.isEmpty(campaignId)) {
                for (CampaignMember cm : [
                    SELECT ContactId 
                    FROM CampaignMember 
                    WHERE CampaignId = :campaignId
                ]) {
                    if (cm.ContactId != null) {
                        existingCampaignMemberIds.add(cm.ContactId);
                    }
                }
            }

            String query = 'SELECT Id, Name, LastName, Benefit__c, Benefit__r.Name, ' +
                           'Client__c, Client__r.Name ' +
                           'FROM Contact WHERE RecordType.Name = \'Member\'';

            if (!String.isEmpty(benefitId)) {
                query += ' AND Benefit__c = \'' + String.escapeSingleQuotes(benefitId) + '\'';
            }
            if (!String.isEmpty(clientAccountId)) {
                query += ' AND Client__c = \'' + String.escapeSingleQuotes(clientAccountId) + '\'';
            }
            if (!existingCampaignMemberIds.isEmpty()) {
                query += ' AND Id NOT IN :existingCampaignMemberIds';
            }
            if (!String.isEmpty(contactSource)) {
                query += ' AND Contact_Source__c = \'' + String.escapeSingleQuotes(contactSource) + '\'';
            }
            if (!String.isEmpty(goLiveDate)) {
                query += ' AND Client_Go_Live_Date__c = ' + goLiveDate;
            }
            if (!String.isEmpty(patientStatus)) {
                query += ' AND Patient_Status__c = \'' + String.escapeSingleQuotes(patientStatus) + '\'';
            }
            if (!String.isEmpty(drugAddDate)) {
                query += ' AND Drug_Add_Date__c = ' + drugAddDate;
            }
            if (!String.isEmpty(lastName)) {
                query += ' AND LastName LIKE \'%' + String.escapeSingleQuotes(lastName) + '%\'';
            }

            return Database.query(query);

        } catch (Exception e) {
            System.debug('Error fetching contacts: ' + e.getMessage());
            return new List<Contact>();
        }
    }

    // 🔗 Add contacts to campaign
    @AuraEnabled
    public static void addCampaignMembers(List<String> contactIds, String campaignId) {
        try {
            if (contactIds == null || contactIds.isEmpty()) {
                throw new IllegalArgumentException('No contacts selected.');
            }
            if (String.isEmpty(campaignId)) {
                throw new IllegalArgumentException('Invalid Campaign ID.');
            }

            List<CampaignMember> members = new List<CampaignMember>();
            for (String contactId : contactIds) {
                members.add(new CampaignMember(CampaignId = campaignId, ContactId = contactId));
            }
            insert members;

        } catch (Exception e) {
            System.debug('Error adding contacts to campaign: ' + e.getMessage());
        }
    }

    // ✅ Search Last Names dynamically (safe — prevents SOQL injection, no bind errors)
    @AuraEnabled(cacheable=true)
    public static List<String> searchLastNames(String searchTerm, String effectiveDate) {

        Set<String> lastNames = new Set<String>();

        try {
            String searchPattern = '%' + (String.isBlank(searchTerm) ? '' : String.escapeSingleQuotes(searchTerm)) + '%';

            List<AggregateResult> results;

            // If effective date is provided, filter by Campaign Effective Date
            if (!String.isEmpty(effectiveDate)) {
                Date effDate = Date.valueOf(effectiveDate); // Safe date conversion

                results = [
                    SELECT LastName 
                    FROM Contact 
                    WHERE RecordType.Name = 'Member' 
                    AND LastName != null 
                    AND LastName LIKE :searchPattern 
                    AND Id IN (
                        SELECT ContactId 
                        FROM CampaignMember 
                        WHERE Campaign.Effective_Date__c = :effDate
                    )
                    GROUP BY LastName 
                    ORDER BY LastName 
                    LIMIT 1000
                ];

            } else {
                results = [
                    SELECT LastName 
                    FROM Contact 
                    WHERE RecordType.Name = 'Member' 
                    AND LastName != null 
                    AND LastName LIKE :searchPattern 
                    GROUP BY LastName 
                    ORDER BY LastName 
                    LIMIT 1000
                ];
            }

            for (AggregateResult ar : results) {
                String lname = (String) ar.get('LastName');
                if (!String.isBlank(lname)) {
                    lastNames.add(lname);
                }
            }

        } catch (Exception e) {
            System.debug('Error fetching last names: ' + e.getMessage());
        }

        return new List<String>(lastNames);
    }

    // 🔎 Fetch Contact Names from campaign members
    @AuraEnabled(cacheable=true)
    public static List<String> fetchContactNames(String campaignId) {
        List<String> contactNames = new List<String>();

        try {
            if (String.isEmpty(campaignId)) {
                return contactNames;
            }

            for (CampaignMember cm : [
                SELECT Contact.Name 
                FROM CampaignMember 
                WHERE CampaignId = :campaignId 
                  AND ContactId != null 
                  AND Contact.Name != null
            ]) {
                if (cm.Contact != null && cm.Contact.Name != null) {
                    contactNames.add(cm.Contact.Name);
                }
            }

        } catch (Exception e) {
            System.debug('Error fetching contact names: ' + e.getMessage());
        }

        return contactNames;
    }

}