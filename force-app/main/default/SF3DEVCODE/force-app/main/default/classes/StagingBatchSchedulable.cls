global class StagingBatchSchedulable implements schedulable{
    global void execute(Schedulablecontext sc) {
        StagingBatch stBatch = new StagingBatch();
        if (!BatchUtils.isBatchRunning('StagingBatch')) {
            Database.executeBatch(stBatch,1);
        }            
    }
}