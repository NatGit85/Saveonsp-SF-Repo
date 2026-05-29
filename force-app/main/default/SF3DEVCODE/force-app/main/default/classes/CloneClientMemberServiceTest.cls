/*===============================================================================
 * CloneClientMemberServiceTest
 *===============================================================================
 * Purpose:
 *   Unit test coverage for CloneClientMemberService. Validates that the
 *   invocable method correctly end-dates the existing CM, creates the new CM
 *   with the correct field values, enforces Active__c based on date ranges,
 *   defaults End_Date__c to the custom label value when not supplied, and
 *   surfaces errors cleanly when the trigger rejects invalid data.
 *
 * SFT-XXXX - Clone Client Member Screen Flow fix:
 *   - Initial test class creation alongside CloneClientMemberService
 *
 * Dependencies:
 *   - CloneClientMemberService
 *   - ClientMemberTriggerHandler  (overlap and active validation)
 *   - Custom Label: Default_Client_Member_End_Date
 *===============================================================================
 */
@isTest
private class CloneClientMemberServiceTest {

    // ── Test data constants ────────────────────────────────────────────────
    private static final Date TODAY        = Date.today();
    private static final Date FUTURE_START = TODAY.addDays(30);
    private static final Date PAST_START   = TODAY.addDays(-60);
    private static final Date DEFAULT_END  = Date.valueOf(Label.Default_Client_Member_End_Date);

    // ── Setup ──────────────────────────────────────────────────────────────

    /**
     * Creates the minimum records needed for each test:
     *   - 1 Account (Client)
     *   - 1 Contact (Member)
     *   - 1 Benefit
     *   - 1 existing active Client_Member__c
     *
     * Returns the existing CM so tests can reference its Id.
     */
    private static Client_Member__c setupBaseData() {
        // Account
        Account client = new Account(Name = 'Test Client', Business_Type__c = 'Labor', Carrier__c = '1234');
        insert client;

        // Contact — RecordType must be 'Member'; AccountId is managed outside this class
        Id memberRecordTypeId = Schema.SObjectType.Contact.getRecordTypeInfosByName()
            .get('Member').getRecordTypeId();
        Contact member = new Contact(
            FirstName    = 'Test',
            LastName     = 'Member',
            Gender__c    = 'Male',
            MailingPostalCode = '48348',
            Birthdate = Date.today().addYears(-20),
            RecordTypeId = memberRecordTypeId
        );
        insert member;

        // Benefit
        Benefit__c benefit = new Benefit__c(
            Name               = 'Test Benefit',
            Service_Offering__c = 'Standard SaveOnSP',
            Service_Offering_Start_Date__c = Date.today().addYears(-1),
            Client_Account__c  = client.Id
        );
        insert benefit;

        // Existing active CM — starts in the past, ends at default evergreen date
        Client_Member__c existingCM = new Client_Member__c(
            Member__c         = member.Id,
            Client__c         = client.Id,
            Benefit__c        = benefit.Id,
            Contact_Source__c = 'New',
            Cardholder_ID__c  = 'CARD-001',
            Tertiary_ID__c    = 'TERT-001',
            Start_Date__c     = PAST_START,
            End_Date__c       = DEFAULT_END,
            Active__c         = true
        );
        insert existingCM;

        return existingCM;
    }

    private static CloneClientMemberService.CloneRequest buildRequest(
        Client_Member__c existingCM,
        Date newStartDate,
        Date newEndDate,
        String contactSource,
        String tertiaryId,
        String cardholderId
    ) {
        // Query for a second benefit to use on the new CM
        Benefit__c newBenefit = [SELECT Id FROM Benefit__c LIMIT 1];

        Account client = [SELECT Id FROM Account LIMIT 1];

        CloneClientMemberService.CloneRequest req = new CloneClientMemberService.CloneRequest();
        req.existingCMId  = existingCM.Id;
        req.newStartDate  = newStartDate;
        req.newEndDate    = newEndDate;
        req.newClientId   = client.Id;
        req.newBenefitId  = newBenefit.Id;
        req.contactSource = (contactSource != null) ? contactSource : 'New';
        req.tertiaryId    = tertiaryId;
        req.cardholderId  = cardholderId;
        return req;
    }

    // ══════════════════════════════════════════════════════════════════════
    // TC-01: Same-day clone — new CM starts today
    // ══════════════════════════════════════════════════════════════════════
    @isTest
    static void testSameDayClone() {
        Client_Member__c existingCM = setupBaseData();

        CloneClientMemberService.CloneRequest req = buildRequest(
            existingCM, TODAY, null, 'Migrating', 'TERT-002', 'CARD-002'
        );

        Test.startTest();
        List<CloneClientMemberService.CloneResult> results =
            CloneClientMemberService.cloneClientMember(
                new List<CloneClientMemberService.CloneRequest>{ req }
            );
        Test.stopTest();

        // Result assertions
        System.assertEquals(1, results.size(), 'Should return one result');
        System.assertEquals(true, results[0].isSuccess, 'Should succeed');
        System.assertNotEquals(null, results[0].newCMId, 'New CM Id should be populated');
        System.assertEquals(null, results[0].errorMessage, 'No error message expected');

        // Old CM assertions
        Client_Member__c updatedOld = [
            SELECT Id, End_Date__c, Active__c, Start_Date__c
            FROM Client_Member__c
            WHERE Id = :existingCM.Id
        ];
        System.assertEquals(TODAY.addDays(-1), updatedOld.End_Date__c,
            'Old CM End_Date__c should be newStartDate - 1');
        // TODAY >= PAST_START and TODAY <= TODAY-1 is false, so Active__c = false
        System.assertEquals(false, updatedOld.Active__c,
            'Old CM should be inactive — today is past its revised end date');

        // New CM assertions
        Client_Member__c newCM = [
            SELECT Id, Start_Date__c, End_Date__c, Active__c,
                   Contact_Source__c, Tertiary_ID__c, Cardholder_ID__c, Member__c
            FROM Client_Member__c
            WHERE Id = :results[0].newCMId
        ];
        System.assertEquals(TODAY,        newCM.Start_Date__c,     'New CM start date');
        System.assertEquals(DEFAULT_END,  newCM.End_Date__c,       'New CM end date should default to label');
        System.assertEquals(true,         newCM.Active__c,         'New CM should be active — starts today');
        System.assertEquals('Migrating',  newCM.Contact_Source__c, 'Contact source');
        System.assertEquals('TERT-002',   newCM.Tertiary_ID__c,    'Tertiary ID');
        System.assertEquals('CARD-002',   newCM.Cardholder_ID__c,  'Cardholder ID');
        System.assertEquals(existingCM.Member__c, newCM.Member__c, 'Member should carry over');
    }

    // ══════════════════════════════════════════════════════════════════════
    // TC-02: Future-dated clone — new CM starts 30 days from now
    // ══════════════════════════════════════════════════════════════════════
    @isTest
    static void testFutureDatedClone() {
        Client_Member__c existingCM = setupBaseData();

        CloneClientMemberService.CloneRequest req = buildRequest(
            existingCM, FUTURE_START, null, 'New', 'TERT-003', 'CARD-003'
        );

        Test.startTest();
        List<CloneClientMemberService.CloneResult> results =
            CloneClientMemberService.cloneClientMember(
                new List<CloneClientMemberService.CloneRequest>{ req }
            );
        Test.stopTest();

        System.assertEquals(true, results[0].isSuccess, 'Should succeed');

        // Old CM — today is still within its revised range (PAST_START to FUTURE_START-1)
        Client_Member__c updatedOld = [
            SELECT End_Date__c, Active__c
            FROM Client_Member__c
            WHERE Id = :existingCM.Id
        ];
        System.assertEquals(FUTURE_START.addDays(-1), updatedOld.End_Date__c,
            'Old CM end date should be FUTURE_START - 1');
        System.assertEquals(true, updatedOld.Active__c,
            'Old CM should still be active — today is within its revised range');

        // New CM — starts in the future so not yet active
        Client_Member__c newCM = [
            SELECT Start_Date__c, End_Date__c, Active__c
            FROM Client_Member__c
            WHERE Id = :results[0].newCMId
        ];
        System.assertEquals(FUTURE_START, newCM.Start_Date__c, 'New CM start date');
        System.assertEquals(DEFAULT_END,  newCM.End_Date__c,   'New CM end date defaults to label');
        System.assertEquals(false,        newCM.Active__c,     'New CM should be inactive — starts in future');
    }

    // ══════════════════════════════════════════════════════════════════════
    // TC-03: End date explicitly supplied by Flow
    // ══════════════════════════════════════════════════════════════════════
    @isTest
    static void testExplicitEndDate() {
        Client_Member__c existingCM = setupBaseData();
        Date explicitEnd = TODAY.addDays(180);

        CloneClientMemberService.CloneRequest req = buildRequest(
            existingCM, TODAY, explicitEnd, 'New', null, null
        );

        Test.startTest();
        List<CloneClientMemberService.CloneResult> results =
            CloneClientMemberService.cloneClientMember(
                new List<CloneClientMemberService.CloneRequest>{ req }
            );
        Test.stopTest();

        System.assertEquals(true, results[0].isSuccess, 'Should succeed');

        Client_Member__c newCM = [
            SELECT End_Date__c
            FROM Client_Member__c
            WHERE Id = :results[0].newCMId
        ];
        System.assertEquals(explicitEnd, newCM.End_Date__c,
            'New CM End_Date__c should use the explicitly supplied value, not the label default');
    }

    // ══════════════════════════════════════════════════════════════════════
    // TC-04: End date null — defaults to custom label value
    // ══════════════════════════════════════════════════════════════════════
    @isTest
    static void testEndDateDefaultsToLabel() {
        Client_Member__c existingCM = setupBaseData();

        CloneClientMemberService.CloneRequest req = buildRequest(
            existingCM, TODAY, null, 'New', null, null
        );

        Test.startTest();
        List<CloneClientMemberService.CloneResult> results =
            CloneClientMemberService.cloneClientMember(
                new List<CloneClientMemberService.CloneRequest>{ req }
            );
        Test.stopTest();

        System.assertEquals(true, results[0].isSuccess, 'Should succeed');

        Client_Member__c newCM = [
            SELECT End_Date__c
            FROM Client_Member__c
            WHERE Id = :results[0].newCMId
        ];
        System.assertEquals(DEFAULT_END, newCM.End_Date__c,
            'New CM End_Date__c should default to Default_Client_Member_End_Date label');
    }

    // ══════════════════════════════════════════════════════════════════════
    // TC-05: Optional fields null — no null pointer errors
    // ══════════════════════════════════════════════════════════════════════
    @isTest
    static void testOptionalFieldsNull() {
        Client_Member__c existingCM = setupBaseData();

        CloneClientMemberService.CloneRequest req = buildRequest(
            existingCM, TODAY, null, null, null, null
        );

        Test.startTest();
        List<CloneClientMemberService.CloneResult> results =
            CloneClientMemberService.cloneClientMember(
                new List<CloneClientMemberService.CloneRequest>{ req }
            );
        Test.stopTest();

        System.assertEquals(true, results[0].isSuccess, 'Should succeed with all optional fields null');

        Client_Member__c newCM = [
            SELECT Contact_Source__c, Tertiary_ID__c, Cardholder_ID__c
            FROM Client_Member__c
            WHERE Id = :results[0].newCMId
        ];
        System.assertEquals('New', newCM.Contact_Source__c, 'Contact source should be new');
        System.assertEquals(null, newCM.Tertiary_ID__c,    'Tertiary ID should be null');
        System.assertEquals(null, newCM.Cardholder_ID__c,  'Cardholder ID should be null');
    }

    // ══════════════════════════════════════════════════════════════════════
    // TC-06: Member__c carries over from old CM to new CM
    // ══════════════════════════════════════════════════════════════════════
    @isTest
    static void testMemberCarriesOver() {
        Client_Member__c existingCM = setupBaseData();

        CloneClientMemberService.CloneRequest req = buildRequest(
            existingCM, TODAY, null, 'New', null, null
        );

        Test.startTest();
        List<CloneClientMemberService.CloneResult> results =
            CloneClientMemberService.cloneClientMember(
                new List<CloneClientMemberService.CloneRequest>{ req }
            );
        Test.stopTest();

        System.assertEquals(true, results[0].isSuccess, 'Should succeed');

        Client_Member__c newCM = [
            SELECT Member__c
            FROM Client_Member__c
            WHERE Id = :results[0].newCMId
        ];
        System.assertEquals(existingCM.Member__c, newCM.Member__c,
            'New CM Member__c should match the old CM Member__c');
    }

    // ══════════════════════════════════════════════════════════════════════
    // TC-07: Trigger blocks overlapping insert — error surfaces cleanly
    // ══════════════════════════════════════════════════════════════════════
    @isTest
    static void testTriggerBlocksOverlap() {
        Client_Member__c existingCM = setupBaseData();

        // Insert a second CM for the same member that will overlap the new CM
        // we're about to try to create (starts today, ends at default evergreen)
        Client_Member__c conflictCM = new Client_Member__c(
            Member__c         = existingCM.Member__c,
            Client__c         = existingCM.Client__c,
            Benefit__c        = existingCM.Benefit__c,
            Contact_Source__c = 'New',
            Start_Date__c     = TODAY.addDays(15),
            End_Date__c       = TODAY.addDays(90),
            Active__c         = false
        );

        // Bypass trigger to insert the conflicting record directly so we can
        // test that the service's insert (without bypass) is blocked correctly
        ClientMemberTriggerHandler.bypassTrigger = true;
        insert conflictCM;
        ClientMemberTriggerHandler.bypassTrigger = false;

        // Now attempt a clone with newStartDate = today — new CM will span
        // TODAY to DEFAULT_END, which overlaps conflictCM (TODAY+15 to TODAY+90)
        CloneClientMemberService.CloneRequest req = buildRequest(
            existingCM, TODAY, null, 'New', null, null
        );

        Test.startTest();
        List<CloneClientMemberService.CloneResult> results =
            CloneClientMemberService.cloneClientMember(
                new List<CloneClientMemberService.CloneRequest>{ req }
            );
        Test.stopTest();

        System.assertEquals(false, results[0].isSuccess,
            'Should fail — trigger should block the overlapping insert');
        System.assertNotEquals(null, results[0].errorMessage,
            'Error message should be populated');
        System.assertEquals(null, results[0].newCMId,
            'New CM Id should be null on failure');
    }

    // ══════════════════════════════════════════════════════════════════════
    // TC-08: Date boundary — old CM end date is exactly newStartDate - 1
    // ══════════════════════════════════════════════════════════════════════
    @isTest
    static void testDateBoundaryContiguous() {
        Client_Member__c existingCM = setupBaseData();
        Date newStart = TODAY.addDays(10);

        CloneClientMemberService.CloneRequest req = buildRequest(
            existingCM, newStart, null, 'New', null, null
        );

        Test.startTest();
        List<CloneClientMemberService.CloneResult> results =
            CloneClientMemberService.cloneClientMember(
                new List<CloneClientMemberService.CloneRequest>{ req }
            );
        Test.stopTest();

        System.assertEquals(true, results[0].isSuccess, 'Should succeed');

        Client_Member__c updatedOld = [SELECT End_Date__c FROM Client_Member__c WHERE Id = :existingCM.Id];
        Client_Member__c newCM      = [SELECT Start_Date__c FROM Client_Member__c WHERE Id = :results[0].newCMId];

        System.assertEquals(newStart.addDays(-1), updatedOld.End_Date__c,
            'Old CM end date should be exactly one day before new CM start date');
        System.assertEquals(newStart, newCM.Start_Date__c,
            'New CM start date should match the requested start date');
        System.assertEquals(1, updatedOld.End_Date__c.daysBetween(newCM.Start_Date__c),
            'There should be exactly one day between old CM end and new CM start — no gap, no overlap');
    }

    // ══════════════════════════════════════════════════════════════════════
    // TC-09: Correct number of CM records after clone
    // ══════════════════════════════════════════════════════════════════════
    @isTest
    static void testCorrectCMCountAfterClone() {
        Client_Member__c existingCM = setupBaseData();
        Id memberId = existingCM.Member__c;

        Integer countBefore = [
            SELECT COUNT()
            FROM Client_Member__c
            WHERE Member__c = :memberId
        ];

        CloneClientMemberService.CloneRequest req = buildRequest(
            existingCM, TODAY, null, 'New', null, null
        );

        Test.startTest();
        CloneClientMemberService.cloneClientMember(
            new List<CloneClientMemberService.CloneRequest>{ req }
        );
        Test.stopTest();

        Integer countAfter = [
            SELECT COUNT()
            FROM Client_Member__c
            WHERE Member__c = :memberId
        ];

        System.assertEquals(countBefore + 1, countAfter,
            'Exactly one new CM should be created — no extra records');
    }
}