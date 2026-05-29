/*********************************************************************************
* Name: PrescribedDrugController_Test
* Created by Seven Points {Date Created 12/31/2020} 
----------------------------------------------------------------------------------
* Purpose/Methods:/ 
* This is the test class for the controller for the custom lightning component to create new prescribed drug records based on a contact's associated Client account.
----------------------------------------------------------------------------------  
* History:
* VERSION   DEVELOPER NAME          DATE                DETAIL
* 1.0       Seven Points Cons.      12/31/2020          Initial creation
* 1.1       SPC - PS                01/08/2021          Validation rule for going to Enrolled criteria
* 1.2       Truenorth               09/15/2025          Updated the logic to include current and future Client Drug Lists (SFT-3958)
* 1.3       Truenorth               11/05/2025          Updated the logic for how the Prescribed Drug's Client Drug Status and Enrollment Status are calculated in the LWC (SFT-4069)
*********************************************************************************/
@isTest
public with sharing class PrescribedDrugController_Test {
    
    /**************************************************
    *   This method will stage necessary data for the test methods
    **************************************************/
    @IsTest
    static void testBehavior() {
        TestDataFactory.stageMinimumData();

        Id pharmacyRecordType = UtilityClass.getRecordTypeInfo('Account', null, 'Pharmacy').getRecordTypeId();

        List<Account> pharmAccounts = new List<Account>();

        pharmAccounts.add(new Account(Name=Label.AcreedoName, RecordTypeId=pharmacyRecordType));
        pharmAccounts.add(new Account(Name='Test Pharm 1', RecordTypeId=pharmacyRecordType));
        pharmAccounts.add(new Account(Name='Test Pharm 2', RecordTypeId=pharmacyRecordType));

        insert pharmAccounts;

        Account testClient = [SELECT Client_Formulary__c FROM Account WHERE Name LIKE 'Test Client%'];

        List<Client_Pharmacy__c> clientPharms = new List<Client_Pharmacy__c>();
        clientPharms.add(new Client_Pharmacy__c(Client__c=testClient.Id, Pharmacy__c=pharmAccounts[1].Id));
        clientPharms.add(new Client_Pharmacy__c(Client__c=testClient.Id, Pharmacy__c=pharmAccounts[2].Id));

        insert clientPharms;

        List<Drug__c> testDrugsUpdate = TestDataFactory.stageDrugs(3);

        insert testDrugsUpdate;

        List<Formulary__c> testFormularies = new List<Formulary__c>();

        Formulary__c activeFormulary = TestDataFactory.stageFormulary('Test Formulary Active');

        activeFormulary.Service_Offerings__c = 'Standard SaveOnSP';

        testFormularies.add(activeFormulary);

        Formulary__c futureFormulary = TestDataFactory.stageFormulary('Test Formulary Future');

        futureFormulary.Service_Offerings__c = 'Standard SaveOnSP';

        testFormularies.add(futureFormulary);

        insert testFormularies;

        List<Formulary_Drug__c> testFormularyDrugs = new List<Formulary_Drug__c>();

        List<Formulary_Drug__c> activeFormularyDrugs = TestDataFactory.stageFormularyDrugs(activeFormulary.Id, testDrugsUpdate);

        for(Formulary_Drug__c activeFD: activeFormularyDrugs){
            activeFD.Effective_Start_Date__c = System.today().addYears(-1);
            activeFD.Effective_End_Date__c = System.today();

            testFormularyDrugs.add(activeFD);
        }

        List<Formulary_Drug__c> futureFormularyDrugs = TestDataFactory.stageFormularyDrugs(futureFormulary.Id, testDrugsUpdate);

        for(Formulary_Drug__c futureFD: futureFormularyDrugs){
            futureFD.Effective_Start_Date__c = System.today().addDays(1);
            futureFD.Effective_End_Date__c = System.today().addYears(35);

            testFormularyDrugs.add(futureFD);
        }

        insert testFormularyDrugs;

        List<Account> clients = TestDataFactory.stageClientAccounts(1, activeFormulary.Id);

        clients[0].Name = 'Client Account';
        clients[0].Client_Formulary__c = activeFormulary.Id;

        insert clients;

        Benefit__c benefit = new Benefit__c(
                Name = 'Client Account-Standard SaveOnSP',
                Benefit_Status__c = 'Active',
                Service_Offering__c = 'Standard SaveOnSP',
                Client_Account__c = clients[0].Id,
                Service_Offering_Start_Date__c = Date.today()
        );

        insert benefit;

        Contact testContact = new Contact(
                FirstName = 'Test',
                LastName = 'Contactfdfsdafsdfsdfsdfds',
                MailingStreet = '123 Cherry Lane',
                MailingCity = 'Detroit',
                MailingState = 'MI',
                MailingPostalCode = '48226',
                MailingCountry = 'United States',
                Phone = '7342938475',
                Email = 'test.contact+fdgdfgfdgfdgdfgdf@example.com',
                Registration_Completed_Date__c = System.today(),
                Client__c = clients[0].Id,
                Birthdate = Date.newInstance(1983, 01, 01),
                cardholder_id__c = '11111-4318',
                Gender__c = 'Male',
                Create_Community_User__c = true
        );

        insert testContact;

        Client_Member__c cm = new Client_Member__c(
                Client__c = clients[0].Id,
                Member__c = testContact.Id,
                Benefit__c = benefit.Id,
                Start_Date__c = Date.today(),
                Active__c = true,
                Tertiary_ID__c = '34523464563456',
                Contact_Source__c = 'New'
        );

        insert cm;

        List<Client_Drug_List__c> insertCDLs = new List<Client_Drug_List__c>();

        Client_Drug_List__c activeClientDrugList = new Client_Drug_List__c(
                Client_Account__c = clients[0].Id,
                Formulary__c = activeFormulary.Id,
                Start_Date__c = System.today().addYears(-1),
                End_Date__c = System.today()
        );

        insertCDLs.add(activeClientDrugList);

        Client_Drug_List__c futureClientDrugList = new Client_Drug_List__c(
                Client_Account__c = clients[0].Id,
                Formulary__c = activeFormulary.Id,
                Start_Date__c = System.today().addDays(1),
                End_Date__c = System.today().addYears(35)
        );

        insertCDLs.add(futureClientDrugList);

        insert insertCDLs;

        User testCommunityUser = [SELECT Id FROM User WHERE ContactId != NULL LIMIT 1];

        String drugListJson;

        Test.startTest();

        String testPrescribedDrugId = PrescribedDrugController.insertPrescribedDrug(testDrugsUpdate[0].Id, testContact.Id, testCommunityUser.Id);

        Prescribed_Drug__c updatePrescribedDrug = [SELECT Id FROM Prescribed_Drug__c WHERE Id = :testPrescribedDrugId];

        update updatePrescribedDrug;

        PrescribedDrugController.confirmActiveClient(testContact.Id);
        PrescribedDrugController.loadExistingDrugs(testContact.Id, testCommunityUser.Id, null);
        PrescribedDrugController.loadExistingDrugs(null, testCommunityUser.Id, null);
        PrescribedDrugController.loadExistingDrugs(null, null, testPrescribedDrugId);
        PrescribedDrugController.getDrugChoices(testContact.Id, testCommunityUser.Id);
        PrescribedDrugController.getDrugChoices(null, testCommunityUser.Id);
        PrescribedDrugController.getDrugWrappers(testContact.Id, testCommunityUser.Id);
        PrescribedDrugController.getDrugWrappers(null, testCommunityUser.Id);
        PrescribedDrugController.getFormularyStatus(testDrugsUpdate[0].Id, testContact.Id);
        PrescribedDrugController.updatePrescribedDrugs(drugListJson);

        Test.stopTest();
    }
}