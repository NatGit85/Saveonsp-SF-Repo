/*********************************************************************************
* Name: CampaignTriggerHandlerTest
* Created by Truenorth
----------------------------------------------------------------------------------
* Purpose/Methods:/
* Test class that tests the CampaignTriggerHandler class
----------------------------------------------------------------------------------
* Unit Test: CampaignTriggerHandlerTest
----------------------------------------------------------------------------------
* History:
* VERSION   DEVELOPER NAME          DATE                DETAIL
* 1.0       Truenorth               08/27/2024          Initial creation
*********************************************************************************/

@IsTest
private class CampaignTriggerHandlerTest {
    @IsTest
    static void testBehavior() {
        List<Drug__c> testDrugsUpdate = TestDataFactory.stageDrugs(3);

        insert testDrugsUpdate;

        Formulary__c testFormulary = TestDataFactory.stageFormulary('Test Formulary');

        insert testFormulary;

        List<Formulary_Drug__c> testFormularyDrugs = TestDataFactory.stageFormularyDrugs(testFormulary.Id, testDrugsUpdate);

        insert testFormularyDrugs;

        List<Account> clients = TestDataFactory.stageClientAccounts(3, testFormulary.Id);

        clients[0].Go_Live_Date__c = Date.today().addYears(-1);

        insert clients;

        List<Benefit__c> testBenefits = new List<Benefit__c>();

        Benefit__c benefit1 = new Benefit__c(
                Name = 'Test Client Account 1-Standard SaveOnSP',
                Client_Account__c = clients[0].Id,
                Benefit_Status__c = 'Active',
                Service_Offering__c = 'Standard SaveOnSP',
                Service_Offering_Start_Date__c = System.today(),
                Service_Offering_End_Date__c = System.today().addYears(1)
        );

        testBenefits.add(benefit1);

        Benefit__c benefit2 = new Benefit__c(
                Name = 'Test Client Account 1-Adapt',
                Client_Account__c = clients[0].Id,
                Benefit_Status__c = 'Active',
                Service_Offering__c = 'Adapt',
                Service_Offering_Start_Date__c = System.today(),
                Service_Offering_End_Date__c = System.today().addYears(1)
        );

        testBenefits.add(benefit2);

        insert testBenefits;

        List<Contact> testContacts = new List<Contact>();

        Contact con1 = new Contact(
                Client__c = clients[0].Id,
                Benefit__c = benefit1.Id,
                Contact_Source__c = 'Lookback - New GL',
                Member_Go_Live_Date__c = Date.today().addMonths(-6),
                MobilePhone = '7341234567',
                FirstName = 'Test',
                LastName = 'Member',
                Email = 'test.member@example.com',
                Birthdate = Date.newInstance(2000, 01, 01),
                Gender__c = 'Male',
                MailingStreet = '123 Cherry Lane',
                MailingCity = 'Detroit',
                MailingState = 'MI',
                MailingPostalCode = '48226',
                MailingCountry = 'United States'
        );

        testContacts.add(con1);

        Contact con2 = new Contact(
                Client__c = clients[0].Id,
                Benefit__c = benefit1.Id,
                Contact_Source__c = 'Lookback - New GL',
                Drug_Add_Date__c = Date.today().addMonths(1),
                FirstName = 'Test',
                LastName = 'Member2',
                Email = 'test.member2@example.com',
                Birthdate = Date.newInstance(1983, 01, 01),
                Gender__c = 'Male',
                MailingStreet = '123 Cherry Lane',
                MailingCity = 'Detroit',
                MailingState = 'MI',
                MailingPostalCode = '48226',
                MailingCountry = 'United States'
        );

        testContacts.add(con2);

        insert testContacts;

        List<Campaign> campaignsList = new List<Campaign>();

        Campaign camp1 = new Campaign(
                Name = 'New Live',
                Client_Account__c = clients[0].Id,
                Benefit__c = benefit1.Id,
                Type = 'New Live',
                Effective_Date__c = Date.today()
        );

        campaignsList.add(camp1);

        Campaign camp2 = new Campaign(
                Name = 'Drug Add',
                Client_Account__c = clients[0].Id,
                Benefit__c = benefit2.Id,
                Type = 'Drug List Change',
                Effective_Date__c = Date.today()
        );

        campaignsList.add(camp2);

        insert campaignsList;

        List<CampaignMember> campaignMembersList = new List<CampaignMember>();

        CampaignMember cm1 = new CampaignMember(
                CampaignId = camp1.Id,
                ContactId = con1.Id,
                Status = 'Sent'
        );

        campaignMembersList.add(cm1);

        CampaignMember cm2 = new CampaignMember(
                CampaignId = camp2.Id,
                ContactId = con2.Id,
                Status = 'Sent'
        );

        campaignMembersList.add(cm2);

        insert campaignMembersList;

        Test.startTest();

        List<Campaign> updateCampaignsList = new List<Campaign>();

        Campaign updateCampaign1 = [SELECT Letter_1_Mailed_Date__c FROM Campaign WHERE Id = :camp1.Id];

        updateCampaign1.Letter_1_Mailed_Date__c = Date.today().addMonths(-3);

        updateCampaignsList.add(updateCampaign1);

        Campaign updateCampaign2 = [SELECT Letter_1_Mailed_Date__c FROM Campaign WHERE Id = :camp2.Id];

        updateCampaign2.Letter_1_Mailed_Date__c = Date.today().addMonths(-2);

        updateCampaignsList.add(updateCampaign2);

        update updateCampaignsList;

        Test.stopTest();

        Contact checkContact1 = [SELECT Latest_New_Live_Letter_Mailed_Date__c FROM Contact WHERE Id = :con1.Id];

        System.assertEquals(checkContact1.Latest_New_Live_Letter_Mailed_Date__c, Date.today().addMonths(-3));

        Contact checkContact2 = [SELECT Latest_Drug_Add_Letter_Mailed_Date__c FROM Contact WHERE Id = :con2.Id];

        System.assertEquals(checkContact2.Latest_Drug_Add_Letter_Mailed_Date__c, Date.today().addMonths(-2));
    }
}