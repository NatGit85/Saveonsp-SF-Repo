@IsTest
private class MemberEventBatchTest {
    @IsTest
    static void testBehavior() {
        List<Drug__c> testDrugsUpdate = TestDataFactory.stageDrugs(1);

        insert testDrugsUpdate;

        Formulary__c testFormulary = TestDataFactory.stageFormulary('Test Formulary');

        insert testFormulary;

        List<Formulary_Drug__c> testFormularyDrugs = TestDataFactory.stageFormularyDrugs(testFormulary.Id, testDrugsUpdate);

        insert testFormularyDrugs;

        List<Account> clients = TestDataFactory.stageClientAccounts(1, testFormulary.Id);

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

        // benefit3 is used for the drug removal — new campaign creation scenario.
        // Service_Offering_Start_Date__c is set to today - 6 months so that con4's
        // Drug_Removal_Date__c (today + 1 day) clears the "after go-live" guard in the batch.
        // Uses SaveOnSP Select (2.0) to avoid any overlap validation with benefit1 (Standard SaveOnSP)
        // and benefit2 (Adapt).
        Benefit__c benefit3 = new Benefit__c(
                Name = 'Test Client Account 1-Removal',
                Client_Account__c = clients[0].Id,
                Benefit_Status__c = 'Active',
                Service_Offering__c = 'SaveOnSP Select (2.0)',
                Service_Offering_Start_Date__c = System.today().addMonths(-6),
                Service_Offering_End_Date__c = System.today().addYears(1)
        );

        testBenefits.add(benefit3);

        insert testBenefits;

        // Note: The benefit flow creates a New Live / Go Live campaign for each benefit on insert:
        //   benefit1 → Effective_Date__c = today
        //   benefit2 → Effective_Date__c = today
        //   benefit3 → Effective_Date__c = today - 6 months
        // These flow-created campaigns are part of the pre-batch state and factor into all assertions.

        List<Campaign> campaignsList = new List<Campaign>();

        // camp2 and campDrugListChange are Drug List Change campaigns on benefit2 used to verify
        // the batch does not incorrectly match drug removal contacts to non-removal subtypes.
        Campaign camp2 = new Campaign(
                Name = 'Drug Add',
                Client_Account__c = clients[0].Id,
                Benefit__c = benefit2.Id,
                Type = 'Drug List Change',
                Effective_Date__c = Date.today()
        );

        campaignsList.add(camp2);

        Campaign campDrugListChange = new Campaign(
                Name = 'Drug List Change',
                Client_Account__c = clients[0].Id,
                Benefit__c = benefit2.Id,
                Type = 'Drug List Change',
                Sub_Type__c = 'LAG',
                Effective_Date__c = Date.today().addMonths(1)
        );

        campaignsList.add(campDrugListChange);

        // Existing Drug Removal campaign on benefit2 — con3 should match this and be linked
        // rather than triggering creation of a duplicate campaign.
        Campaign campDrugRemovalExisting = new Campaign(
                Name = 'Drug Removal Existing',
                Client_Account__c = clients[0].Id,
                Benefit__c = benefit2.Id,
                Type = 'Drug List Change',
                Sub_Type__c = 'Client Drug List Change - Removal',
                Effective_Date__c = Date.today().addMonths(2)
        );

        campaignsList.add(campDrugRemovalExisting);

        insert campaignsList;

        Id memberRecTypeId = Schema.SObjectType.Contact.getRecordTypeInfosByName().get('Member').getRecordTypeId();

        List<Contact> testContacts = new List<Contact>();

        Contact con1 = new Contact(
                RecordTypeId = memberRecTypeId,
                Client__c = clients[0].Id,
                Benefit__c = benefit1.Id,
                Contact_Source__c = 'Lookback - New GL',
                Member_Go_Live_Date__c = Date.today(),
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

        // con2: Contact_Source__c = 'Migrating' — verifies this contact is now excluded
        // from processing entirely following the April 2026 change to MemberEventBatch.
        // Previously this contact would have triggered creation of a new Migrating New Live
        // campaign; it should now be excluded from the batch query and generate no campaigns
        // or campaign members.
        Contact con2 = new Contact(
                RecordTypeId = memberRecTypeId,
                Client__c = clients[0].Id,
                Benefit__c = benefit1.Id,
                Contact_Source__c = 'Migrating',
                Member_Go_Live_Date__c = Date.today().addMonths(1),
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

        // con3: has both Drug_Removal_Date__c and Drug_Removal_Drug__c populated and matches
        // campDrugRemovalExisting — verifies no new campaign is created and a member is linked.
        // Contact_Source__c = 'New' so con3 does not trigger New Live processing, isolating
        // the drug removal matching assertion.
        Contact con3 = new Contact(
                RecordTypeId = memberRecTypeId,
                Client__c = clients[0].Id,
                Benefit__c = benefit2.Id,
                Contact_Source__c = 'New',
                Drug_Removal_Date__c = Date.today().addMonths(2),
                Drug_Removal_Drug__c = testDrugsUpdate[0].Id,
                FirstName = 'Test',
                LastName = 'Member3',
                Email = 'test.member3@example.com',
                Birthdate = Date.newInstance(1990, 06, 15),
                Gender__c = 'Female',
                MailingStreet = '456 Oak Ave',
                MailingCity = 'Detroit',
                MailingState = 'MI',
                MailingPostalCode = '48226',
                MailingCountry = 'United States'
        );

        testContacts.add(con3);

        // con4: has both Drug_Removal_Date__c and Drug_Removal_Drug__c populated but no
        // matching existing campaign — verifies a new Drug List Change / Client Drug List Change - Removal
        // campaign is created. Contact_Source__c = 'New' so the contact qualifies for the batch
        // query solely via the Drug_Removal_Date__c != null AND Drug_Removal_Drug__c != null branch,
        // eliminating any interaction with New Live processing.
        // Member_Go_Live_Date__c is set to today - 1 day (within 90 days) so the removal date
        // (today + 1 day) clearly passes the "after go-live" guard.
        // Client_Go_Live_Date__c is a formula field reflecting clients[0].Go_Live_Date__c
        // (today - 1 year), which exceeds Days_in_the_Past = 90 and is therefore ignored by
        // the batch, so Member_Go_Live_Date__c is the sole go-live anchor here.
        Contact con4 = new Contact(
                RecordTypeId = memberRecTypeId,
                Client__c = clients[0].Id,
                Benefit__c = benefit3.Id,
                Contact_Source__c = 'New',
                Member_Go_Live_Date__c = Date.today().addDays(-1),
                Drug_Removal_Date__c = Date.today().addDays(1),
                Drug_Removal_Drug__c = testDrugsUpdate[0].Id,
                FirstName = 'Test',
                LastName = 'Member4',
                Email = 'test.member4@example.com',
                Birthdate = Date.newInstance(1975, 03, 22),
                Gender__c = 'Male',
                MailingStreet = '789 Elm St',
                MailingCity = 'Detroit',
                MailingState = 'MI',
                MailingPostalCode = '48226',
                MailingCountry = 'United States'
        );

        testContacts.add(con4);

        // con5: Contact_Source__c = 'Benefit Replacement' — verifies this contact is excluded
        // from processing entirely and does not generate any campaigns or campaign members.
        Contact con5 = new Contact(
                RecordTypeId = memberRecTypeId,
                Client__c = clients[0].Id,
                Benefit__c = benefit1.Id,
                Contact_Source__c = 'Benefit Replacement',
                Member_Go_Live_Date__c = Date.today().addMonths(1),
                Drug_Removal_Date__c = Date.today().addMonths(3),
                Drug_Removal_Drug__c = testDrugsUpdate[0].Id,
                FirstName = 'Test',
                LastName = 'Member5',
                Email = 'test.member5@example.com',
                Birthdate = Date.newInstance(1988, 11, 05),
                Gender__c = 'Female',
                MailingStreet = '321 Pine Rd',
                MailingCity = 'Detroit',
                MailingState = 'MI',
                MailingPostalCode = '48226',
                MailingCountry = 'United States'
        );

        testContacts.add(con5);

        insert testContacts;

        // Snapshot campaign counts before the batch runs so assertions are resilient to any
        // campaigns created by flows or triggers during test data setup (e.g. the benefit flow
        // that creates a New Live / Go Live campaign for each benefit on insert).
        Integer preBatchNewLiveCount = [SELECT COUNT() FROM Campaign WHERE Type = 'New Live'];
        Integer preBatchDrugListChangeCount = [SELECT COUNT() FROM Campaign WHERE Type = 'Drug List Change'];

        Test.startTest();

        MemberEventBatch meBatch = new MemberEventBatch();
        Database.QueryLocator ql = meBatch.start(null);
        Database.QueryLocatorIterator it = ql.iterator();

        List<Contact> batchContacts = new List<Contact>();
        while(it.hasNext()){
            batchContacts.add((Contact) it.next());
        }

        meBatch.execute(null, batchContacts);
        meBatch.finish(null);

        Test.stopTest();

        // Con1 matches the flow-created Go Live campaign for benefit1
        // (Member_Go_Live_Date__c = today within its window) so no new campaign is created for con1.
        // Con2 (Migrating) is excluded from the batch query entirely — no new New Live campaign
        // should be created for it. Net result: no new New Live campaigns from this batch run.
        List<Campaign> checkNewLiveCampaign = [SELECT Id FROM Campaign WHERE Type = 'New Live'];

        System.assertEquals(preBatchNewLiveCount, checkNewLiveCampaign.size(), 'Expected no new New Live campaigns — con1 matches existing and con2 (Migrating) is excluded from batch query');

        // The batch should create 1 new Drug List Change campaign for con4 (benefit3,
        // Drug_Removal_Date__c = today + 1 day — no matching Removal campaign on benefit3).
        // Con3 matches campDrugRemovalExisting so no new campaign is created for it.
        List<Campaign> checkDrugListChangeCampaign = [SELECT Id FROM Campaign WHERE Type = 'Drug List Change'];

        System.assertEquals(preBatchDrugListChangeCount + 1, checkDrugListChangeCampaign.size(), 'Expected 1 new Drug List Change campaign created by batch for con4 drug removal');

        // Verify the newly created Drug Removal campaign has the correct subtype and effective date.
        List<Campaign> checkNewDrugRemovalCampaign = [SELECT Id, Sub_Type__c, Effective_Date__c
                                                        FROM Campaign
                                                        WHERE Type = 'Drug List Change'
                                                        AND Sub_Type__c = 'Client Drug List Change - Removal'
                                                        AND Benefit__c = :benefit3.Id];

        System.assertEquals(1, checkNewDrugRemovalCampaign.size(), 'Expected 1 new Drug Removal campaign created for con4 on benefit3');
        System.assertEquals(Date.today().addDays(1), checkNewDrugRemovalCampaign[0].Effective_Date__c, 'Expected Drug Removal campaign Effective Date to match con4 Drug_Removal_Date__c');

        // Verify con3 was linked to the existing Drug Removal campaign (campDrugRemovalExisting).
        List<CampaignMember> checkCon3Membership = [SELECT Id FROM CampaignMember
                                                        WHERE ContactId = :testContacts[2].Id
                                                        AND CampaignId = :campDrugRemovalExisting.Id];

        System.assertEquals(1, checkCon3Membership.size(), 'Expected con3 to be linked to the existing Drug Removal campaign');

        // Verify con4 was linked to the newly created Drug Removal campaign.
        List<CampaignMember> checkCon4Membership = [SELECT Id FROM CampaignMember
                                                        WHERE ContactId = :testContacts[3].Id
                                                        AND CampaignId IN :checkNewDrugRemovalCampaign];

        System.assertEquals(1, checkCon4Membership.size(), 'Expected con4 to be linked to the newly created Drug Removal campaign');

        // Verify con2 (Migrating) was not linked to any campaign — excluded from batch query.
        List<CampaignMember> checkCon2Membership = [SELECT Id FROM CampaignMember
                                                        WHERE ContactId = :testContacts[1].Id];

        System.assertEquals(0, checkCon2Membership.size(), 'Expected con2 (Migrating) to not be linked to any campaign');

        // Verify con5 (Benefit Replacement) was not linked to any campaign.
        List<CampaignMember> checkCon5Membership = [SELECT Id FROM CampaignMember
                                                        WHERE ContactId = :testContacts[4].Id];

        System.assertEquals(0, checkCon5Membership.size(), 'Expected con5 (Benefit Replacement) to not be linked to any campaign');
    }
}