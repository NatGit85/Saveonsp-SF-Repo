global class ClaimTertiaryBatchSchedulable implements schedulable{
    global void execute(Schedulablecontext sc) {
        ClaimTertiaryBatch ctBatch = new ClaimTertiaryBatch();

        Database.executeBatch(ctBatch, 1);
    }
}