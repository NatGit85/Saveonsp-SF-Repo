@IsTest
private with sharing class MoveClientMemberControllerTest {
    @IsTest
    static void testBehavior() {
        List<Benefit__c> benefitsList = new List<Benefit__c>();
        List<Drug__c> testDrugsUpdate = TestDataFactory.stageDrugs(3);
        List<Account> accountsList = new List<Account>();

        insert testDrugsUpdate;

        Formulary__c testFormulary = TestDataFactory.stageFormulary('Test Formulary');

        insert testFormulary;

        List<Formulary_Drug__c> testFormularyDrugs = TestDataFactory.stageFormularyDrugs(testFormulary.Id, testDrugsUpdate);

        insert testFormularyDrugs;

        List<Account> clients = TestDataFactory.stageClientAccounts(2, testFormulary.Id);

        insert clients;

        Account clientAcct = clients[0];

        clientAcct.Client_Termination_Date__c = System.today();

        update clientAcct;

        Id memberAcctRecordTypeId = Schema.SObjectType.Account.getRecordTypeInfosByName().get('Member Account').getRecordTypeId();

        Account memberAcct = new Account(
                Name = 'Test Member Account',
                Business_Type__c = 'Labor',
                Carrier__c = '1234-0923',
                Client_Short_Name__c = 'pqb',
                Prospect_Groups__c = 'This is a test.',
                Exception_Pharmacy__c = 'No',
                RecordTypeId = memberAcctRecordTypeId,
                Type = 'Client'
        );

        accountsList.add(memberAcct);

        insert accountsList;

        Contact cont = new Contact(
                FirstName = 'Test',
                LastName = ' MemberAccount',
                MailingStreet = '234 Main St',
                MailingCity = 'Detroit',
                MailingState = 'MI',
                MailingPostalCode = '48226',
                MailingCountry = 'United States',
                Phone = String.valueOf('2482312345').left(10),
                Email = 'test.member@example.com',
                Registration_Completed_Date__c = System.today(),
                Create_Community_User__c = true,
                Patient_Status__c = 'Eligible',
                AccountId = memberAcct.Id,
                Client__c = clientAcct.Id,
                Cardholder_ID__c = 'ABC-123',
                Gender__c = 'Male',
                Birthdate = Date.newInstance(2000, 01, 01)
        );

        insert cont;

        Benefit__c benefit1 = new Benefit__c(
                Name = 'Test Client Account',
                Client_Account__c = clientAcct.Id,
                Benefit_Status__c = 'Active',
                Service_Offering__c = 'Standard SaveOnSP',
                Service_Offering_Start_Date__c = System.today(),
                Service_Offering_End_Date__c = System.today().addYears(1)
        );

        benefitsList.add(benefit1);

        Benefit__c benefit2 = new Benefit__c(
                Name = 'Test Client Account',
                Client_Account__c = clientAcct.Id,
                Benefit_Status__c = 'Active',
                Service_Offering__c = 'Standard SaveOnSP',
                Service_Offering_Start_Date__c = System.today(),
                Service_Offering_End_Date__c = System.today().addYears(1)
        );

        benefitsList.add(benefit2);

        insert benefitsList;

        Client_Member__c cm = new Client_Member__c(
                Client__c = clientAcct.Id,
                Member__c = cont.Id,
                Benefit__c = benefit1.Id,
                Start_Date__c = System.today().addMonths(-12),
                End_Date__c = System.today().addMonths(12),
                Active__c = true,
                Tertiary_ID__c = '0123456789',
                Cardholder_ID__c = '1098D76-001',
                Contact_Source__c = 'New'
        );

        insert cm;

        Test.startTest();

        List<Client_Member__c> searchedList = MoveClientMemberController.getAllMembers(clientAcct.Id, null, 0, null);

        System.assertEquals(searchedList.size(), 1);

        MoveClientMemberController.moveMembersToNewClient(clientAcct.Id, benefit2.Id, 'New', Date.today().addMonths(1), searchedList);

        List<Client_Member__c> movedCMList = [SELECT Id FROM Client_Member__c WHERE Active__c = true AND Client__c =: clientAcct.Id];

        System.assertEquals(movedCMList.size(), 1);

        List<Client_Member__c> oldCMList = [SELECT Id FROM Client_Member__c WHERE Active__c = true AND Client__c =: clientAcct.Id];

        System.assertEquals(oldCMList.size(), 1);

        MoveClientMemberController.getBenefit(clientAcct.Id);

        Test.stopTest();
    }
}