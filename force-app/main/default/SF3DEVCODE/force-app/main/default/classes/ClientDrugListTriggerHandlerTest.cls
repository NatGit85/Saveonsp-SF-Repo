/*
Name: ClientDrugListTriggerHandlerTest

Purpose: A test class that provides code coverage for the ClientDrugListTriggerHandler, ClientDrugListBatch and ClientDrugListBatchSchedulable classes.

Introduced: May release 2025
*/

@IsTest
private class ClientDrugListTriggerHandlerTest {
    @IsTest
    static void testBehavior() {
        List<Drug__c> testDrugsUpdate = TestDataFactory.stageDrugs(3);

        insert testDrugsUpdate;

        Formulary__c testFormulary = TestDataFactory.stageFormulary('Test Formulary');

        insert testFormulary;

        List<Formulary_Drug__c> testFormularyDrugs = TestDataFactory.stageFormularyDrugs(testFormulary.Id, testDrugsUpdate);

        insert testFormularyDrugs;

        List<Account> clients = TestDataFactory.stageClientAccounts(1, testFormulary.Id);

        clients[0].Client_Formulary__c = null;

        insert clients;

        List<Client_Drug_List__c> clientDrugLists = TestDataFactory.stageClientDrugLists(2, clients[0].Id, testFormulary.Id, System.today(), System.today().addYears(1));

        insert clientDrugLists;

        Client_Drug_List__c updateClientDrugList = clientDrugLists[0];

        updateClientDrugList.Start_Date__c = System.today().addMonths(1);

        Test.startTest();

        Database.SaveResult sr = Database.update(updateClientDrugList, false);

        ClientDrugListBatchSchedulable sh1 = new ClientDrugListBatchSchedulable();

        String sch = '0 0 2 * * ?';

        system.schedule('Test ClientDrugListBatch', sch, sh1);

        Test.stopTest();

        // A duplicate was created, so we expect the update to fail.
        System.assert(sr.isSuccess() == false);
        System.assert(sr.getErrors().size() == 1);
    }
}