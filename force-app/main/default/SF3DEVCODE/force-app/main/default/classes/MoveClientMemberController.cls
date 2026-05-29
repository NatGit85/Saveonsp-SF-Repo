/*SFT- 4135 - Move Member, Member Event 
Loads 1000 members at a time and user moves batches sequentially with full control
Update Move Member Controller to exclude members with a Patient Status set to "Excluded"
Update Move Client Members - Select Members list to display the # of members moving/selected?
Add number selected to the Success Message.

Performance optimizations:
- Bypass trigger during bulk move operation (trigger validations redundant; controller guarantees data integrity)
- Consolidated 3x Client_Member__c DML updates into single update to reduce trigger executions
- Tightened overlappingHistory query to exclude null end dates and already-processed records

JMM Fix - Future-dated move support:
- New CM inserted as inactive (Active__c = false) when startDate > today
- Old CM left active with end date intact when startDate > today
- remainingActives loop skips deactivation for future-dated moves
- Contact fields only updated when startDate <= today; a daily batch job handles future-dated moves
- Contact update now includes Tertiary_ID__c and Cardholder_ID__c to match trigger parity
*/
public with sharing class MoveClientMemberController {

    @AuraEnabled
    public static Integer getTotalMemberCount(String clientId,String targetClientId){
        // Backward-compatible method signature: delegate to the new implementation without targetClientId.
        return getTotalMemberCount2(clientId, targetClientId);
    }
    @AuraEnabled
    // New overload that accepts targetClientId to exclude members already active on target client
    public static Integer getTotalMemberCount2(String clientId, String targetClientId){
        // Only count active client members whose Start_Date__c is today or earlier,
        // and exclude members with Patient_Status = 'Excluded'.
        // Also ensure Member__c is not null.

        if (targetClientId == null) {
            // Simple static query when no target client provided
            return [
                SELECT COUNT()
                FROM Client_Member__c
                WHERE Active__c = true
                  AND Client__c = :clientId
                  AND Member__c != null
                  AND (Member__r.Patient_Status__c = null
                       OR Member__r.Patient_Status__c != 'Excluded')
                 
            ];
        }

        // When targetClientId provided, first collect Member Ids that already exist on target client
        Set<Id> targetMemberIds = new Set<Id>();
        for (Client_Member__c cm : [
            SELECT Member__c
            FROM Client_Member__c
            WHERE Client__c = :targetClientId
             AND Active__c = true
              AND Member__c != null
              AND  Start_Date__c >= TODAY
        ]) {
                targetMemberIds.add(cm.Member__c);
            }

        // If no members on target, run the same simple count
        if (targetMemberIds.isEmpty()) {
            return [
                SELECT COUNT()
                FROM Client_Member__c
                WHERE Active__c = true
                  AND Client__c = :clientId
                  AND Member__c != null
                  AND (Member__r.Patient_Status__c = null
                       OR Member__r.Patient_Status__c != 'Excluded')
                 
            ];
        }

        // Otherwise exclude those member ids
        return [
            SELECT COUNT()
            FROM Client_Member__c
            WHERE Active__c = true
              AND Client__c = :clientId
              AND Member__c != null
              AND (Member__r.Patient_Status__c = null
                   OR Member__r.Patient_Status__c != 'Excluded')
              
              AND Member__c NOT IN :targetMemberIds
        ];
    }

    @AuraEnabled
    public static List<Client_Member__c> getAllMembers(String clientId, String targetClientId,Integer offsetVal, Integer limitVal){
        // Backward-compatible delegate to new method signature that accepts targetClientId = null
        return getAllMembers2(clientId, targetClientId, offsetVal, limitVal);
    }
@AuraEnabled
    // New overload that accepts targetClientId to exclude members already active on target client
    public static List<Client_Member__c> getAllMembers2(String clientId, String targetClientId, Integer offsetVal, Integer limitVal){
        if (offsetVal == null) offsetVal = 0;
        if (limitVal == null || limitVal > 1000) limitVal = 1000;

        // If no targetClientId provided, run the simple static query with binds
        if (targetClientId == null) {
            return [
                SELECT Active__c,
                       Start_Date__c,
                       End_Date__c,
                       Cardholder_ID__c,
                       ARX_Tertiary__c,
                       Client__r.Client_Termination_Date__c,
                       Tertiary_ID__c,
                       Eversana_Tertiary__c,
                       Member__c,
                       Contact_Source__c,
                       Member__r.Patient_Status__c,
                       Member__r.Name,
                       Member__r.Cardholder_ID__c,
                       Member__r.Tertiary_ID__c,
                       Member__r.Drug_Add_Date__c,
                       Member__r.Member_Go_Live_Date__c,
                       Member__r.Call_Campaign__c,
                       Member__r.Call_Campaign_Status__c
                FROM Client_Member__c
                WHERE Active__c = true
                  AND Client__c = :clientId
                  AND Member__c != null
                  AND (Member__r.Patient_Status__c = null
                       OR Member__r.Patient_Status__c != 'Excluded')
                 
                ORDER BY Member__r.FirstName, Member__r.LastName
                LIMIT :limitVal
                OFFSET :offsetVal
            ];
        }
            // When targetClientId provided, first collect Member Ids that already exist on target client
        Set<Id> targetMemberIds = new Set<Id>();
        for (Client_Member__c cm : [
            SELECT Member__c
            FROM Client_Member__c
            WHERE Client__c = :targetClientId
            AND Member__c != null
            AND Active__c = true
            AND Start_Date__c >= TODAY
            ]) {
                targetMemberIds.add(cm.Member__c);
            }
        system.debug(targetMemberIds);
        // If no members on target, run the simple query
        if (targetMemberIds.isEmpty()) {
            return [
                SELECT Active__c,
                       Start_Date__c,
                       End_Date__c,
                       Cardholder_ID__c,
                       ARX_Tertiary__c,
                       Client__r.Client_Termination_Date__c,
                       Tertiary_ID__c,
                       Eversana_Tertiary__c,
                       Member__c,
                       Contact_Source__c,
                       Member__r.Patient_Status__c,
                       Member__r.Name,
                       Member__r.Cardholder_ID__c,
                       Member__r.Tertiary_ID__c,
                       Member__r.Drug_Add_Date__c,
                       Member__r.Member_Go_Live_Date__c,
                       Member__r.Call_Campaign__c,
                       Member__r.Call_Campaign_Status__c
                FROM Client_Member__c
                WHERE Active__c = true
                  AND Client__c = :clientId
                  AND Member__c != null
                  AND (Member__r.Patient_Status__c = null
                       OR Member__r.Patient_Status__c != 'Excluded')
                 
                ORDER BY Member__r.FirstName, Member__r.LastName
                LIMIT :limitVal
                OFFSET :offsetVal
            ];
        }

        // Otherwise exclude those member ids using a bind on the set
        return [
            SELECT Active__c,
                   Start_Date__c,
                   End_Date__c,
                   Cardholder_ID__c,
                   ARX_Tertiary__c,
                   Client__r.Client_Termination_Date__c,
                   Tertiary_ID__c,
                   Eversana_Tertiary__c,
                   Member__c,
                   Contact_Source__c,
                   Member__r.Patient_Status__c,
                   Member__r.Name,
                   Member__r.Cardholder_ID__c,
                   Member__r.Tertiary_ID__c,
                   Member__r.Drug_Add_Date__c,
                   Member__r.Member_Go_Live_Date__c,
                   Member__r.Call_Campaign__c,
                   Member__r.Call_Campaign_Status__c
            FROM Client_Member__c
            WHERE Active__c = true
              AND Client__c = :clientId
              AND Member__c != null
              AND (Member__r.Patient_Status__c = null
                   OR Member__r.Patient_Status__c != 'Excluded')
             
            AND Member__c NOT IN :targetMemberIds
            ORDER BY Member__r.FirstName, Member__r.LastName
            LIMIT :limitVal
            OFFSET :offsetVal
        ];
    }

    @AuraEnabled
    public static void moveMembersToNewClient(String newClientId,
                                              String benefitId,
                                              String contactSource,
                                              Date startDate,
                                              List<Client_Member__c> selectedCM){
        try {
            if (selectedCM != null && selectedCM.size() > 1000) {
                throw new AuraHandledException(
                    'You have selected more than the maximum allowed 1000 members. ' +
                    'Please reduce your selection to 1000 or fewer and try again.'
                );
            }

            if (selectedCM == null || selectedCM.isEmpty()) {
                return;
            }

            final Boolean hasContactSource = (contactSource != null);
            final Date defaultEndDate      = Date.valueOf(Label.Default_Client_Member_End_Date);
            final Boolean isFutureMove     = (startDate > Date.today()); // JMM Fix

            List<Client_Member__c> inactiveClientMembersList = new List<Client_Member__c>();
            List<Client_Member__c> activeClientMembersList   = new List<Client_Member__c>();
            List<Contact>          updateContactsList        = new List<Contact>();

            // JMM Fix - map Member Id to CM so we can source all five contact fields below
            Map<Id, Client_Member__c> memberIdToCMMap = new Map<Id, Client_Member__c>();

            // Build inactive (old) and active (new) Client Members
            for (Client_Member__c cm : selectedCM) {
                if (cm.Member__c != null) {
                    memberIdToCMMap.put(cm.Member__c, cm);
                }

            // End date is always one day before the new CM's start date,
            // regardless of whether the move is future-dated.
           cm.End_Date__c = startDate.addDays(-1);

           if (isFutureMove) {
               // Future-dated move: leave the old CM active until the move date
               // arrives. A daily batch job flips Active__c = false on that date.
              cm.Active__c = true;
           } else {
              // Same-day or past move: deactivate immediately.
             cm.Active__c = false;
           }

           inactiveClientMembersList.add(cm);

                // Create the new Client Member on the new client
                Client_Member__c newCM = new Client_Member__c();
                newCM.Client__c            = newClientId;
                newCM.Benefit__c           = benefitId;
                newCM.Contact_Source__c    = hasContactSource ? contactSource : cm.Contact_Source__c;
                newCM.Active__c            = !isFutureMove; // JMM Fix
                newCM.Start_Date__c        = startDate;
                newCM.End_Date__c          = defaultEndDate;
                newCM.Cardholder_ID__c     = cm.Member__r.Cardholder_ID__c;
                newCM.Tertiary_ID__c       = cm.Member__r.Tertiary_ID__c;
                newCM.Eversana_Tertiary__c = cm.Eversana_Tertiary__c;
                newCM.Member__c            = cm.Member__c;
                newCM.ARX_Tertiary__c      = cm.ARX_Tertiary__c;
                activeClientMembersList.add(newCM);
            }

            // JMM Fix - Only update Contact fields when startDate <= today.
            // For future-dated moves a daily batch job will copy fields once the
            // new CM's start date arrives and it becomes active.
            if (!isFutureMove && !memberIdToCMMap.isEmpty()) { // JMM Fix
                for (Contact con : [
                    SELECT Id,
                           Benefit__c,
                           Client__c,
                           Contact_Source__c,
                           Cardholder_ID__c,
                           Tertiary_ID__c,
                           Drug_Add_Date__c,
                           Member_Go_Live_Date__c,
                           Call_Campaign__c,
                           Call_Campaign_Status__c
                    FROM Contact
                    WHERE Id IN :memberIdToCMMap.keySet()
                ]) {
                    Client_Member__c sourceCM = memberIdToCMMap.get(con.Id); // JMM Fix

                    con.Benefit__c       = benefitId;
                    con.Client__c        = newClientId;

                    // JMM Fix - Cardholder_ID__c and Tertiary_ID__c: match trigger parity,
                    // only overwrite if the source CM has a value
                    if (sourceCM.Member__r.Cardholder_ID__c != null) { // JMM Fix
                        con.Cardholder_ID__c = sourceCM.Member__r.Cardholder_ID__c; // JMM Fix
                    } // JMM Fix
                    if (sourceCM.Member__r.Tertiary_ID__c != null) { // JMM Fix
                        con.Tertiary_ID__c = sourceCM.Member__r.Tertiary_ID__c; // JMM Fix
                    } // JMM Fix

                    if (hasContactSource) {
                        con.Contact_Source__c = contactSource;
                    } else if (con.Contact_Source__c == null) {
                        con.Contact_Source__c = 'Migrating';
                    }

                    con.Drug_Add_Date__c        = null;
                    con.Member_Go_Live_Date__c  = null;
                    con.Call_Campaign__c        = null;
                    con.Call_Campaign_Status__c = null;

                    updateContactsList.add(con);
                }
            } // JMM Fix

            // Build set of Member Ids being moved
            Set<Id> movedMemberIds = new Set<Id>(memberIdToCMMap.keySet()); // JMM Fix - reuse existing map

            // 1) Deactivate ALL active Client Members and resolve overlapping history
            //    Use a single consolidated DML update to minimize trigger executions.
            if (!movedMemberIds.isEmpty()) {

                // Bypass trigger during bulk move — controller guarantees data integrity
                // by resolving all overlaps before inserting new CMs.
                ClientMemberTriggerHandler.bypassTrigger = true;

                try {
                    // Consolidate all CM updates into a single map to deduplicate and
                    // reduce to one DML statement (and therefore one trigger execution).
                    Map<Id, Client_Member__c> allCMsToUpdate = new Map<Id, Client_Member__c>();

                    // Add selected CMs — active flag and end date already set correctly above
                    for (Client_Member__c cm : inactiveClientMembersList) {
                        allCMsToUpdate.put(cm.Id, cm);
                    }

                    // Query and add any other active CMs for these members not already captured
                    List<Client_Member__c> remainingActives = [
                        SELECT Id, End_Date__c, Active__c
                        FROM Client_Member__c
                        WHERE Active__c = true
                          AND Member__c IN :movedMemberIds
                          AND Id NOT IN :allCMsToUpdate.keySet()
                    ];
                    for (Client_Member__c cmOther : remainingActives) {
                        if (isFutureMove) { // JMM Fix
                            // Leave this CM active; it should remain active until the move date
                            continue; // JMM Fix
                        } // JMM Fix
                        cmOther.Active__c   = false;
                        cmOther.End_Date__c = startDate.addDays(-1);
                        allCMsToUpdate.put(cmOther.Id, cmOther);
                    }

                    // Query and add overlapping historical CMs not already captured
                    List<Client_Member__c> overlappingHistory = [
                        SELECT Id, Start_Date__c, End_Date__c
                        FROM Client_Member__c
                        WHERE Member__c IN :movedMemberIds
                          AND Id NOT IN :allCMsToUpdate.keySet()
                          AND Start_Date__c <= :defaultEndDate
                          AND End_Date__c >= :startDate
                    ];
                    for (Client_Member__c hist : overlappingHistory) {
                        hist.End_Date__c = startDate.addDays(-1);
                        allCMsToUpdate.put(hist.Id, hist);
                    }

                    // Single DML update — fires trigger once instead of up to three times
                    if (!allCMsToUpdate.isEmpty()) {
                        update allCMsToUpdate.values();
                    }

                    // 2) Update Contacts
                    if (!updateContactsList.isEmpty()) {
                        update updateContactsList;
                    }

                    // 3) Insert new Client Members — active flag already set correctly above;
                    //    all overlaps already resolved for same-day moves.
                    if (!activeClientMembersList.isEmpty()) {
                        Database.SaveResult[] results = Database.insert(activeClientMembersList, false);

                        List<String> failMsgs = new List<String>();
                        for (Database.SaveResult r : results) {
                            if (!r.isSuccess()) {
                                for (Database.Error err : r.getErrors()) {
                                    failMsgs.add(err.getMessage());
                                }
                            }
                        }
                        if (!failMsgs.isEmpty()) {
                            throw new AuraHandledException(String.join(failMsgs, ' | '));
                        }
                    }

                } finally {
                    // Always clear bypass flag regardless of success or failure
                    ClientMemberTriggerHandler.bypassTrigger = false;
                }
            }

        } catch (AuraHandledException e) {
            throw e;
        } catch (Exception e) {
            throw new AuraHandledException(e.getMessage());
        }
    }

    @AuraEnabled
    public static List<Benefit__c> getBenefit(String clientId){
        try {
            return [
                SELECT Name
                FROM Benefit__c
                WHERE Client_Account__c = :clientId
                ORDER BY Name
            ];
        } catch (Exception e) {
            throw new AuraHandledException(e.getMessage());
        }
    }
}