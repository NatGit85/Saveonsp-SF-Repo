global class PrescribedDrugBatchSchedulable implements schedulable{
    global void execute(Schedulablecontext sc) {
        PrescribedDrugBatch pdBatch = new PrescribedDrugBatch();

        Database.executeBatch(pdBatch, 200);
    }
}