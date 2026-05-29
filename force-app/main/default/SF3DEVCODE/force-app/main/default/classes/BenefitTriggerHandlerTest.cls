@IsTest
private class BenefitTriggerHandlerTest {
    @IsTest
    static void testBehavior() {
        List<Drug__c> testDrugsUpdate = TestDataFactory.stageDrugs(3);

        insert testDrugsUpdate;

        Formulary__c testFormulary = TestDataFactory.stageFormulary('Test Formulary');

        insert testFormulary;

        List<Formulary_Drug__c> testFormularyDrugs = TestDataFactory.stageFormularyDrugs(testFormulary.Id, testDrugsUpdate);

        insert testFormularyDrugs;

        List<Account> clients = TestDataFactory.stageClientAccounts(2, testFormulary.Id);

        insert clients;

        Account clientAcct = clients[0];

        List<Benefit__c> benefits = TestDataFactory.stageBenefits(1, clientAcct.Id, 'Standard SaveOnSP');

        insert benefits;

        Benefit__c testBenefit = new Benefit__c(
                Name = 'Test Benefit',
                Client_Account__c = clientAcct.Id,
                Benefit_Status__c = 'Active',
                Service_Offering__c = 'Standard SaveOnSP',
                Service_Offering_Start_Date__c = System.today().addYears(1).addDays(1),
                Service_Offering_End_Date__c = System.today().addYears(2)
        );

        insert testBenefit;

        update testBenefit;

        List<Benefit__c> checkBenefits = [SELECT Id FROM Benefit__c];

        System.assertEquals(checkBenefits.size(), 2);
    }
}