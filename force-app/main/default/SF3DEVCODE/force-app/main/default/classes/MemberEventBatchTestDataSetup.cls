/*
Name: MemberEventBatchTestDataSetup

Purpose: Creates test data in UAT to exercise all code paths in MemberEventBatch.
         All records are associated with Account records named "ME Test 1" through "ME Test N".
         Running this class will first delete all existing records tied to "ME Test" accounts,
         then recreate a full set of test data covering every code path.

         To run from the Developer Console anonymous window:
             MemberEventBatchTestDataSetup.run();

Code Paths Exercised:
    New Live — Match to existing Go Live campaign via Member_Go_Live_Date__c
    New Live — Match to existing Go Live campaign via Service_Offering_Start_Date__c (no Member_Go_Live_Date__c)
    New Live — Match to existing Go Live campaign via Client_Go_Live_Date__c (no Member or Service Offering date)
    New Live — Create new campaign, Contact_Source__c = Lookback - New GL  → Sub Type = Go Live
    New Live — Create new campaign, Contact_Source__c = Lookback Lag - New GL → Sub Type = LAG
    New Live — Create new campaign, Contact_Source__c = New Lives - Post GL  → Sub Type = Go Live
    New Live — Create new campaign, Contact_Source__c = Migrating            → Sub Type = Migrating
    New Live — All go-live dates older than Days_in_the_Past (90) → no campaign created
    New Live — Member_Go_Live_Date__c expired, falls back to Service_Offering_Start_Date__c
    New Live — WIP Call Campaign active → contact skipped entirely
    Drug Add — Match to existing Drug Add campaign
    Drug Add — Create new Drug Add campaign (Drug_Add_Date__c after go-live)
    Drug Add — Drug_Add_Date__c not after go-live → no campaign created
    Drug Removal — Match to existing Drug Removal campaign
    Drug Removal — Create new Drug Removal campaign (Drug_Removal_Date__c after go-live)
    Drug Removal — Drug_Removal_Drug__c null → not processed
    Drug Removal — Drug_Removal_Date__c not after go-live → no campaign created
    Exclusion — Contact_Source__c = Benefit Replacement → excluded from query
    Exclusion — Contact_Source__c = New with no drug dates → excluded from query

Notes:
    - The benefit "Member Event After" flow automatically creates a New Live / Go Live campaign
      when a new Benefit__c is inserted. These flow-created campaigns are used as the pre-existing
      campaigns for the matching code paths.
    - Client_Go_Live_Date__c on Contact is a formula field driven by Account.Go_Live_Date__c
      and cannot be set directly.
    - Days_in_the_Past custom label = 90
    - Days_to_Add_to_Member_Event_Effective_Date custom label = 30
    - Days_Since_Contact_Last_Modified custom label = 3

Introduced: March 2026
*/
public with sharing class MemberEventBatchTestDataSetup {

    private static final String ACCOUNT_NAME_PREFIX = 'ME Test';

    // -----------------------------------------------------------------------------------------
    // run() — entry point. Call this from the Developer Console anonymous window:
    //             MemberEventBatchTestDataSetup.run();
    // Wrapped in a Savepoint so any failure rolls back the entire operation.
    // -----------------------------------------------------------------------------------------
    public static void run() {
        Savepoint sp = Database.setSavepoint();

        try {
            deleteExistingData();
            createTestData();
        } catch(Exception e) {
            Database.rollback(sp);
            System.debug('MemberEventBatchTestDataSetup FAILED — rolled back. Error: '
                + e.getMessage() + ' | Stack: ' + e.getStackTraceString());
            throw e;
        }
    }

    // -----------------------------------------------------------------------------------------
    // deleteExistingData() — finds all ME Test accounts and deletes all related records.
    // -----------------------------------------------------------------------------------------
    private static void deleteExistingData() {
        List<Account> meTestAccounts = [SELECT Id FROM Account WHERE Name LIKE :ACCOUNT_NAME_PREFIX + '%'];

        if(meTestAccounts.isEmpty()) {
            System.debug('MemberEventBatchTestDataSetup: No existing ME Test accounts found, skipping delete.');
            return;
        }

        Set<Id> acctIds = new Map<Id, Account>(meTestAccounts).keySet();

        // Delete in child-first order to respect relationships.
        List<CampaignMember> campaignMembers = [SELECT Id FROM CampaignMember
                                                 WHERE Campaign.Client_Account__c IN :acctIds];
        if(!campaignMembers.isEmpty()) delete campaignMembers;

        List<Campaign> campaigns = [SELECT Id FROM Campaign WHERE Client_Account__c IN :acctIds];
        if(!campaigns.isEmpty()) delete campaigns;

        List<Client_Member__c> clientMembers = [SELECT Id FROM Client_Member__c WHERE Client__c IN :acctIds];
        if(!clientMembers.isEmpty()) delete clientMembers;

        List<Contact> contacts = [SELECT Id FROM Contact WHERE Client__c IN :acctIds];
        if(!contacts.isEmpty()) delete contacts;

        List<Benefit__c> benefits = [SELECT Id FROM Benefit__c WHERE Client_Account__c IN :acctIds];
        if(!benefits.isEmpty()) delete benefits;

        delete meTestAccounts;

        System.debug('MemberEventBatchTestDataSetup: Deleted ' + meTestAccounts.size()
            + ' ME Test accounts and all related records.');
    }

    // -----------------------------------------------------------------------------------------
    // createTestData() — creates all accounts, benefits, campaigns, contacts, and client members.
    // -----------------------------------------------------------------------------------------
    private static void createTestData() {
        Id clientAcctRecordTypeId    = Schema.SObjectType.Account.getRecordTypeInfosByDeveloperName().get('Client_Account').getRecordTypeId();
        Id memberContactRecordTypeId = Schema.SObjectType.Contact.getRecordTypeInfosByName().get('Member').getRecordTypeId();

        // ---------------------------------------------------------------------------------
        // ACCOUNTS — one per scenario group.
        // Go_Live_Date__c drives Client_Go_Live_Date__c on Contact (formula field).
        //   Accounts 1-8, 10-13 → Go_Live_Date__c = today (within 90 days)
        //   Account  9           → Go_Live_Date__c = today - 120 days (all dates expired path)
        // ---------------------------------------------------------------------------------
        List<Account> accounts = new List<Account>();
        for(Integer i = 1; i <= 13; i++) {
            accounts.add(new Account(
                Name                  = ACCOUNT_NAME_PREFIX + ' ' + i,
                Type                  = 'Client',
                RecordTypeId          = clientAcctRecordTypeId,
                Client_Status__c      = 'Active',
                Business_Type__c      = 'Labor',
                Carrier__c            = '1234-000' + i,
                BAA_Complete__c       = 'Yes',
                type_of_agreement__c  = 'Test',
                Type_of_Agreement1__c = 'Direct Contract',
                Contract_Complete__c  = 'Yes',
                Prospect_Groups__c    = 'ME Test data.',
                Exception_Pharmacy__c = 'Yes-Client Specific',
                BillingStreet         = i + ' Main St',
                BillingCity           = 'Detroit',
                BillingState          = 'MI',
                BillingPostalCode     = '48226',
                BillingCountry        = 'United States',
                Go_Live_Date__c       = (i == 9) ? System.today().addDays(-120) : System.today()
            ));
        }
        insert accounts;

        Account acct1  = accounts[0];   // Match via Member_Go_Live_Date__c
        Account acct2  = accounts[1];   // Match via Service_Offering_Start_Date__c
        Account acct3  = accounts[2];   // Match via Client_Go_Live_Date__c
        Account acct4  = accounts[3];   // Create Go Live (Lookback - New GL)
        Account acct5  = accounts[4];   // Create LAG (Lookback Lag - New GL)
        Account acct6  = accounts[5];   // Create Go Live (New Lives - Post GL)
        Account acct7  = accounts[6];   // Create Migrating
        Account acct8  = accounts[7];   // Fallback: Member GL expired → Service Offering Start
        Account acct9  = accounts[8];   // All dates expired → no campaign
        Account acct10 = accounts[9];   // WIP Call Campaign → skipped
        Account acct11 = accounts[10];  // Drug Add paths
        Account acct12 = accounts[11];  // Drug Removal paths
        Account acct13 = accounts[12];  // Exclusion paths

        // ---------------------------------------------------------------------------------
        // BENEFITS
        // The benefit flow creates a New Live / Go Live campaign with
        // Effective_Date__c = Service_Offering_Start_Date__c for each benefit on insert.
        // These are the pre-existing campaigns used for the matching code paths.
        // ---------------------------------------------------------------------------------
        List<Benefit__c> benefits = new List<Benefit__c>();

        // Acct 1 — match via Member_Go_Live_Date__c. Flow creates campaign at today.
        benefits.add(new Benefit__c(
            Name                           = ACCOUNT_NAME_PREFIX + ' 1-Standard SaveOnSP',
            Client_Account__c              = acct1.Id,
            Benefit_Status__c              = 'Active',
            Service_Offering__c            = 'Standard SaveOnSP',
            Service_Offering_Start_Date__c = System.today(),
            Service_Offering_End_Date__c   = System.today().addYears(1)
        ));

        // Acct 2 — match via Service_Offering_Start_Date__c. No Member_Go_Live_Date__c on contact.
        benefits.add(new Benefit__c(
            Name                           = ACCOUNT_NAME_PREFIX + ' 2-Standard SaveOnSP',
            Client_Account__c              = acct2.Id,
            Benefit_Status__c              = 'Active',
            Service_Offering__c            = 'Standard SaveOnSP',
            Service_Offering_Start_Date__c = System.today(),
            Service_Offering_End_Date__c   = System.today().addYears(1)
        ));

        // Acct 3 — match via Client_Go_Live_Date__c.
        // Service_Offering_Start_Date__c = today-120 (expired) so batch falls through to
        // Client_Go_Live_Date__c (formula = acct3.Go_Live_Date__c = today).
        // Flow creates campaign at today-120 but contact matches on Client_Go_Live_Date__c = today.
        // A new campaign will be created at today by the batch for this scenario.
        benefits.add(new Benefit__c(
            Name                           = ACCOUNT_NAME_PREFIX + ' 3-Standard SaveOnSP',
            Client_Account__c              = acct3.Id,
            Benefit_Status__c              = 'Active',
            Service_Offering__c            = 'Standard SaveOnSP',
            Service_Offering_Start_Date__c = System.today().addDays(-120),
            Service_Offering_End_Date__c   = System.today().addYears(1)
        ));

        // Acct 4 — Lookback - New GL, create new Go Live campaign.
        // Contact Member_Go_Live_Date__c = today+45 outside flow campaign window (today to today+30).
        benefits.add(new Benefit__c(
            Name                           = ACCOUNT_NAME_PREFIX + ' 4-Standard SaveOnSP',
            Client_Account__c              = acct4.Id,
            Benefit_Status__c              = 'Active',
            Service_Offering__c            = 'Standard SaveOnSP',
            Service_Offering_Start_Date__c = System.today(),
            Service_Offering_End_Date__c   = System.today().addYears(1)
        ));

        // Acct 5 — Lookback Lag - New GL, create new LAG campaign.
        benefits.add(new Benefit__c(
            Name                           = ACCOUNT_NAME_PREFIX + ' 5-Standard SaveOnSP',
            Client_Account__c              = acct5.Id,
            Benefit_Status__c              = 'Active',
            Service_Offering__c            = 'Standard SaveOnSP',
            Service_Offering_Start_Date__c = System.today(),
            Service_Offering_End_Date__c   = System.today().addYears(1)
        ));

        // Acct 6 — New Lives - Post GL, create new Go Live campaign.
        benefits.add(new Benefit__c(
            Name                           = ACCOUNT_NAME_PREFIX + ' 6-Standard SaveOnSP',
            Client_Account__c              = acct6.Id,
            Benefit_Status__c              = 'Active',
            Service_Offering__c            = 'Standard SaveOnSP',
            Service_Offering_Start_Date__c = System.today(),
            Service_Offering_End_Date__c   = System.today().addYears(1)
        ));

        // Acct 7 — Migrating, create new Migrating campaign.
        benefits.add(new Benefit__c(
            Name                           = ACCOUNT_NAME_PREFIX + ' 7-Standard SaveOnSP',
            Client_Account__c              = acct7.Id,
            Benefit_Status__c              = 'Active',
            Service_Offering__c            = 'Standard SaveOnSP',
            Service_Offering_Start_Date__c = System.today(),
            Service_Offering_End_Date__c   = System.today().addYears(1)
        ));

        // Acct 8 — Member_Go_Live_Date__c expired → fallback to Service_Offering_Start_Date__c = today.
        benefits.add(new Benefit__c(
            Name                           = ACCOUNT_NAME_PREFIX + ' 8-Standard SaveOnSP',
            Client_Account__c              = acct8.Id,
            Benefit_Status__c              = 'Active',
            Service_Offering__c            = 'Standard SaveOnSP',
            Service_Offering_Start_Date__c = System.today(),
            Service_Offering_End_Date__c   = System.today().addYears(1)
        ));

        // Acct 9 — All dates expired → no campaign created.
        // Service_Offering_Start_Date__c = today-120 and Go_Live_Date__c = today-120 on acct9.
        benefits.add(new Benefit__c(
            Name                           = ACCOUNT_NAME_PREFIX + ' 9-Standard SaveOnSP',
            Client_Account__c              = acct9.Id,
            Benefit_Status__c              = 'Active',
            Service_Offering__c            = 'Standard SaveOnSP',
            Service_Offering_Start_Date__c = System.today().addDays(-120),
            Service_Offering_End_Date__c   = System.today().addYears(1)
        ));

        // Acct 10 — WIP Call Campaign path.
        benefits.add(new Benefit__c(
            Name                           = ACCOUNT_NAME_PREFIX + ' 10-Standard SaveOnSP',
            Client_Account__c              = acct10.Id,
            Benefit_Status__c              = 'Active',
            Service_Offering__c            = 'Standard SaveOnSP',
            Service_Offering_Start_Date__c = System.today(),
            Service_Offering_End_Date__c   = System.today().addYears(1)
        ));

        // Acct 11a — Drug Add match path.
        benefits.add(new Benefit__c(
            Name                           = ACCOUNT_NAME_PREFIX + ' 11a-Adapt',
            Client_Account__c              = acct11.Id,
            Benefit_Status__c              = 'Active',
            Service_Offering__c            = 'Adapt',
            Service_Offering_Start_Date__c = System.today(),
            Service_Offering_End_Date__c   = System.today().addYears(1)
        ));

        // Acct 11b — Drug Add create and blocked paths.
        benefits.add(new Benefit__c(
            Name                           = ACCOUNT_NAME_PREFIX + ' 11b-Standard SaveOnSP',
            Client_Account__c              = acct11.Id,
            Benefit_Status__c              = 'Active',
            Service_Offering__c            = 'Standard SaveOnSP',
            Service_Offering_Start_Date__c = System.today(),
            Service_Offering_End_Date__c   = System.today().addYears(1)
        ));

        // Acct 12a — Drug Removal match path.
        benefits.add(new Benefit__c(
            Name                           = ACCOUNT_NAME_PREFIX + ' 12a-Adapt',
            Client_Account__c              = acct12.Id,
            Benefit_Status__c              = 'Active',
            Service_Offering__c            = 'Adapt',
            Service_Offering_Start_Date__c = System.today(),
            Service_Offering_End_Date__c   = System.today().addYears(1)
        ));

        // Acct 12b — Drug Removal create and blocked paths.
        benefits.add(new Benefit__c(
            Name                           = ACCOUNT_NAME_PREFIX + ' 12b-Standard SaveOnSP',
            Client_Account__c              = acct12.Id,
            Benefit_Status__c              = 'Active',
            Service_Offering__c            = 'Standard SaveOnSP',
            Service_Offering_Start_Date__c = System.today(),
            Service_Offering_End_Date__c   = System.today().addYears(1)
        ));

        // Acct 13 — Exclusion paths.
        benefits.add(new Benefit__c(
            Name                           = ACCOUNT_NAME_PREFIX + ' 13-Standard SaveOnSP',
            Client_Account__c              = acct13.Id,
            Benefit_Status__c              = 'Active',
            Service_Offering__c            = 'Standard SaveOnSP',
            Service_Offering_Start_Date__c = System.today(),
            Service_Offering_End_Date__c   = System.today().addYears(1)
        ));

        insert benefits;

        Benefit__c ben1   = benefits[0];
        Benefit__c ben2   = benefits[1];
        Benefit__c ben3   = benefits[2];
        Benefit__c ben4   = benefits[3];
        Benefit__c ben5   = benefits[4];
        Benefit__c ben6   = benefits[5];
        Benefit__c ben7   = benefits[6];
        Benefit__c ben8   = benefits[7];
        Benefit__c ben9   = benefits[8];
        Benefit__c ben10  = benefits[9];
        Benefit__c ben11a = benefits[10];
        Benefit__c ben11b = benefits[11];
        Benefit__c ben12a = benefits[12];
        Benefit__c ben12b = benefits[13];
        Benefit__c ben13  = benefits[14];

        // ---------------------------------------------------------------------------------
        // CAMPAIGNS — Drug Add and Drug Removal matching campaigns.
        // Flow already created New Live / Go Live campaigns for each benefit above.
        // ---------------------------------------------------------------------------------
        Campaign drugAddMatchCampaign = new Campaign(
            Name              = ACCOUNT_NAME_PREFIX + ' 11a Drug Add Match',
            Client_Account__c = acct11.Id,
            Benefit__c        = ben11a.Id,
            Type              = 'Drug List Change',
            Sub_Type__c       = 'Client Drug List Change - Add',
            Effective_Date__c = System.today().addDays(30)
        );
        insert drugAddMatchCampaign;

        Campaign drugRemovalMatchCampaign = new Campaign(
            Name              = ACCOUNT_NAME_PREFIX + ' 12a Drug Removal Match',
            Client_Account__c = acct12.Id,
            Benefit__c        = ben12a.Id,
            Type              = 'Drug List Change',
            Sub_Type__c       = 'Client Drug List Change - Removal',
            Effective_Date__c = System.today().addDays(30)
        );
        insert drugRemovalMatchCampaign;

        // ---------------------------------------------------------------------------------
        // Supporting lookups — Drug record.
        // ---------------------------------------------------------------------------------
        Drug__c drug = [SELECT Id FROM Drug__c LIMIT 1];

        // ---------------------------------------------------------------------------------
        // WIP Member Campaign — create only if one doesn't already exist.
        // ---------------------------------------------------------------------------------
        List<Member_Campaigns__c> existingWip = [SELECT Id FROM Member_Campaigns__c WHERE Name = 'WIP' LIMIT 1];
        Member_Campaigns__c wipCampaign;
        if(existingWip.isEmpty()) {
            wipCampaign = new Member_Campaigns__c(Name = 'WIP');
            insert wipCampaign;
        } else {
            wipCampaign = existingWip[0];
        }

        // ---------------------------------------------------------------------------------
        // CONTACTS
        // ---------------------------------------------------------------------------------
        List<Contact> contacts = new List<Contact>();

        // S1 — Match via Member_Go_Live_Date__c = today (within flow campaign window today to today+30)
        contacts.add(new Contact(
            RecordTypeId           = memberContactRecordTypeId,
            FirstName              = 'ME Test',
            LastName               = 'S1-Match Member GL',
            Email                  = 'metest.s1@example.com',
            Client__c              = acct1.Id,
            Benefit__c             = ben1.Id,
            Contact_Source__c      = 'Lookback - New GL',
            Member_Go_Live_Date__c = System.today(),
            Birthdate              = Date.newInstance(1980, 1, 1),
            Gender__c              = 'Male',
            MailingStreet          = '1 Main St',
            MailingCity            = 'Detroit',
            MailingState           = 'MI',
            MailingPostalCode      = '48226',
            MailingCountry         = 'United States'
        ));

        // S2 — Match via Service_Offering_Start_Date__c (no Member_Go_Live_Date__c on contact)
        contacts.add(new Contact(
            RecordTypeId           = memberContactRecordTypeId,
            FirstName              = 'ME Test',
            LastName               = 'S2-Match Service Offering GL',
            Email                  = 'metest.s2@example.com',
            Client__c              = acct2.Id,
            Benefit__c             = ben2.Id,
            Contact_Source__c      = 'Lookback - New GL',
            Birthdate              = Date.newInstance(1980, 1, 1),
            Gender__c              = 'Male',
            MailingStreet          = '2 Main St',
            MailingCity            = 'Detroit',
            MailingState           = 'MI',
            MailingPostalCode      = '48226',
            MailingCountry         = 'United States'
        ));

        // S3 — Match via Client_Go_Live_Date__c
        // Service_Offering_Start_Date__c on ben3 = today-120 (expired), no Member_Go_Live_Date__c.
        // Batch uses Client_Go_Live_Date__c = today as campaignEffectiveDate → creates new campaign.
        contacts.add(new Contact(
            RecordTypeId           = memberContactRecordTypeId,
            FirstName              = 'ME Test',
            LastName               = 'S3-Match Client GL',
            Email                  = 'metest.s3@example.com',
            Client__c              = acct3.Id,
            Benefit__c             = ben3.Id,
            Contact_Source__c      = 'Lookback - New GL',
            Birthdate              = Date.newInstance(1980, 1, 1),
            Gender__c              = 'Male',
            MailingStreet          = '3 Main St',
            MailingCity            = 'Detroit',
            MailingState           = 'MI',
            MailingPostalCode      = '48226',
            MailingCountry         = 'United States'
        ));

        // S4 — Create new Go Live campaign (Lookback - New GL)
        // Member_Go_Live_Date__c = today+45 outside flow campaign window (today to today+30)
        contacts.add(new Contact(
            RecordTypeId           = memberContactRecordTypeId,
            FirstName              = 'ME Test',
            LastName               = 'S4-Create Go Live Lookback New GL',
            Email                  = 'metest.s4@example.com',
            Client__c              = acct4.Id,
            Benefit__c             = ben4.Id,
            Contact_Source__c      = 'Lookback - New GL',
            Member_Go_Live_Date__c = System.today().addDays(45),
            Birthdate              = Date.newInstance(1980, 1, 1),
            Gender__c              = 'Male',
            MailingStreet          = '4 Main St',
            MailingCity            = 'Detroit',
            MailingState           = 'MI',
            MailingPostalCode      = '48226',
            MailingCountry         = 'United States'
        ));

        // S5 — Create new LAG campaign (Lookback Lag - New GL)
        contacts.add(new Contact(
            RecordTypeId           = memberContactRecordTypeId,
            FirstName              = 'ME Test',
            LastName               = 'S5-Create LAG Lookback Lag New GL',
            Email                  = 'metest.s5@example.com',
            Client__c              = acct5.Id,
            Benefit__c             = ben5.Id,
            Contact_Source__c      = 'Lookback Lag - New GL',
            Member_Go_Live_Date__c = System.today().addDays(45),
            Birthdate              = Date.newInstance(1980, 1, 1),
            Gender__c              = 'Male',
            MailingStreet          = '5 Main St',
            MailingCity            = 'Detroit',
            MailingState           = 'MI',
            MailingPostalCode      = '48226',
            MailingCountry         = 'United States'
        ));

        // S6 — Create new Go Live campaign (New Lives - Post GL)
        contacts.add(new Contact(
            RecordTypeId           = memberContactRecordTypeId,
            FirstName              = 'ME Test',
            LastName               = 'S6-Create Go Live New Lives Post GL',
            Email                  = 'metest.s6@example.com',
            Client__c              = acct6.Id,
            Benefit__c             = ben6.Id,
            Contact_Source__c      = 'New Lives - Post GL',
            Member_Go_Live_Date__c = System.today().addDays(45),
            Birthdate              = Date.newInstance(1980, 1, 1),
            Gender__c              = 'Male',
            MailingStreet          = '6 Main St',
            MailingCity            = 'Detroit',
            MailingState           = 'MI',
            MailingPostalCode      = '48226',
            MailingCountry         = 'United States'
        ));

        // S7 — Create new Migrating campaign
        contacts.add(new Contact(
            RecordTypeId           = memberContactRecordTypeId,
            FirstName              = 'ME Test',
            LastName               = 'S7-Create Migrating',
            Email                  = 'metest.s7@example.com',
            Client__c              = acct7.Id,
            Benefit__c             = ben7.Id,
            Contact_Source__c      = 'Migrating',
            Member_Go_Live_Date__c = System.today().addDays(45),
            Birthdate              = Date.newInstance(1980, 1, 1),
            Gender__c              = 'Male',
            MailingStreet          = '7 Main St',
            MailingCity            = 'Detroit',
            MailingState           = 'MI',
            MailingPostalCode      = '48226',
            MailingCountry         = 'United States'
        ));

        // S8 — Member_Go_Live_Date__c expired (today-120)
        // Batch falls back to Service_Offering_Start_Date__c = today as campaignEffectiveDate
        contacts.add(new Contact(
            RecordTypeId           = memberContactRecordTypeId,
            FirstName              = 'ME Test',
            LastName               = 'S8-Expired Member GL Fallback Service Offering',
            Email                  = 'metest.s8@example.com',
            Client__c              = acct8.Id,
            Benefit__c             = ben8.Id,
            Contact_Source__c      = 'Lookback - New GL',
            Member_Go_Live_Date__c = System.today().addDays(-120),
            Birthdate              = Date.newInstance(1980, 1, 1),
            Gender__c              = 'Male',
            MailingStreet          = '8 Main St',
            MailingCity            = 'Detroit',
            MailingState           = 'MI',
            MailingPostalCode      = '48226',
            MailingCountry         = 'United States'
        ));

        // S9 — All dates expired → no campaign created
        // Member_Go_Live_Date__c = today-120, Service_Offering_Start_Date__c = today-120,
        // Client_Go_Live_Date__c (formula) = today-120
        contacts.add(new Contact(
            RecordTypeId           = memberContactRecordTypeId,
            FirstName              = 'ME Test',
            LastName               = 'S9-All Dates Expired No Campaign',
            Email                  = 'metest.s9@example.com',
            Client__c              = acct9.Id,
            Benefit__c             = ben9.Id,
            Contact_Source__c      = 'Lookback - New GL',
            Member_Go_Live_Date__c = System.today().addDays(-120),
            Birthdate              = Date.newInstance(1980, 1, 1),
            Gender__c              = 'Male',
            MailingStreet          = '9 Main St',
            MailingCity            = 'Detroit',
            MailingState           = 'MI',
            MailingPostalCode      = '48226',
            MailingCountry         = 'United States'
        ));

        // S10 — WIP Call Campaign active → contact enters batch query but is skipped in execute loop
        contacts.add(new Contact(
            RecordTypeId            = memberContactRecordTypeId,
            FirstName               = 'ME Test',
            LastName                = 'S10-WIP Active Skipped',
            Email                   = 'metest.s10@example.com',
            Client__c               = acct10.Id,
            Benefit__c              = ben10.Id,
            Contact_Source__c       = 'Lookback - New GL',
            Member_Go_Live_Date__c  = System.today(),
            Call_Campaign__c        = wipCampaign.Id,
            Call_Campaign_Status__c = '1st Call Ready',
            Birthdate               = Date.newInstance(1980, 1, 1),
            Gender__c               = 'Male',
            MailingStreet           = '10 Main St',
            MailingCity             = 'Detroit',
            MailingState            = 'MI',
            MailingPostalCode       = '48226',
            MailingCountry          = 'United States'
        ));

        // S11a — Drug Add: match existing campaign
        // Drug_Add_Date__c = today+30 matches drugAddMatchCampaign.Effective_Date__c exactly
        contacts.add(new Contact(
            RecordTypeId           = memberContactRecordTypeId,
            FirstName              = 'ME Test',
            LastName               = 'S11a-Drug Add Match Existing',
            Email                  = 'metest.s11a@example.com',
            Client__c              = acct11.Id,
            Benefit__c             = ben11a.Id,
            Contact_Source__c      = 'New',
            Member_Go_Live_Date__c = System.today(),
            Drug_Add_Date__c       = System.today().addDays(30),
            Birthdate              = Date.newInstance(1980, 1, 1),
            Gender__c              = 'Male',
            MailingStreet          = '11 Main St',
            MailingCity            = 'Detroit',
            MailingState           = 'MI',
            MailingPostalCode      = '48226',
            MailingCountry         = 'United States'
        ));

        // S11b — Drug Add: create new campaign
        // Drug_Add_Date__c = today+60, no matching campaign on ben11b
        contacts.add(new Contact(
            RecordTypeId           = memberContactRecordTypeId,
            FirstName              = 'ME Test',
            LastName               = 'S11b-Drug Add Create New',
            Email                  = 'metest.s11b@example.com',
            Client__c              = acct11.Id,
            Benefit__c             = ben11b.Id,
            Contact_Source__c      = 'New',
            Member_Go_Live_Date__c = System.today(),
            Drug_Add_Date__c       = System.today().addDays(60),
            Birthdate              = Date.newInstance(1980, 1, 1),
            Gender__c              = 'Male',
            MailingStreet          = '11 Main St',
            MailingCity            = 'Detroit',
            MailingState           = 'MI',
            MailingPostalCode      = '48226',
            MailingCountry         = 'United States'
        ));

        // S11c — Drug Add: blocked because Drug_Add_Date__c = Member_Go_Live_Date__c (equal, not greater)
        contacts.add(new Contact(
            RecordTypeId           = memberContactRecordTypeId,
            FirstName              = 'ME Test',
            LastName               = 'S11c-Drug Add Not After GoLive Blocked',
            Email                  = 'metest.s11c@example.com',
            Client__c              = acct11.Id,
            Benefit__c             = ben11b.Id,
            Contact_Source__c      = 'New',
            Member_Go_Live_Date__c = System.today(),
            Drug_Add_Date__c       = System.today(),
            Birthdate              = Date.newInstance(1980, 1, 1),
            Gender__c              = 'Female',
            MailingStreet          = '11 Main St',
            MailingCity            = 'Detroit',
            MailingState           = 'MI',
            MailingPostalCode      = '48226',
            MailingCountry         = 'United States'
        ));

        // S12a — Drug Removal: match existing campaign
        // Drug_Removal_Date__c = today+30 matches drugRemovalMatchCampaign.Effective_Date__c exactly
        contacts.add(new Contact(
            RecordTypeId           = memberContactRecordTypeId,
            FirstName              = 'ME Test',
            LastName               = 'S12a-Drug Removal Match Existing',
            Email                  = 'metest.s12a@example.com',
            Client__c              = acct12.Id,
            Benefit__c             = ben12a.Id,
            Contact_Source__c      = 'New',
            Member_Go_Live_Date__c = System.today(),
            Drug_Removal_Date__c   = System.today().addDays(30),
            Drug_Removal_Drug__c   = drug.Id,
            Birthdate              = Date.newInstance(1980, 1, 1),
            Gender__c              = 'Male',
            MailingStreet          = '12 Main St',
            MailingCity            = 'Detroit',
            MailingState           = 'MI',
            MailingPostalCode      = '48226',
            MailingCountry         = 'United States'
        ));

        // S12b — Drug Removal: create new campaign
        // Drug_Removal_Date__c = today+60, no matching campaign on ben12b
        contacts.add(new Contact(
            RecordTypeId           = memberContactRecordTypeId,
            FirstName              = 'ME Test',
            LastName               = 'S12b-Drug Removal Create New',
            Email                  = 'metest.s12b@example.com',
            Client__c              = acct12.Id,
            Benefit__c             = ben12b.Id,
            Contact_Source__c      = 'New',
            Member_Go_Live_Date__c = System.today(),
            Drug_Removal_Date__c   = System.today().addDays(60),
            Drug_Removal_Drug__c   = drug.Id,
            Birthdate              = Date.newInstance(1980, 1, 1),
            Gender__c              = 'Male',
            MailingStreet          = '12 Main St',
            MailingCity            = 'Detroit',
            MailingState           = 'MI',
            MailingPostalCode      = '48226',
            MailingCountry         = 'United States'
        ));

        // S12c — Drug Removal: blocked because Drug_Removal_Drug__c is null → excluded from batch query
        contacts.add(new Contact(
            RecordTypeId           = memberContactRecordTypeId,
            FirstName              = 'ME Test',
            LastName               = 'S12c-Drug Removal No Drug Blocked',
            Email                  = 'metest.s12c@example.com',
            Client__c              = acct12.Id,
            Benefit__c             = ben12b.Id,
            Contact_Source__c      = 'New',
            Member_Go_Live_Date__c = System.today(),
            Drug_Removal_Date__c   = System.today().addDays(60),
            // Drug_Removal_Drug__c intentionally omitted
            Birthdate              = Date.newInstance(1980, 1, 1),
            Gender__c              = 'Female',
            MailingStreet          = '12 Main St',
            MailingCity            = 'Detroit',
            MailingState           = 'MI',
            MailingPostalCode      = '48226',
            MailingCountry         = 'United States'
        ));

        // S12d — Drug Removal: blocked because Drug_Removal_Date__c = Member_Go_Live_Date__c (equal, not greater)
        contacts.add(new Contact(
            RecordTypeId           = memberContactRecordTypeId,
            FirstName              = 'ME Test',
            LastName               = 'S12d-Drug Removal Not After GoLive Blocked',
            Email                  = 'metest.s12d@example.com',
            Client__c              = acct12.Id,
            Benefit__c             = ben12b.Id,
            Contact_Source__c      = 'New',
            Member_Go_Live_Date__c = System.today(),
            Drug_Removal_Date__c   = System.today(),
            Drug_Removal_Drug__c   = drug.Id,
            Birthdate              = Date.newInstance(1980, 1, 1),
            Gender__c              = 'Female',
            MailingStreet          = '12 Main St',
            MailingCity            = 'Detroit',
            MailingState           = 'MI',
            MailingPostalCode      = '48226',
            MailingCountry         = 'United States'
        ));

        // S13a — Exclusion: Benefit Replacement → excluded from batch query entirely
        contacts.add(new Contact(
            RecordTypeId           = memberContactRecordTypeId,
            FirstName              = 'ME Test',
            LastName               = 'S13a-Benefit Replacement Excluded',
            Email                  = 'metest.s13a@example.com',
            Client__c              = acct13.Id,
            Benefit__c             = ben13.Id,
            Contact_Source__c      = 'Benefit Replacement',
            Member_Go_Live_Date__c = System.today(),
            Birthdate              = Date.newInstance(1980, 1, 1),
            Gender__c              = 'Male',
            MailingStreet          = '13 Main St',
            MailingCity            = 'Detroit',
            MailingState           = 'MI',
            MailingPostalCode      = '48226',
            MailingCountry         = 'United States'
        ));

        // S13b — Exclusion: Contact_Source__c = New with no drug dates → excluded from batch query
        contacts.add(new Contact(
            RecordTypeId           = memberContactRecordTypeId,
            FirstName              = 'ME Test',
            LastName               = 'S13b-New No Drug Dates Excluded',
            Email                  = 'metest.s13b@example.com',
            Client__c              = acct13.Id,
            Benefit__c             = ben13.Id,
            Contact_Source__c      = 'New',
            Birthdate              = Date.newInstance(1980, 1, 1),
            Gender__c              = 'Female',
            MailingStreet          = '13 Main St',
            MailingCity            = 'Detroit',
            MailingState           = 'MI',
            MailingPostalCode      = '48226',
            MailingCountry         = 'United States'
        ));

        insert contacts;

        // ---------------------------------------------------------------------------------
        // CLIENT MEMBERS — one per contact
        // ---------------------------------------------------------------------------------
        List<Client_Member__c> clientMembers = new List<Client_Member__c>();
        for(Contact c : contacts) {
            clientMembers.add(new Client_Member__c(
                Client__c         = c.Client__c,
                Member__c         = c.Id,
                Benefit__c        = c.Benefit__c,
                Contact_Source__c = c.Contact_Source__c
            ));
        }
        insert clientMembers;

        System.debug('MemberEventBatchTestDataSetup complete.'
            + ' Accounts: '        + accounts.size()
            + ', Benefits: '       + benefits.size()
            + ', Contacts: '       + contacts.size()
            + ', Client Members: ' + clientMembers.size());
    }
}