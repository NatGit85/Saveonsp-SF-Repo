@isTest
public class TestDataFactoryCampaignMembers {

    public class TestDataWrapper {
        public Account clientAccount;
        public Account memberAccount;
        public Benefit__c benefit;
        public Contact contact;
        public Contact contact2;
        public Campaign campaign;
    }

    public static TestDataWrapper createTestData() {
        TestDataWrapper wrapper = new TestDataWrapper();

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
        insert memberAcct;
        wrapper.memberAccount = memberAcct;

        Account clientAcct = new Account(
            Name = 'Test Client Account',
            Type = 'Client',
            RecordTypeId = clientAcctRecordTypeId,
            Client_Status__c = 'Active',
            Business_Type__c = 'Labor',
            Carrier__c = '123321'
        );
        insert clientAcct;
        wrapper.clientAccount = clientAcct;

        Benefit__c benefit1 = new Benefit__c(
            Name = 'Test Client Account-Standard SaveOnSP',
            Client_Account__c = clientAcct.Id,
            Benefit_Status__c = 'Active',
            Service_Offering__c = 'Standard SaveOnSP',
            Service_Offering_Start_Date__c = System.today(),
            Service_Offering_End_Date__c = System.today().addYears(1)
        );
        insert benefit1;
        wrapper.benefit = benefit1;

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
            Phone = '2482312345',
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
        wrapper.contact = cont;

        Contact cont2 = new Contact(
            FirstName = 'Test1',
            LastName = 'MemberAccount1',
            AccountId = memberAcct.Id,
            Client__c = clientAcct.Id,
            Benefit__c = benefit1.Id,
            MailingStreet = '234 Main St',
            MailingCity = 'Detroit',
            MailingState = 'MI',
            MailingPostalCode = '48226',
            MailingCountry = 'United States',
            Phone = '2482312347',
            Email = 'testMemberContact1@mailinator.com',
            Registration_Completed_Date__c = System.today(),
            Create_Community_User__c = true,
            Cardholder_ID__c = 'ABC-124',
            Birthdate = Date.newInstance(2000, 01, 01),
            Tertiary_ID__c = '0123456780',
            Gender__c = 'Male',
            RecordTypeId = contRecordTypeId
        );
        insert cont2;
        wrapper.contact2 = cont2;

        Campaign campaign = new Campaign(
            Client_Account__c = clientAcct.Id,
            Name = 'Test Campaign',
            Benefit__c = benefit1.Id,
            Status = 'Active',
            Type = 'New Live',
            Effective_Date__c = Date.newInstance(2025, 3, 20), // Adding a specific date
            Sub_Type__c = 'Go Live'
        );
        insert campaign;
        wrapper.campaign = campaign;

        CampaignMember campaignMember = new CampaignMember(
            CampaignId = campaign.Id,
            ContactId = cont.Id
        );
        insert campaignMember;

        return wrapper;
    }
}