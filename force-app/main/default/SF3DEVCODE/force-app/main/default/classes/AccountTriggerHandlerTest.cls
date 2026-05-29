@IsTest
private class AccountTriggerHandlerTest {
    @IsTest
    static void testBehavior() {
        List<Drug__c> testDrugsUpdate = TestDataFactory.stageDrugs(3);

        insert testDrugsUpdate;

        Formulary__c testFormulary = TestDataFactory.stageFormulary('Test Formulary');

        insert testFormulary;

        List<Formulary_Drug__c> testFormularyDrugs = TestDataFactory.stageFormularyDrugs(testFormulary.Id, testDrugsUpdate);

        insert testFormularyDrugs;

        List<Account> clients = TestDataFactory.stageClientAccounts(200, testFormulary.Id);

        insert clients;

        // Generate the Client Short Names.
        update clients;

        List<Account> checkAccounts = [SELECT Id FROM Account WHERE Client_Short_Name_Length__c = 4];

        System.assertEquals(checkAccounts.size(), 200);

        // Check to see if you can delete Accounts.
        delete clients;
    }
}