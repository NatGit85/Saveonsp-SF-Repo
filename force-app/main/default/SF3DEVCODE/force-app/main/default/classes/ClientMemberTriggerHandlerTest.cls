@IsTest
private with sharing class ClientMemberTriggerHandlerTest {
    @IsTest
    static void testClientMemberTriggerBehavior() {
        List<Account> accountsList = new List<Account>();
        List<Benefit__c> benefitsList = new List<Benefit__c>();
        List<Client_Member__c> clientMembersList = new List<Client_Member__c>();

        Id acctRecordTypeId = Schema.SObjectType.Account.getRecordTypeInfosByName().get('Member Account').getRecordTypeId();
        Id clientAcctRecordTypeId = Schema.SObjectType.Account.getRecordTypeInfosByName().get('Client Account').getRecordTypeId();
        Id contRecordTypeId = Schema.SObjectType.Contact.getRecordTypeInfosByName().get('Member').getRecordTypeId();

        Account memberAcct = new Account(
                Name = 'Test MemberAccount',
                Business_Type__c = 'Labor',
                Carrier__c = '1234-0923',
                Client_Short_Name__c = 'pqb',
                Prospect_Groups__c = 'This is a test.',
                Exception_Pharmacy__c = 'No',
                RecordTypeId = acctRecordTypeId,
                Type = 'Client'
        );

        accountsList.add(memberAcct);

        Account clientAcct = new Account(
                Name = 'Test Client Account',
                Type = 'Client',
                RecordTypeId = clientAcctRecordTypeId,
                Client_Status__c = 'Active',
                Business_Type__c = 'Labor',
                Carrier__c = '123321'
        );

        accountsList.add(clientAcct);

        insert accountsList;

        Benefit__c benefit1 = new Benefit__c(
                Name = 'Test Client Account 1-Standard SaveOnSP',
                Client_Account__c = clientAcct.Id,
                Benefit_Status__c = 'Active',
                Service_Offering__c = 'Standard SaveOnSP',
                Service_Offering_Start_Date__c = System.today(),
                Service_Offering_End_Date__c = System.today().addYears(1)
        );

        benefitsList.add(benefit1);

        Benefit__c benefit2 = new Benefit__c(
                Name = 'Test MemberAccount',
                Client_Account__c = memberAcct.Id,
                Benefit_Status__c = 'Active',
                Service_Offering__c = 'Standard SaveOnSP',
                Service_Offering_Start_Date__c = System.today(),
                Service_Offering_End_Date__c = System.today().addYears(1)
        );

        benefitsList.add(benefit2);

        insert benefitsList;

        Contact cont = new Contact(
                FirstName = 'Test',
                LastName = 'MemberAccount',
                AccountId = memberAcct.Id,
                Client__c = clientAcct.Id,
                Benefit__c = benefit1.Id,
                MailingStreet = '234 Main St',
                MailingCity = 'Detroit',
                MailingState = 'MI',
                MailingPostalCode = '48226',
                MailingCountry = 'United States',
                Phone = String.valueOf('2482312345').left(10),
                Email = 'testMemberContact@mailinator.com',
                Registration_Completed_Date__c = System.today(),
                Create_Community_User__c = true,
                Cardholder_ID__c = 'ABC-123',
                Birthdate = Date.newInstance(2000, 01, 01),
                Tertiary_ID__c = '0123456789',
                Gender__c = 'Male',
                RecordTypeId = contRecordTypeId
        );

        insert cont;

        Client_Member__c cm = new Client_Member__c(
                Client__c = clientAcct.Id,
                Member__c = cont.Id,
                Start_Date__c = System.today(),
                End_Date__c = System.today().addMonths(1),
                Active__c = true,
                Tertiary_ID__c = '0123456789',
                Cardholder_ID__c = '1098D76-001',
                Benefit__c = benefit1.Id,
                Contact_Source__c = 'New'
        );

        clientMembersList.add(cm);

        Client_Member__c cm2 = new Client_Member__c(
                Client__c = clientAcct.Id,
                Member__c = cont.Id,
                Start_Date__c = System.today().addYears(1),
                Active__c = false,
                Tertiary_ID__c = '0123456789',
                Cardholder_ID__c = '1098D76-001',
                Benefit__c = benefit1.Id,
                Contact_Source__c = 'New'
        );

        clientMembersList.add(cm2);

        insert clientMembersList;

        Test.startTest();

        cm.Tertiary_ID__c ='0123456789';
        cm.Cardholder_ID__c ='1098D76-002';

        update cm;

        Contact checkContact = [SELECT Tertiary_ID__c, Cardholder_ID__c FROM Contact WHERE Id = :cont.Id];

        System.assertEquals(checkContact.Cardholder_ID__c, '1098D76-002');
        System.assertEquals(checkContact.Tertiary_ID__c, '0123456789');

        Test.stopTest();
    }
}