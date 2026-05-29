@IsTest
private class MemberEventBatchTestDataSetupTest {

    // -----------------------------------------------------------------------------------------
    // testFirstRun — verifies that run() correctly creates all expected records.
    // Assertions are existence-based (query by specific name) rather than count-based
    // to avoid interference from any pre-existing ME Test records in the org.
    // -----------------------------------------------------------------------------------------
    @IsTest
    static void testFirstRun() {
        Drug__c drug = new Drug__c(Name = 'Test Drug');
        insert drug;

        Test.startTest();
        try {
            MemberEventBatchTestDataSetup.run();
        } catch(Exception e) {
            System.assert(false, 'MemberEventBatchTestDataSetup.run() threw an unexpected exception: '
                + e.getMessage() + ' | Stack: ' + e.getStackTraceString());
        }
        Test.stopTest();

        // --- Accounts ---
        // Verify each of the 13 expected accounts exists by name.
        for(Integer i = 1; i <= 13; i++) {
            List<Account> acct = [SELECT Id FROM Account WHERE Name = :('ME Test ' + i)];
            System.assertEquals(1, acct.size(), 'Expected ME Test ' + i + ' account to exist');
        }

        // Account 9 should have expired Go_Live_Date__c for the all-dates-expired scenario.
        List<Account> acct9 = [SELECT Go_Live_Date__c FROM Account WHERE Name = 'ME Test 9'];
        System.assertEquals(System.today().addDays(-120), acct9[0].Go_Live_Date__c,
            'Expected ME Test 9 Go_Live_Date__c to be today - 120 days');

        // --- Benefits ---
        List<Benefit__c> ben11a = [SELECT Id FROM Benefit__c WHERE Name = 'ME Test 11-Adapt'];
        System.assertEquals(1, ben11a.size(), 'Expected ME Test 11-Adapt benefit to exist');

        List<Benefit__c> ben11b = [SELECT Id FROM Benefit__c WHERE Name = 'ME Test 11-Standard SaveOnSP'];
        System.assertEquals(1, ben11b.size(), 'Expected ME Test 11-Standard SaveOnSP benefit to exist');

        List<Benefit__c> ben12a = [SELECT Id FROM Benefit__c WHERE Name = 'ME Test 12-Adapt'];
        System.assertEquals(1, ben12a.size(), 'Expected ME Test 12-Adapt benefit to exist');

        List<Benefit__c> ben12b = [SELECT Id FROM Benefit__c WHERE Name = 'ME Test 12-Standard SaveOnSP'];
        System.assertEquals(1, ben12b.size(), 'Expected ME Test 12-Standard SaveOnSP benefit to exist');

        // --- Campaigns ---
        // Query the ben11a and ben12a benefits by their flow-generated names to get their Ids,
        // then verify the Drug Add and Drug Removal match campaigns by Type, Sub_Type__c,
        // Effective_Date__c, and Benefit__c since the campaign Name may be overwritten by a flow.
        List<Benefit__c> ben11aForCamp = [SELECT Id FROM Benefit__c WHERE Name = 'ME Test 11-Adapt'];
        System.assertEquals(1, ben11aForCamp.size(), 'Expected ME Test 11-Adapt benefit for campaign lookup');

        List<Campaign> drugAddMatch = [SELECT Sub_Type__c, Effective_Date__c FROM Campaign
                                        WHERE Benefit__c = :ben11aForCamp[0].Id
                                        AND Type = 'Drug List Change'
                                        AND Sub_Type__c = 'Client Drug List Change - Add'
                                        AND Effective_Date__c = :System.today().addDays(30)];
        System.assertEquals(1, drugAddMatch.size(),
            'Expected 1 Drug Add match campaign on ME Test 11-Adapt benefit');
        System.assertEquals(System.today().addDays(30), drugAddMatch[0].Effective_Date__c,
            'Expected Drug Add match campaign Effective_Date__c = today + 30 days');

        List<Benefit__c> ben12aForCamp = [SELECT Id FROM Benefit__c WHERE Name = 'ME Test 12-Adapt'];
        System.assertEquals(1, ben12aForCamp.size(), 'Expected ME Test 12-Adapt benefit for campaign lookup');

        List<Campaign> drugRemovalMatch = [SELECT Sub_Type__c, Effective_Date__c FROM Campaign
                                            WHERE Benefit__c = :ben12aForCamp[0].Id
                                            AND Type = 'Drug List Change'
                                            AND Sub_Type__c = 'Client Drug List Change - Removal'
                                            AND Effective_Date__c = :System.today().addDays(30)];
        System.assertEquals(1, drugRemovalMatch.size(),
            'Expected 1 Drug Removal match campaign on ME Test 12-Adapt benefit');
        System.assertEquals(System.today().addDays(30), drugRemovalMatch[0].Effective_Date__c,
            'Expected Drug Removal match campaign Effective_Date__c = today + 30 days');

        // --- Contacts ---
        // S1: match via Member_Go_Live_Date__c
        List<Contact> s1 = [SELECT Contact_Source__c, Member_Go_Live_Date__c FROM Contact
                             WHERE LastName = 'S1-Match Member GL'];
        System.assertEquals(1, s1.size(), 'Expected S1 contact to exist');
        System.assertEquals('Lookback - New GL', s1[0].Contact_Source__c,
            'Expected S1 Contact_Source__c = Lookback - New GL');
        System.assertEquals(System.today(), s1[0].Member_Go_Live_Date__c,
            'Expected S1 Member_Go_Live_Date__c = today (within flow campaign window)');

        // S2: match via Service_Offering_Start_Date__c — no Member_Go_Live_Date__c
        List<Contact> s2 = [SELECT Member_Go_Live_Date__c FROM Contact
                             WHERE LastName = 'S2-Match Service Offering GL'];
        System.assertEquals(1, s2.size(), 'Expected S2 contact to exist');
        System.assertEquals(null, s2[0].Member_Go_Live_Date__c,
            'Expected S2 Member_Go_Live_Date__c to be null');

        // S3: match via Client_Go_Live_Date__c
        List<Contact> s3 = [SELECT Contact_Source__c FROM Contact
                             WHERE LastName = 'S3-Match Client GL'];
        System.assertEquals(1, s3.size(), 'Expected S3 contact to exist');

        // S4: create new Go Live campaign — date outside flow campaign window
        List<Contact> s4 = [SELECT Contact_Source__c, Member_Go_Live_Date__c FROM Contact
                             WHERE LastName = 'S4-Create Go Live Lookback New GL'];
        System.assertEquals(1, s4.size(), 'Expected S4 contact to exist');
        System.assertEquals('Lookback - New GL', s4[0].Contact_Source__c,
            'Expected S4 Contact_Source__c = Lookback - New GL');
        System.assertEquals(System.today().addDays(45), s4[0].Member_Go_Live_Date__c,
            'Expected S4 Member_Go_Live_Date__c = today + 45 days (outside flow campaign window)');

        // S5: create new LAG campaign
        List<Contact> s5 = [SELECT Contact_Source__c FROM Contact
                             WHERE LastName = 'S5-Create LAG Lookback Lag New GL'];
        System.assertEquals(1, s5.size(), 'Expected S5 contact to exist');
        System.assertEquals('Lookback Lag - New GL', s5[0].Contact_Source__c,
            'Expected S5 Contact_Source__c = Lookback Lag - New GL');

        // S6: create new Go Live campaign — New Lives - Post GL
        List<Contact> s6 = [SELECT Contact_Source__c FROM Contact
                             WHERE LastName = 'S6-Create Go Live New Lives Post GL'];
        System.assertEquals(1, s6.size(), 'Expected S6 contact to exist');
        System.assertEquals('New Lives - Post GL', s6[0].Contact_Source__c,
            'Expected S6 Contact_Source__c = New Lives - Post GL');

        // S7: create new Migrating campaign
        List<Contact> s7 = [SELECT Contact_Source__c FROM Contact
                             WHERE LastName = 'S7-Create Migrating'];
        System.assertEquals(1, s7.size(), 'Expected S7 contact to exist');
        System.assertEquals('Migrating', s7[0].Contact_Source__c,
            'Expected S7 Contact_Source__c = Migrating');

        // S8: Member_Go_Live_Date__c expired, fallback to Service_Offering_Start_Date__c
        List<Contact> s8 = [SELECT Member_Go_Live_Date__c FROM Contact
                             WHERE LastName = 'S8-Expired Member GL Fallback Service Offering'];
        System.assertEquals(1, s8.size(), 'Expected S8 contact to exist');
        System.assertEquals(System.today().addDays(-120), s8[0].Member_Go_Live_Date__c,
            'Expected S8 Member_Go_Live_Date__c = today - 120 days (expired)');

        // S9: all dates expired
        List<Contact> s9 = [SELECT Member_Go_Live_Date__c FROM Contact
                             WHERE LastName = 'S9-All Dates Expired No Campaign'];
        System.assertEquals(1, s9.size(), 'Expected S9 contact to exist');
        System.assertEquals(System.today().addDays(-120), s9[0].Member_Go_Live_Date__c,
            'Expected S9 Member_Go_Live_Date__c = today - 120 days (expired)');

        // S10: WIP Call Campaign active
        List<Contact> s10 = [SELECT Call_Campaign__c, Call_Campaign_Status__c FROM Contact
                              WHERE LastName = 'S10-WIP Active Skipped'];
        System.assertEquals(1, s10.size(), 'Expected S10 contact to exist');
        System.assertNotEquals(null, s10[0].Call_Campaign__c,
            'Expected S10 Call_Campaign__c to be populated');
        System.assertEquals('1st Call Ready', s10[0].Call_Campaign_Status__c,
            'Expected S10 Call_Campaign_Status__c = 1st Call Ready');

        // S11a: Drug Add — match existing campaign
        List<Contact> s11a = [SELECT Drug_Add_Date__c FROM Contact
                               WHERE LastName = 'S11a-Drug Add Match Existing'];
        System.assertEquals(1, s11a.size(), 'Expected S11a contact to exist');
        System.assertEquals(System.today().addDays(30), s11a[0].Drug_Add_Date__c,
            'Expected S11a Drug_Add_Date__c = today + 30 days');

        // S11b: Drug Add — create new campaign
        List<Contact> s11b = [SELECT Drug_Add_Date__c FROM Contact
                               WHERE LastName = 'S11b-Drug Add Create New'];
        System.assertEquals(1, s11b.size(), 'Expected S11b contact to exist');
        System.assertEquals(System.today().addDays(60), s11b[0].Drug_Add_Date__c,
            'Expected S11b Drug_Add_Date__c = today + 60 days');

        // S11c: Drug Add — blocked (date equal to go-live, not greater)
        List<Contact> s11c = [SELECT Drug_Add_Date__c, Member_Go_Live_Date__c FROM Contact
                               WHERE LastName = 'S11c-Drug Add Not After GoLive Blocked'];
        System.assertEquals(1, s11c.size(), 'Expected S11c contact to exist');
        System.assertEquals(s11c[0].Member_Go_Live_Date__c, s11c[0].Drug_Add_Date__c,
            'Expected S11c Drug_Add_Date__c = Member_Go_Live_Date__c (blocked)');

        // S12a: Drug Removal — match existing campaign
        List<Contact> s12a = [SELECT Drug_Removal_Date__c, Drug_Removal_Drug__c FROM Contact
                               WHERE LastName = 'S12a-Drug Removal Match Existing'];
        System.assertEquals(1, s12a.size(), 'Expected S12a contact to exist');
        System.assertEquals(System.today().addDays(30), s12a[0].Drug_Removal_Date__c,
            'Expected S12a Drug_Removal_Date__c = today + 30 days');
        System.assertNotEquals(null, s12a[0].Drug_Removal_Drug__c,
            'Expected S12a Drug_Removal_Drug__c to be populated');

        // S12b: Drug Removal — create new campaign
        List<Contact> s12b = [SELECT Drug_Removal_Date__c FROM Contact
                               WHERE LastName = 'S12b-Drug Removal Create New'];
        System.assertEquals(1, s12b.size(), 'Expected S12b contact to exist');
        System.assertEquals(System.today().addDays(60), s12b[0].Drug_Removal_Date__c,
            'Expected S12b Drug_Removal_Date__c = today + 60 days');

        // S12c: Drug Removal — blocked (Drug_Removal_Drug__c null)
        List<Contact> s12c = [SELECT Drug_Removal_Drug__c FROM Contact
                               WHERE LastName = 'S12c-Drug Removal No Drug Blocked'];
        System.assertEquals(1, s12c.size(), 'Expected S12c contact to exist');
        System.assertEquals(null, s12c[0].Drug_Removal_Drug__c,
            'Expected S12c Drug_Removal_Drug__c to be null');

        // S12d: Drug Removal — blocked (date equal to go-live, not greater)
        List<Contact> s12d = [SELECT Drug_Removal_Date__c, Member_Go_Live_Date__c FROM Contact
                               WHERE LastName = 'S12d-Drug Removal Not After GoLive Blocked'];
        System.assertEquals(1, s12d.size(), 'Expected S12d contact to exist');
        System.assertEquals(s12d[0].Member_Go_Live_Date__c, s12d[0].Drug_Removal_Date__c,
            'Expected S12d Drug_Removal_Date__c = Member_Go_Live_Date__c (blocked)');

        // S13a: excluded — Benefit Replacement
        List<Contact> s13a = [SELECT Contact_Source__c FROM Contact
                               WHERE LastName = 'S13a-Benefit Replacement Excluded'];
        System.assertEquals(1, s13a.size(), 'Expected S13a contact to exist');
        System.assertEquals('Benefit Replacement', s13a[0].Contact_Source__c,
            'Expected S13a Contact_Source__c = Benefit Replacement');

        // S13b: excluded — New with no drug dates
        List<Contact> s13b = [SELECT Contact_Source__c, Drug_Add_Date__c, Drug_Removal_Date__c FROM Contact
                               WHERE LastName = 'S13b-New No Drug Dates Excluded'];
        System.assertEquals(1, s13b.size(), 'Expected S13b contact to exist');
        System.assertEquals('New', s13b[0].Contact_Source__c,
            'Expected S13b Contact_Source__c = New');
        System.assertEquals(null, s13b[0].Drug_Add_Date__c,
            'Expected S13b Drug_Add_Date__c to be null');
        System.assertEquals(null, s13b[0].Drug_Removal_Date__c,
            'Expected S13b Drug_Removal_Date__c to be null');

        // --- WIP Member Campaign ---
        List<Member_Campaigns__c> wipCampaigns = [SELECT Id FROM Member_Campaigns__c WHERE Name = 'WIP'];
        System.assertNotEquals(0, wipCampaigns.size(),
            'Expected at least 1 WIP Member Campaign to exist after run()');
    }

    // -----------------------------------------------------------------------------------------
    // testSecondRun — verifies that run() deletes existing ME Test data and recreates it
    // cleanly. Uses ID comparison rather than counts to confirm delete and recreate occurred.
    // -----------------------------------------------------------------------------------------
    @IsTest
    static void testSecondRun() {
        Drug__c drug = new Drug__c(Name = 'Test Drug');
        insert drug;

        // First run.
        MemberEventBatchTestDataSetup.run();

        // Capture the S1 contact Id created in the first run.
        List<Contact> firstRunS1 = [SELECT Id FROM Contact WHERE LastName = 'S1-Match Member GL'];
        System.assertEquals(1, firstRunS1.size(), 'Expected 1 S1 contact after first run');
        Id firstRunS1Id = firstRunS1[0].Id;

        Test.startTest();
        MemberEventBatchTestDataSetup.run();
        Test.stopTest();

        // The original S1 contact should have been deleted.
        List<Contact> deletedS1 = [SELECT Id FROM Contact WHERE Id = :firstRunS1Id];
        System.assertEquals(0, deletedS1.size(),
            'Expected original S1 contact to be deleted by second run');

        // A fresh S1 contact should now exist with a new Id.
        List<Contact> newS1 = [SELECT Id FROM Contact WHERE LastName = 'S1-Match Member GL'];
        System.assertEquals(1, newS1.size(),
            'Expected a new S1 contact to be created by second run');
        System.assertNotEquals(firstRunS1Id, newS1[0].Id,
            'Expected new S1 contact to have a different Id than the original');

        // WIP Member Campaign should not be duplicated across runs.
        List<Member_Campaigns__c> wipCampaigns = [SELECT Id FROM Member_Campaigns__c WHERE Name = 'WIP'];
        System.assertEquals(1, wipCampaigns.size(),
            'Expected exactly 1 WIP Member Campaign after second run');
    }

    // -----------------------------------------------------------------------------------------
    // testWipCampaignAlreadyExists — verifies that run() reuses an existing WIP Member Campaign
    // rather than creating a duplicate when one already exists before run() is called.
    // -----------------------------------------------------------------------------------------
    @IsTest
    static void testWipCampaignAlreadyExists() {
        Drug__c drug = new Drug__c(Name = 'Test Drug');
        insert drug;

        // Pre-create a WIP Member Campaign to simulate it already existing in the org.
        Member_Campaigns__c existingWip = new Member_Campaigns__c(Name = 'WIP');
        insert existingWip;

        Test.startTest();
        MemberEventBatchTestDataSetup.run();
        Test.stopTest();

        // Should still be exactly 1 WIP record — not duplicated.
        List<Member_Campaigns__c> wipCampaigns = [SELECT Id FROM Member_Campaigns__c WHERE Name = 'WIP'];
        System.assertEquals(1, wipCampaigns.size(),
            'Expected exactly 1 WIP Member Campaign when one already existed before run()');

        // The existing record should have been reused, not replaced.
        System.assertEquals(existingWip.Id, wipCampaigns[0].Id,
            'Expected the pre-existing WIP Member Campaign to be reused, not replaced');
    }
}