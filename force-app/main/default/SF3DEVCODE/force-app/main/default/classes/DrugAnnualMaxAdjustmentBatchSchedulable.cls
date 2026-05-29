global class DrugAnnualMaxAdjustmentBatchSchedulable implements schedulable{
    global void execute(Schedulablecontext sc) {
        DrugAnnualMaxAdjustmentBatch damaBatch = new DrugAnnualMaxAdjustmentBatch();

        Database.executeBatch(damaBatch, 200);
    }
}