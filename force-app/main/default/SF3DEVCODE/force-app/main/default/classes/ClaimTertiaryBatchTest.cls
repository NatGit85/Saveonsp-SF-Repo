@IsTest
public with sharing class ClaimTertiaryBatchTest {
    @IsTest
    static void testBehavior() {
        List<Drug__c> testDrugsUpdate = TestDataFactory.stageDrugs(3);

        insert testDrugsUpdate;

        Formulary__c testFormulary = TestDataFactory.stageFormulary('Test Formulary');

        insert testFormulary;

        List<Formulary_Drug__c> testFormularyDrugs = TestDataFactory.stageFormularyDrugs(testFormulary.Id, testDrugsUpdate);

        insert testFormularyDrugs;

        List<Account> clients = TestDataFactory.stageClientAccounts(1, testFormulary.Id);

        insert clients;

        Id acctRecordTypeId = Schema.SObjectType.Account.getRecordTypeInfosByName().get('Member Account').getRecordTypeId();
        Id contRecordTypeId = Schema.SObjectType.Contact.getRecordTypeInfosByName().get('Member').getRecordTypeId();

        Account member = new Account();

        member.Name = 'Test MemberAccount';
        member.Business_Type__c = 'Labor';
        member.Carrier__c = '1234-0923';
        member.Client_Short_Name__c = 'pqb';
        member.Prospect_Groups__c = 'This is a test.';
        member.Exception_Pharmacy__c = 'No';
        member.RecordTypeId = acctRecordTypeId;

        insert member;

        Contact con1 = new Contact(
                FirstName = 'Test',
                LastName = 'MemberAccount',
                MailingStreet = '234 Main St',
                MailingCity = 'Detroit',
                MailingState = 'MI',
                MailingPostalCode = '48226',
                MailingCountry = 'United States',
                Phone = String.valueOf('2482312345').left(10),
                Email = 'testMemberContact@mailinator.com',
                Registration_Completed_Date__c = System.today(),
                Create_Community_User__c = true,
                AccountId = member.Id,
                Cardholder_ID__c = 'ABC-123',
                Birthdate = Date.newInstance(2000, 01, 01),
                Tertiary_ID__c = '23423423',
                Gender__c = 'Male',
                RecordTypeId = contRecordTypeId
        );

        insert con1;

        Contact con = [SELECT Tertiary_ID__c FROM Contact WHERE Id= :con1.Id];

        List<Drug__c> testDrugs = TestDataFactory.stageDrugs(1);

        insert testDrugs;

        List<Prescribed_Drug__c> preDrugList;
        
        Account acct = new Account();

        acct.Name = 'Test MemberAccount2';
        acct.Business_Type__c = 'Labor';
        acct.Carrier__c = '1234-0924';
        acct.Client_Short_Name__c = 'aoq';
        acct.Prospect_Groups__c = 'This is a test.';
        acct.Exception_Pharmacy__c = 'No';
        acct.RecordTypeId = acctRecordTypeId;

        insert acct;

        Contact c = new Contact(
                FirstName = 'Test',
                LastName = 'MemberAccount2',
                MailingStreet = '123 Cherry Lane',
                MailingCity = 'Novi',
                MailingState = 'MI',
                MailingPostalCode = '48375',
                MailingCountry = 'United States',
                Phone = String.valueOf('2482312345').left(10),
                Email = 'testMemberContact@mailinator.com',
                Registration_Completed_Date__c = System.today(),
                Create_Community_User__c = true,
                AccountId = acct.Id,
                Cardholder_ID__c = 'ABC-124',
                Birthdate = Date.newInstance(1983, 01, 01),
                Gender__C = 'Male',
                RecordTypeId = contRecordTypeId
        );

        insert c;

        Id pharmacyRecordType = UtilityClass.getRecordTypeInfo('Account', null, 'Pharmacy').getRecordTypeId();

        Account pharmAccounts = new Account(Name='Test Pharm 1', RecordTypeId = pharmacyRecordType);

        insert pharmAccounts;

        preDrugList = TestDataFactory.stagePrescribedDrugs(c.Id, testDrugs, true);

        preDrugList[0].Selected_Pharmacy__c = pharmAccounts.Id;

        insert preDrugList;

        String tertiaryRecordTypeId = Schema.SObjectType.Claim__c.getRecordTypeInfosByDeveloperName().get('Tertiary').getRecordTypeId();

        Claim__c clm = new Claim__c(
                Prescribed_Drug__c = preDrugList[0].Id,
                RecordTypeId = tertiaryRecordTypeId,
                Adjudicated_Amount__c = 100,
                Date_of_Service__c = Date.today().addDays(5),
                Patient__c = con.Id,
                Drug__c = testDrugs[0].Id
        );

        insert clm;

        Case cs = new Case(
                Drug__c = testDrugs[0].Id,
                Status = 'Approved Payment Pending',
                ContactId = con.Id,
                Approved_Amount__c = 100,
                Date_of_Service__c = Date.today().addDays(5),
                Tertiary_ID__c = '23423423');

        insert cs;

        cs.Status = 'Approved Payment Pending';

        update cs;

        Case updatedCase = [SELECT Status FROM Case WHERE Id = :cs.Id];

        System.assertEquals(updatedCase.Status, 'Approved Payment Pending');

        Test.startTest();

        ClaimTertiaryBatchSchedulable sh1 = new ClaimTertiaryBatchSchedulable();

        String sch = '0 0 2 * * ?';

        system.schedule('Test Case Check', sch, sh1);

        Test.stopTest();
        
        Case checkCase = [SELECT Status FROM Case LIMIT 1];
    }
}