/* *******************************************************
*   Name:           TestDataFactory
*   Created Date:   12/31/2020
*   Created By:     SPC
**********************************************************
*   Purpose: This class will be used to standardize creation of test for unit tests.  This way any required fields, etc, can be
*   maintained in a central location as opposed to individually within each unit test.
**********************************************************
*   Revision    Date        Author      Description
*   1.0         12/31/2020  SPC - PS    Created
******************************************************** */
public with sharing class TestDataFactory {
    
    /**************************************************
    *   This method will stage minimum data needed for testing (clients, members, drugs, formularies)
    **************************************************/
    public static void stageMinimumData() {
        List<Drug__c> testDrugs = TestDataFactory.stageDrugs(3);
        insert testDrugs;

        Formulary__c testFormulary = TestDataFactory.stageFormulary('Test Formulary');
        insert testFormulary;

        List<Formulary_Drug__c> testFormularyDrugs = TestDataFactory.stageFormularyDrugs(testFormulary.Id, testDrugs);
        insert testFormularyDrugs;

        List<Account> clients = TestDataFactory.stageClientAccounts(1, testFormulary.Id);
        insert clients;

        List<User> testUser = TestDataFactory.stageCommunityUsers(1);

        List<Client_Member__c> clientMembers = TestDataFactory.stageClientMembers(clients[0].Id, new List<String>{testUser[0].ContactId});
        insert clientMembers;
    }

    /**************************************************
    *   This method will stage Client Accounts based on the number requested.
    **************************************************/
    public static List<Account> stageClientAccounts(Integer numOfAccts, String formularyId) {
        String recordTypeId = Schema.SObjectType.Account.getRecordTypeInfosByDeveloperName().get('Client_Account').getRecordTypeId();

        List<Account> acctsToStage = new List<Account>();
        for(Integer i = 0; i<numOfAccts; i++) {
            Account a = new Account();

            a.Name = 'Test Client Account' + i;
            a.BillingStreet = i + '234 Main St';
            a.BillingCity = 'Detroit';
            a.BillingState = 'MI';
            a.BillingPostalCode = '48226';
            a.BillingCountry = 'United States';
            a.Client_Formulary__c = formularyId;
            a.Client_Status__c = 'Active';
            a.Type = 'Client';
            a.Business_Type__c = 'Labor';
            a.Carrier__c = '1234-0923';
            a.BAA_Complete__c = 'Yes';
            /* a.Letter_1_Letters_Approved__c = 'Yes'; */
            a.type_of_agreement__c = 'Test'; /* label is PHI Form Complete */
            a.Type_of_Agreement1__c = 'Direct Contract';
            a.Contract_Complete__c = 'Yes';
            a.Prospect_Groups__c = 'This is a test.';
            a.Exception_Pharmacy__c = 'Yes-Client Specific';
            a.RecordTypeId = recordTypeId;

            acctsToStage.add(a);
        }

        return acctsToStage;
    }

    /**************************************************
    *   This method will stage Client Drug Lists based on the number requested.
    **************************************************/
    public static List<Client_Drug_List__c> stageClientDrugLists(Integer numOfClientDrugLists, String clientAcctId, String formularyId, Date startDate, Date endDate) {
        List<Client_Drug_List__c> clientDrugListsToStage = new List<Client_Drug_List__c>();

        for(Integer i = 0; i < numOfClientDrugLists; i++) {
            Client_Drug_List__c cdl = new Client_Drug_List__c(
                    Client_Account__c = clientAcctId,
                    Formulary__c = formularyId,
                    Start_Date__c = startDate,
                    End_Date__c = endDate
            );

            clientDrugListsToStage.add(cdl);
        }

        return clientDrugListsToStage;
    }

    /**************************************************
    *   This method will stage Benefits based on the number requested.
    **************************************************/
    public static List<Benefit__c> stageBenefits(Integer numOfBenefits, String acctId, String serviceOffering) {
        List<Benefit__c> benefitsToStage = new List<Benefit__c>();

        for(Integer i = 0; i < numOfBenefits; i++) {
            Benefit__c ben = new Benefit__c(
                    Name = 'Test Benefit' + i,
                    Client_Account__c = acctId,
                    Benefit_Status__c = 'Active',
                    Service_Offering__c = serviceOffering,
                    Service_Offering_Start_Date__c = System.today(),
                    Service_Offering_End_Date__c = System.today().addYears(1)
            );

            benefitsToStage.add(ben);
        }

        return benefitsToStage;
    }
    
    /**************************************************
    *   This method will stage and CREATE Community Users based on the number requested (includes creation of necessary Account/Contact records as well).
    **************************************************/
    public static List<User> stageCommunityUsers(Integer numOfUsers) {
        String recordTypeId = Schema.SObjectType.Account.getRecordTypeInfosByDeveloperName().get('Member_Account').getRecordTypeId();

        List<Account> memberAccounts = new List<Account>();
        for(Integer i = 0; i < numOfUsers; i++) {
            Account a = new Account();

            a.Name = 'Test MemberContactUpdated' + i;
            a.BillingStreet = i + '123 Cherry Lane';
            a.BillingCity = 'Detroit';
            a.BillingState = 'MI';
            a.BillingPostalCode = '48226';
            a.BillingCountry = 'United States';
            a.Client_Status__c = 'Active';
            a.Type = 'Customer';
            a.Business_Type__c = 'Labor';
            a.Carrier__c = '1234-0923';
            a.Client_Short_Name__c = 'pa' + i;
            a.Prospect_Groups__c = 'This is a test.';
            a.Exception_Pharmacy__c = 'No';
            a.RecordTypeId = recordTypeId;
            
            memberAccounts.add(a);
        }

        insert memberAccounts;

        List<Contact> memberContacts = new List<Contact>();

        for(Integer i = 0; i < numOfUsers; i++) {
            Contact c = new Contact();
            c.FirstName = 'Test';
            c.LastName = 'MemberContactUpdated' + i;
            c.MailingStreet = i + '123 Cherry Lane';
            c.MailingCity = 'Detroit';
            c.MailingState = 'MI';
            c.MailingPostalCode = '48226';
            c.MailingCountry = 'United States';
            c.Phone = String.valueOf('248' + i + '231234').left(10);
            c.Email = 'testMemberContact' + i + '@mailinator.com';
            c.Registration_Completed_Date__c = System.today();
            c.Create_Community_User__c = true;
            c.AccountId = memberAccounts[i].Id;
            c.Birthdate = Date.newInstance(2000, 01, 01);
            c.cardholder_id__c = '11111-1111';
            c.Gender__c = 'Male';

            memberContacts.add(c);
        }

        // * FLOW invoked on Contact creation based on create community user and registration date attributes.  If the flow changes this may need to change *        
        insert memberContacts;

        List<User> users = [SELECT Id, FirstName, LastName, ContactId, Contact.AccountId, Username, ProfileId, UserRoleId, Profile.Name, UserRole.Name
                            FROM User WHERE ContactId in: memberContacts];
        System.assertEquals(users.size(), numOfUsers);

        return users;
    }

    /**************************************************
    *   This method will stage Client Members based on the number requested.
    **************************************************/
    public static List<Client_Member__c> stageclientMembers(String clientAcctId, List<String> memberContactIds) {
        List<Client_Member__c> clientMembers = new List<Client_Member__c>();

        List<Benefit__c> benefitsList = stageBenefits(1, clientAcctId, 'Standard SaveOnSP');

        insert benefitsList;

        for(String contactId : memberContactIds) {
            Client_Member__c clientMember = new Client_Member__c(Client__c=clientAcctId, Member__c=contactId, Benefit__c=benefitsList[0].Id, Contact_Source__c='New');
            clientMembers.add(clientMember);
        }

        return clientMembers;
    }

    /**************************************************
    *   This method will stage Drugs based on the number requested.
    **************************************************/
    public static List<Drug__c> stageDrugs(Integer numOfDrugs) {
        List<Drug__c> drugs = new List<Drug__c>();

        for(Integer i = 0; i < numOfDrugs; i++) {
            Drug__c d = new Drug__c();
            d.Name = 'Drug ' + i;
            drugs.add(d);
        }

        return drugs;
    }

    /**************************************************
    *   This method will stage Drug Annual Max Adjustments based on the number requested.
    **************************************************/
    public static List<Drug_Annual_Max_Adjustment__c> stageDrugAnnualMaxAdjustments(Integer numOfDrugAnnualMaxAdjustments, String drugId, Decimal currentAnnualMax, Date effectiveDate) {
        List<Drug_Annual_Max_Adjustment__c> damaList = new List<Drug_Annual_Max_Adjustment__c>();

        for(Integer i = 0; i < numOfDrugAnnualMaxAdjustments; i++) {
            Drug_Annual_Max_Adjustment__c dama = new Drug_Annual_Max_Adjustment__c(
                    Drug__c = drugId,
                    Category__c = 'Annual Limit, January 1st Reset',
                    Comments__c = 'Test comments.',
                    Current_Annual_Max__c = currentAnnualMax,
                    Effective_Date__c = effectiveDate
            );

            damaList.add(dama);
        }

        return damaList;
    }

    /**************************************************
    *   This method will stage Formularies based on the number requested.
    **************************************************/
    public static Formulary__c stageFormulary(String formularyName) {
        Formulary__c f = new Formulary__c(Name=formularyName);

        return f;
    }

    /**************************************************
    *   This method will stage Formulary Drugs based on the provided Formulary Id and list of Drugs.
    **************************************************/
    public static List<Formulary_Drug__c> stageFormularyDrugs(String formularyId, List<Drug__c> drugs) {
        List<Formulary_Drug__c> formularyDrugs = new List<Formulary_Drug__c>();

        for(Drug__c d : drugs) {
            Formulary_Drug__c fd = new Formulary_Drug__c(Drug__c=d.Id, Formulary__c=formularyId, 
                                    Effective_Start_Date__c=System.Today().addDays(-365), Effective_End_Date__c=System.today().addDays(365));
            formularyDrugs.add(fd);
        }

        return formularyDrugs;
    }

    /**************************************************
    *   This method will stage Prescribed Drugs based on the provided Contact Id and list of Drugs.
    **************************************************/
    public static List<Prescribed_Drug__c> stagePrescribedDrugs(String contactId, List<Drug__c> drugs, Boolean isEnrolled) {
        List<Prescribed_Drug__c> prescribedDrugs = new List<Prescribed_Drug__c>();

        for(Drug__c d : drugs) {
            Prescribed_Drug__c pd = new Prescribed_Drug__c(Drug__c=d.Id, Contact__c=contactId);

            if(isEnrolled == true) {
                pd.Copay_Enrollment_Date__c = System.Today();
                pd.Status__c = 'Active';
                pd.Enrollment_Status__c = 'Enrolled';
            } else {
                pd.Enrollment_Status__c = 'Pending Enrollment';
            }

            prescribedDrugs.add(pd);
        }

        return prescribedDrugs;
    }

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