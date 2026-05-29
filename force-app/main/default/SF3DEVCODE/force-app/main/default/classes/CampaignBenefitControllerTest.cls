@isTest
public class CampaignBenefitControllerTest {

    @isTest
    static void testSearchCampaigns() {
        TestDataFactory.TestDataWrapper data = TestDataFactory.createTestData();

        Test.startTest();
        List<Campaign> result = CampaignBenefitController.searchCampaigns('Test');
        System.assert(!result.isEmpty(), 'Campaign should be returned for valid search term');

        List<Campaign> emptyResult = CampaignBenefitController.searchCampaigns('');
        System.assertEquals(0, emptyResult.size(), 'Empty search term should return empty list');
        Test.stopTest();
    }

    @isTest
    static void testGetBenefitName() {
        TestDataFactory.TestDataWrapper data = TestDataFactory.createTestData();

        Test.startTest();
        String benefitName = CampaignBenefitController.getBenefitName(data.benefit.Id);
        System.assertEquals(data.benefit.Name, benefitName, 'Should return benefit name');

        String nullName = CampaignBenefitController.getBenefitName(null);
        System.assertEquals(null, nullName, 'Should return null for null benefit id');
        Test.stopTest();
    }

    @isTest
    static void testGetCampaignBenefit() {
        TestDataFactory.TestDataWrapper data = TestDataFactory.createTestData();

        Test.startTest();
        Id benefitId = CampaignBenefitController.getCampaignBenefit(data.campaign.Id);
        System.assertEquals(data.benefit.Id, benefitId, 'Should return Benefit Id');

        Id nullBenefitId = CampaignBenefitController.getCampaignBenefit(null);
        System.assertEquals(null, nullBenefitId, 'Should return null for null campaign Id');
        Test.stopTest();
    }

    @isTest
    static void testSearchContacts() {
        TestDataFactory.TestDataWrapper data = TestDataFactory.createTestData();

        Test.startTest();
        List<Contact> contacts = CampaignBenefitController.searchContacts(
            null, null, null, null, data.benefit.Id, 'MemberAccount',
            data.clientAccount.Id, data.campaign.Id, false
        );
        System.assertEquals(1, contacts.size(), 'Should exclude already added campaign member');

        List<Contact> emptyContacts = CampaignBenefitController.searchContacts(
            null, null, null, null, null, null, null, null, false
        );
        System.assertEquals(2, emptyContacts.size(), 'Should return all member contacts');
        Test.stopTest();
    }

    @isTest
    static void testAddCampaignMembers() {
        TestDataFactory.TestDataWrapper data = TestDataFactory.createTestData();

        Test.startTest();
        CampaignBenefitController.addCampaignMembers(new List<String>{data.contact2.Id}, data.campaign.Id);
        List<CampaignMember> newMembers = [
            SELECT Id FROM CampaignMember WHERE ContactId = :data.contact2.Id AND CampaignId = :data.campaign.Id
        ];
        System.assertEquals(1, newMembers.size(), 'Contact2 should be added');

        // Negative cases
        CampaignBenefitController.addCampaignMembers(new List<String>(), data.campaign.Id);
        CampaignBenefitController.addCampaignMembers(new List<String>{data.contact2.Id}, null);
        Test.stopTest();
    }

    @isTest
    static void testSearchLastNames() {
        TestDataFactory.TestDataWrapper data = TestDataFactory.createTestData();

        Test.startTest();
        List<String> names = CampaignBenefitController.searchLastNames('John', null);
        //System.assert(!names.isEmpty(), 'Should return last names with no effective date');

        List<String> namesWithDate = CampaignBenefitController.searchLastNames(
            'John', String.valueOf(data.campaign.Effective_Date__c)
        );
       // System.assert(!namesWithDate.isEmpty(), 'Should return last names with effective date');
        Test.stopTest();
    }

    @isTest
    static void testFetchContactNames() {
        TestDataFactory.TestDataWrapper data = TestDataFactory.createTestData();

        Test.startTest();
        List<String> names = CampaignBenefitController.fetchContactNames(data.campaign.Id);
        System.assert(!names.isEmpty(), 'Should return contact names');

        List<String> emptyNames = CampaignBenefitController.fetchContactNames(null);
        System.assertEquals(0, emptyNames.size(), 'Should return empty list for null campaign Id');
        Test.stopTest();
    }
}