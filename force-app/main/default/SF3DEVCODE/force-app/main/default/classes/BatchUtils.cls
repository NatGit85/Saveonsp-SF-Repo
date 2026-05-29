/***********************************************************

Author:  Jim McGrath (Truenorth Technologies)
Date:    Feb 17,2026
Version: 1.0
Description:  This class is used to determine if a batch job with the classname given is already running.  It 
              was developed to prevent multiple instances of StagingBatch from running concurrently.
              
              Use it in your scheduling class like this:
              
              public class YourScheduledClass implements Schedulable {
                  public void execute(SchedulableContext sc) {
                  if (!BatchUtils.isBatchRunning('YourBatchClassName')) {
                  Database.executeBatch(new YourBatchClass(), 200);
                  }
                 }
               }
               
**************************************************************/

public class BatchUtils {

    public static Boolean isBatchRunning(String className) {
        List<AsyncApexJob> jobs = [
            SELECT Id, Status, JobType
            FROM AsyncApexJob
            WHERE ApexClass.Name = :className
            AND JobType = 'BatchApex'
            AND Status IN ('Processing', 'Preparing', 'Queued')
            LIMIT 1
        ];
        return !jobs.isEmpty();
    }
}