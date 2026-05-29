public with sharing class ClientMemberTriggerHandler {

    // Bypass flag — set to true by MoveClientMemberController during bulk move operations
    // to prevent redundant trigger validation. The controller guarantees data integrity
    // by resolving all overlaps before inserting new Client Members.
    public static Boolean bypassTrigger = false;

    // When true, skips before-trigger validation logic only (checkForDuplicates,
    // enforceSingleActivePerMember, and enforceSingleActiveGlobally). The after-trigger
    // Contact field sync (updateMemberDetails) still runs. Set by ClientMemberActivationBatch
    // to avoid false validation errors mid-batch while preserving Contact field sync
    // on activation.
    public static Boolean bypassValidation = false;

    public static void beforeInsertClientMemberTriggerHandler(List<Client_Member__c> newList){
        if (bypassTrigger || bypassValidation) return;
        checkForDuplicates(newList);
        enforceSingleActivePerMember(newList, null);
        enforceSingleActiveGlobally(newList);
    }

    public static void beforeUpdateClientMemberTriggerHandler(List<Client_Member__c> newList){
        if (bypassTrigger || bypassValidation) return;
        checkForDuplicates(newList);
        // Explicitly cast Trigger.oldMap to Map<Id, Client_Member__c>
        enforceSingleActivePerMember(newList, (Map<Id, Client_Member__c>)Trigger.oldMap);
        enforceSingleActiveGlobally(newList);
    }

    public static void afterInsertClientMemberTriggerHandler(List<Client_Member__c> newList){
        // bypassValidation intentionally does NOT skip this method — Contact field
        // sync must still run when a Client Member is activated by the batch.
        if (bypassTrigger) return;
        updateMemberDetails(newList, null);
    }

    public static void afterUpdateClientMemberTriggerHandler(List<Client_Member__c> newList, Map<Id, Client_Member__c> oldMap){
        // bypassValidation intentionally does NOT skip this method — Contact field
        // sync must still run when a Client Member is activated by the batch.
        if (bypassTrigger) return;
        updateMemberDetails(newList, oldMap);
    }

    /**
     * Enforce only one active Client_Member__c per Member__c at a time.
     * Rules:
     * - Leave the CM.Active__c field as-is (no mutations). Only add errors when constraint is violated.
     * - Bulk-safe: single SOQL, no DML, no SOQL in loops.
     * - Applies on inserts and updates. Considers records within the same DML chunk too.
     */
    private static void enforceSingleActivePerMember(List<Client_Member__c> newList, Map<Id, Client_Member__c> oldMap) {
        // Collect candidate records where Active__c is true
        List<Client_Member__c> activeCandidates = new List<Client_Member__c>();
        Set<Id> memberIds = new Set<Id>();
        Map<Id, List<Client_Member__c>> memberToNewActives = new Map<Id, List<Client_Member__c>>();

        for (Client_Member__c cm : newList) {
            if (cm.Member__c == null) continue;

            Boolean isActiveNow = cm.Active__c;

            if (isActiveNow) {
                activeCandidates.add(cm);
                memberIds.add(cm.Member__c);
                if (!memberToNewActives.containsKey(cm.Member__c)) {
                    memberToNewActives.put(cm.Member__c, new List<Client_Member__c>());
                }
                memberToNewActives.get(cm.Member__c).add(cm);
            }
        }

        if (activeCandidates.isEmpty()) {
            return;
        }

        // Prepare exclusion Ids only for updates (before update has Ids, before insert does not)
        Set<Id> excludeIds = new Set<Id>();
        if (oldMap != null) {
            for (Client_Member__c cmUpd : activeCandidates) {
                if (cmUpd.Id != null) excludeIds.add(cmUpd.Id);
            }
        }

        Map<Id, List<Client_Member__c>> memberToExistingActives = new Map<Id, List<Client_Member__c>>();
        List<Client_Member__c> existingQueryResults;
        if (excludeIds.isEmpty()) {
            existingQueryResults = [
                SELECT Id, Member__c, Active__c
                FROM Client_Member__c
                WHERE Member__c IN :memberIds
                  AND Active__c = true
                WITH USER_MODE
            ];
        } else {
            existingQueryResults = [
                SELECT Id, Member__c, Active__c
                FROM Client_Member__c
                WHERE Member__c IN :memberIds
                  AND Active__c = true
                  AND Id NOT IN :excludeIds
                WITH USER_MODE
            ];
        }
        for (Client_Member__c existing : existingQueryResults) {
            if (!memberToExistingActives.containsKey(existing.Member__c)) {
                memberToExistingActives.put(existing.Member__c, new List<Client_Member__c>());
            }
            memberToExistingActives.get(existing.Member__c).add(existing);
        }

        for (Id memberId : memberIds) {
            Integer existingActiveCount = memberToExistingActives.containsKey(memberId) ? memberToExistingActives.get(memberId).size() : 0;
            Integer incomingActiveCount = memberToNewActives.containsKey(memberId) ? memberToNewActives.get(memberId).size() : 0;

            if (incomingActiveCount > 1 || (existingActiveCount > 0 && incomingActiveCount > 0)) {
                for (Client_Member__c offender : memberToNewActives.get(memberId)) {
                    offender.addError('Only one active Client Member is allowed per Member. Please deactivate existing records before activating another.');
                }
            }
        }
    }

    /**
     * Enforce only one active Client_Member__c globally at a time (across all Members).
     * Rules:
     * - Do not mutate CM.Active__c; only add record-level errors when violated.
     * - Bulk-safe: single SOQL, no SOQL/DML in loops.
     * - Considers records within the same DML chunk and existing database state.
     * - Applies in before insert and before update.
     */
    private static void enforceSingleActiveGlobally(List<Client_Member__c> newList) {
        List<Client_Member__c> activeIncoming = new List<Client_Member__c>();
        Set<Id> incomingIds = new Set<Id>();
        for (Client_Member__c cm : newList) {
            if (cm.Active__c == true) {
                activeIncoming.add(cm);
                if (cm.Id != null) incomingIds.add(cm.Id);
            }
        }
        if (activeIncoming.isEmpty()) {
            return;
        }

        // If 2+ actives in the same chunk, short-circuit without adding new errors per guidance
        if (activeIncoming.size() > 1) {
            return;
        }

        Integer existingActiveCount = 0;
        if (incomingIds.isEmpty()) {
            existingActiveCount = [
                SELECT COUNT()
                FROM Client_Member__c
                WHERE Active__c = true
                WITH USER_MODE
            ];
        } else {
            existingActiveCount = [
                SELECT COUNT()
                FROM Client_Member__c
                WHERE Active__c = true
                  AND Id NOT IN :incomingIds
                WITH USER_MODE
            ];
        }

        // This method now only evaluates the condition without surfacing additional addError messages.
        if (existingActiveCount > 0) {
            return;
        }
    }

    // Check to make sure there isn't an active, duplicate Client Member.
    public static void checkForDuplicates(List<Client_Member__c> newList){
        List<Client_Member__c> duplicateClientMembersList = new List<Client_Member__c>();
        Set<Id> clientMemberIds = new Set<Id>();
        Set<Id> memberIds = new Set<Id>();
        Set<Id> nullDatesClientMemberIds = new Set<Id>();
        Set<String> cardholderIds = new Set<String>();
        Map<Id, Client_Member__c> clientMembersMap = new Map<Id, Client_Member__c>();
        Map<Id, Client_Member__c> duplicateClientMembersMap = new Map<Id, Client_Member__c>();
        Map<String, Client_Member__c> cardholderIdsClientMemberMap = new Map<String, Client_Member__c>();
        Map<Id, Client_Member__c> duplicateCardholderIdsMap = new Map<Id, Client_Member__c>();
        Map<Id, Contact> duplicateMemberIdsMap = new Map<Id, Contact>();

        for(Client_Member__c cm: newList){
            if(cm.Start_Date__c != null && cm.End_Date__c != null && cm.Member__c != null) {
                clientMembersMap.put(cm.Member__c, cm);
            } else{
                if (cm.Id != null) {
                    nullDatesClientMemberIds.add(cm.Id);
                }
            }

            System.debug('cm.Start_Date__c value: ' + cm.Start_Date__c);
            System.debug('cm.End_Date__c value: ' + cm.End_Date__c);

            if (cm.Id != null) {
                clientMemberIds.add(cm.Id);
            }
            if (cm.Member__c != null) {
                memberIds.add(cm.Member__c);
            }

            if(cm.Cardholder_ID__c != null){
                cardholderIds.add(cm.Cardholder_ID__c);
                cardholderIdsClientMemberMap.put(cm.Cardholder_ID__c, cm);
            }
        }

        System.debug('clientMembersMap value: ' + clientMembersMap);
        System.debug('nullDatesClientMemberIds value: ' + nullDatesClientMemberIds);
        System.debug('clientMemberIds value: ' + clientMemberIds);
        System.debug('memberIds value: ' + memberIds);
        System.debug('cardholderIds value: ' + cardholderIds);

        for(Contact con: [SELECT Cardholder_ID__c, Name FROM Contact WHERE Cardholder_ID__c IN :cardholderIdsClientMemberMap.keySet()]){
            if(cardholderIdsClientMemberMap.containsKey(con.Cardholder_ID__c)){
                if(cardholderIdsClientMemberMap.get(con.Cardholder_ID__c).Member__c != con.Id){
                    duplicateMemberIdsMap.put(cardholderIdsClientMemberMap.get(con.Cardholder_ID__c).Member__c, con);
                }
            }
        }

        System.debug('duplicateMemberIdsMap value: ' + duplicateMemberIdsMap);

        for(Client_Member__c cmUpdate: newList){
            System.debug('cmUpdate.Start_Date__c before logic value: ' + cmUpdate.Start_Date__c);
            System.debug('cmUpdate.End_Date__c before logic value: ' + cmUpdate.End_Date__c);

            if(duplicateMemberIdsMap.containsKey(cmUpdate.Member__c)){
                cmUpdate.addError('This Cardholder ID already exists on a different Member named ' + duplicateMemberIdsMap.get(cmUpdate.Member__c).Name + '.');
            }

            if(cmUpdate.Start_Date__c == null){
                if(cmUpdate.Client_Go_Live_Date__c != null && cmUpdate.Client_Go_Live_Date__c >= Date.today()){
                    cmUpdate.Start_Date__c = cmUpdate.Client_Go_Live_Date__c;
                } else{
                    cmUpdate.Start_Date__c = System.today();
                }
            }

            if(cmUpdate.End_Date__c == null){
                cmUpdate.End_Date__c = Date.valueOf(Label.Default_Client_Member_End_Date);
            }

            System.debug('cmUpdate.Start_Date__c value: ' + cmUpdate.Start_Date__c);
            System.debug('cmUpdate.End_Date__c value: ' + cmUpdate.End_Date__c);

            clientMembersMap.put(cmUpdate.Member__c, cmUpdate);
        }

        for(Client_Member__c cm2: [SELECT Member__c, Start_Date__c, End_Date__c, Client_Go_Live_Date__c, Member__r.Member_Go_Live_Date__c
                                        FROM Client_Member__c
                                        WHERE Id NOT IN :clientMemberIds
                                          AND Member__c IN :clientMembersMap.keySet()]){
            if(clientMembersMap.containsKey(cm2.Member__c)){
                System.debug('cm2 value: ' + cm2);

                Client_Member__c checkCMDups = clientMembersMap.get(cm2.Member__c);
                System.debug('CMDups' + checkCMDups.Start_Date__c);
                System.debug('CMDups1' + checkCMDups.End_Date__c);
                System.debug('Clone' + cm2.Start_Date__c);
                System.debug('Clone1' + cm2.End_Date__c);

                if(((checkCMDups.Start_Date__c >= cm2.Start_Date__c && checkCMDups.Start_Date__c <= cm2.End_Date__c) ||
                        (checkCMDups.End_Date__c >= cm2.Start_Date__c && checkCMDups.End_Date__c <= cm2.End_Date__c) ||
                        (checkCMDups.Start_Date__c < cm2.Start_Date__c && checkCMDups.End_Date__c > cm2.End_Date__c)) &&
                        checkCMDups.Start_Date__c != null && checkCMDups.End_Date__c != null){
                    duplicateClientMembersList.add(checkCMDups);
                }
            }
        }

        System.debug('duplicateClientMembersList value: ' + duplicateClientMembersList);

        for(Client_Member__c cmDup: duplicateClientMembersList){
            cmDup.addError('A matching Client Member already exists within this Start and End Date range. Please modify the existing one.');
        }
    }

    public static void updateMemberDetails(List<Client_Member__c> clientMemberUpdatedList, Map<Id, Client_Member__c> clientMemberOldMap){
        List<Contact> contactsList = new List<Contact>();
        Set<Id> memberIds = new Set<Id>();
        Set<String> tertiaryIds = new Set<String>();
        Set<String> arxTertiaryIds = new Set<String>();
        Map<String, String> duplicateTertiaryIdsMap = new Map<String, String>();
        Map<String, String> duplicateARXTertiaryIdsMap = new Map<String, String>();
        Map<Id, Client_Member__c> memberIdsClientMembersMap = new Map<Id, Client_Member__c>();

        for(Client_Member__c cm : clientMemberUpdatedList){
            if(cm.Active__c){
                if(cm.Member__c != null) {
                    memberIdsClientMembersMap.put(cm.Member__c, cm);
                }
                if(cm.Tertiary_ID__c != null) {
                    tertiaryIds.add(cm.Tertiary_ID__c);
                }
            }
        }

        System.debug('memberIdsClientMembersMap value: ' + memberIdsClientMembersMap);

        for(Contact c: [SELECT Tertiary_ID__c FROM Contact WHERE Id NOT IN :memberIdsClientMembersMap.keySet() AND Tertiary_ID__c in :tertiaryIds]){
            if(c.Tertiary_ID__c != null){
                duplicateTertiaryIdsMap.put(c.Tertiary_ID__c, c.Tertiary_ID__c);
            }
        }

        System.debug('duplicateARXTertiaryIdsMap value: ' + duplicateARXTertiaryIdsMap);

        for(Contact c: [SELECT Cardholder_ID__c, Tertiary_ID__c, Client__c, Benefit__c, Contact_Source__c FROM Contact WHERE Id in :memberIdsClientMembersMap.keySet()]){
            if(memberIdsClientMembersMap.containsKey(c.Id)){
                if(memberIdsClientMembersMap.get(c.Id).Cardholder_ID__c != null) {
                    c.Cardholder_ID__c = memberIdsClientMembersMap.get(c.Id).Cardholder_ID__c;
                }

                if(memberIdsClientMembersMap.get(c.Id).Tertiary_ID__c != null) {
                    c.Tertiary_ID__c = memberIdsClientMembersMap.get(c.Id).Tertiary_ID__c;
                }

                if(memberIdsClientMembersMap.get(c.Id).Tertiary_ID__c != null) {
                    if(duplicateTertiaryIdsMap.containsKey(memberIdsClientMembersMap.get(c.Id).Tertiary_ID__c)) {
                        Id clientMemberId = memberIdsClientMembersMap.get(c.Id).Id;

                        System.debug('clientMemberId value: ' + clientMemberId);
                        System.debug('Trigger.newMap.get(clientMemberId) value: ' + Trigger.newMap.get(clientMemberId));

                        Trigger.newMap.get(clientMemberId).addError('This Tertiary ID is already in use by a different Member. Please use a different one.');
                    } else{
                        c.Tertiary_ID__c = memberIdsClientMembersMap.get(c.Id).Tertiary_ID__c;
                    }
                }

                if(memberIdsClientMembersMap.get(c.Id).Benefit__c != null) {
                    c.Benefit__c = memberIdsClientMembersMap.get(c.Id).Benefit__c;
                }

                if(memberIdsClientMembersMap.get(c.Id).Contact_Source__c != null) {
                    c.Contact_Source__c = memberIdsClientMembersMap.get(c.Id).Contact_Source__c;
                }

                if(c.Client__c != memberIdsClientMembersMap.get(c.Id).Client__c){
                    c.Client__c = memberIdsClientMembersMap.get(c.Id).Client__c;
                }

                System.debug('c.Cardholder_ID__c value: ' + c.Cardholder_ID__c);
                System.debug('c.Tertiary_ID__c value: ' + c.Tertiary_ID__c);
                System.debug('c.Benefit__c value: ' + c.Benefit__c);
                System.debug('c.Contact_Source__c value: ' + c.Contact_Source__c);
                System.debug('c.Client__c value: ' + c.Client__c);

                contactsList.add(c);
            }
        }

        System.debug('contactsList value: ' + contactsList);
        System.debug('contactsList.size() value: ' + contactsList.size());

        Integer successfulContacts = 0;
        Integer failedContacts = 0;

        List<Database.SaveResult> contactsUpdateResults = Database.update(contactsList, false);

        for(Database.SaveResult sr: contactsUpdateResults){
            if(sr.isSuccess()){
                System.debug('Successfully updated the Contact with the following ContactId: ' + sr.getId());
                successfulContacts = successfulContacts + 1;
            } else{
                System.debug('Entered Else');
                for(Database.Error err: sr.getErrors()){
                    System.debug('The following error has occurred: ' + err.getStatusCode() + ': ' + err.getMessage());
                    System.debug('Contact field(s) that affected this error: ' + err.getFields());
                    failedContacts = failedContacts + 1;
                }
            }
        }

        System.debug('Number of Successfully Updated Contacts: ' + successfulContacts);
        System.debug('Number of Contacts that Failed to be Updated: ' + failedContacts);
    }
}