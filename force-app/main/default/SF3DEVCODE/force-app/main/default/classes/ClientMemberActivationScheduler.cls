/**
 * @description Daily scheduler to run ClientMemberActivationBatch at 1:00 AM org time.
 * Respects org rules: with sharing, no debug, minimal logic.
 */
global with sharing class ClientMemberActivationScheduler implements Schedulable {
    /**
     * ApexDocs:
     * Schedules the ClientMemberActivationBatch to evaluate Client_Member__c records daily.
     * - Deactivates all Client Members for affected Clients
     * - Activates those where Today is between Start_Date__c and End_Date__c (inclusive)
     * - Affected Clients are determined by lookback window from Custom Label ClientMember_LookbackDays
     */
    global void execute(SchedulableContext sc) {
        // Instantiate and run the batch with default lookback from label
        ClientMemberActivationBatch batch = new ClientMemberActivationBatch();
        // Use a reasonable batch size; 200 is default and works well with governor limits
        Database.executeBatch(batch, 200);
    }

    /**
     * Utility to create a CRON expression for 10:30 PM daily in org time zone.
     * 0 30 22 * * ?  => At second 0, minute 0, hour 1, every day
     */
    public static String dailyOneAmCron() {
        return '0 30 22 * * ?';
    }
}