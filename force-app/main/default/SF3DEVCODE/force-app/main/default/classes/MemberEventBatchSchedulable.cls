global class MemberEventBatchSchedulable implements schedulable{
    global void execute(Schedulablecontext sc) {
        // Get the Member Event Batch Size.
        Integer batchSize = Integer.valueOf(Label.Member_Event_Batch_Size);

        MemberEventBatch meBatch = new MemberEventBatch();

        Database.executeBatch(meBatch, batchSize);
    }
}