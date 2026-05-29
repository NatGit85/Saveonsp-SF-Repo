/*
Name: ClientDrugListBatchSchedulable

Purpose: Implements the Schedulable interface for a class named ClientDrugListBatch.

Introduced: May release 2025
*/

global class ClientDrugListBatchSchedulable implements schedulable{
    global void execute(Schedulablecontext sc) {
        ClientDrugListBatch cdlBatch = new ClientDrugListBatch();

        Database.executeBatch(cdlBatch, 200);
    }
}