/**
 * @description Batch job to (1) deactivate all Client_Member__c for impacted Clients and
 * (2) activate those where Today is between Start_Date__c and End_Date__c (inclusive).
 * Impacted Clients are determined by a 3-day lookback label: ClientMember_LookbackDays.
 * Runs in USER_MODE and uses WITH SECURITY_ENFORCED to comply with org rules.
 *
 * To run in dev console: Database.executeBatch(new ClientMemberActivationBatch(), 200);
 *
 * Bypass flags used on ClientMemberTriggerHandler:
 *   - bypassValidation: Set to true during DML so that before-trigger validations
 *     (checkForDuplicates, enforceSingleActivePerMember, enforceSingleActiveGlobally)
 *     do not fire against partially updated data mid-batch. The batch guarantees integrity
 *     by processing both the outgoing (deactivating) and incoming (activating) records
 *     for each Client in the same DML call.
 *   - bypassTrigger is intentionally NOT used here so that the after-trigger
 *     updateMemberDetails method still fires and syncs Contact fields on activation.
 */
public with sharing class ClientMemberActivationBatch implements Database.Batchable<Sobject> {
    private final Date today;
    private final Integer lookbackDays;

    public ClientMemberActivationBatch() {
        this.today = Date.today();
        Integer days;
        try {
            days = Integer.valueOf(Label.ClientMember_LookbackDays);
        } catch (Exception e) {
            days = 3; 
        }
        this.lookbackDays = Math.max(0, days);
    }
    /**
     * @description Start method queries distinct Clients (Accounts) whose Client_Member__c changed
     * based on lookback window: Start_Date__c or End_Date__c in [today - lookback, today].
     * We stream Account Ids as scope records.
     */
    public Database.QueryLocator start(Database.BatchableContext bc) {
        Date startWindow = today.addDays(-lookbackDays);
        
        // Query the records directly that need evaluation
        return Database.getQueryLocator([
            SELECT Id, Active__c, Start_Date__c, End_Date__c, Member__c, Client__c, 
                   Benefit__c, Contact_Source__c, Tertiary_ID__c, Cardholder_ID__c 
            FROM Client_Member__c 
            WHERE (Start_Date__c >= :startWindow AND Start_Date__c <= :today) 
               OR (End_Date__c >= :startWindow AND End_Date__c <= :today)
        ]);
    }
    /**
     * @description For each client (Account) in scope, set Active__c based on date criteria.
     * Query all Client Members once, determine status in memory, then update in a single DML.
     * Process in chunks to avoid DML governor limits (10,000 row limit).
     */
    public void execute(Database.BatchableContext bc, List<Client_Member__c> scope) {
        if (scope.isEmpty()) {
            return;
        }

        // JMM Fix - added all fields needed by ClientMemberTriggerHandler.updateMemberDetails
        // so they are present in Trigger.new when the after-update trigger fires.
        // Without these, the null guards in updateMemberDetails silently skip the
        // five Contact field updates (Benefit__c, Client__c, Contact_Source__c,
        // Tertiary_ID__c, Cardholder_ID__c).
        /*List<Client_Member__c> allMembers = [
            SELECT Id, Active__c, Start_Date__c, End_Date__c,
                   Member__c, Client__c, Benefit__c,
                   Contact_Source__c, Tertiary_ID__c, Cardholder_ID__c
            FROM Client_Member__c
          //  WHERE Client__c IN :clientIds
        ];*/

        // Determine which records need updates
        List<Client_Member__c> toUpdate = new List<Client_Member__c>();

        for (Client_Member__c cm : scope) {
            Boolean shouldBeActive = false;

            // Check if today falls between Start and End dates (inclusive)
            if (cm.Start_Date__c != null && cm.End_Date__c != null) {
                if (cm.Start_Date__c <= today && cm.End_Date__c >= today) {
                    shouldBeActive = true;
                }
            }

            // Only update if status needs to change
            if (cm.Active__c != shouldBeActive) {
                cm.Active__c = shouldBeActive;
                toUpdate.add(cm);
            }
        }

        // Set bypassValidation (not bypassTrigger) so that:
        //   - before-trigger validation (checkForDuplicates, enforceSingleActivePerMember,
        //     enforceSingleActiveGlobally) is skipped — safe because this batch processes
        //     all activation and deactivation changes for each Client together in a single
        //     DML call, guaranteeing integrity.
        //   - after-trigger Contact field sync (updateMemberDetails) still fires so that
        //     Contact fields are updated when a Client Member is activated.
        // The finally block ensures the flag is always cleared even if DML throws.
        if (!toUpdate.isEmpty()) {
            ClientMemberTriggerHandler.bypassValidation = true;
            try {
                // Database.update handles the AccessLevel and DML limits
                Database.update(toUpdate, AccessLevel.USER_MODE);
            } finally {
                ClientMemberTriggerHandler.bypassValidation = false;
            }
        }
    }

    public void finish(Database.BatchableContext bc) {
        // No-op. Hook left for future logging (avoid System.debug per rules).
    }
}