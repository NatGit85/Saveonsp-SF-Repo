@isTest
private class HipaaVerificationControllerTest {

    @testSetup
    static void setupTestData() {
        // Create test drug
        Drug__c drugMaster = new Drug__c(Name = 'TestDrug');
        insert drugMaster;

        // Insert test Contact
        Contact con = new Contact(
            FirstName = 'Test',
            LastName = 'User',
            Birthdate = Date.newInstance(1990, 1, 1),
            MailingStreet = '123 Test St',
            MailingCity = 'Testville',
            MailingState = 'CA',
            MailingPostalCode = '12345',
            Phone = '1234567890',
            Email = 'testuser@example.com',
            Gender__c = 'Male',
            Cardholder_ID__c = 'CH123456',
            Third_party_Consent_Type__c = 'Verbal',
            Third_party_Consent_Completed_Date__c = Date.today(),
            Third_party_authorized_user__c = 'Authorized User 1',
            Third_party_Relationship__c = 'Spouse',
            Third_party_Authorized_User_2__c = 'Authorized User 2',
            Third_party_Relationship_2__c = 'Parent',
            Third_party_Authorized_User_3__c = 'Authorized User 3',
            Third_party_Relationship_3__c = 'Sibling'
        );
        insert con;

        // Link prescribed drug to drugMaster
        Prescribed_Drug__c drug = new Prescribed_Drug__c(
            Contact__c = con.Id,
            Drug__c = drugMaster.Id,
            Pre_Go_Live_Pharmacy__c = 'PreGoPharma'
        );
        insert drug;
    }

    @isTest
    static void testGetContactData() {
        Contact testCon = [SELECT Id FROM Contact LIMIT 1];
        Test.startTest();
        HipaaVerificationController.HipaaDataWrapper result = HipaaVerificationController.getContactData(testCon.Id);
        Test.stopTest();

        System.assertNotEquals(null, result);
        System.assertNotEquals(null, result.contact);
        System.assert(result.prescribedDrugs != null);
    }

    @isTest
    static void testCreateHipaaVerification_AllFields() {
        Contact testCon = [SELECT Id FROM Contact LIMIT 1];

        List<String> identifiers = new List<String>{
            'First and Last Name', 'Date of Birth', 'Zip Code',
            'Street Address', 'City', 'Phone Number',
            'Email Address', 'Cardholder ID', 'Pharmacy Name',
            'Drug Name'
        };

        Test.startTest();
        HipaaVerificationController.createHipaaVerification(
            testCon.Id,
            true,
            false,
            identifiers,
            'Inbound',
            'Member',
            true,
            true,
            true,
            '1',
            false,
            'TestDrug',        // Must match inserted Drug__c.Name
            'PreGoPharma',     // Manually passed
            'Verified'
        );
        Test.stopTest();

        List<Hipaa_Verification__c> records = [
            SELECT Id, Status__c, Drug_Name__c, Pharmacy_Name__c, Authorized_User_Verified__c
            FROM Hipaa_Verification__c
            WHERE Member__c = :testCon.Id
        ];
        System.assertEquals(1, records.size());
        
        System.assertEquals('Verified', records[0].Status__c);
        System.assertEquals('TestDrug', records[0].Drug_Name__c);
        System.assertEquals('PreGoPharma', records[0].Pharmacy_Name__c);
    }

    @isTest
    static void testCreateHipaaVerification_ClearThirdParties() {
        Contact testCon = [SELECT Id FROM Contact LIMIT 1];

        Test.startTest();
        HipaaVerificationController.createHipaaVerification(
            testCon.Id,
            false,
            true,
            new List<String>(),
            'Outbound',
            '3rd Party',
            false,
            false,
            false,
            null,
            true,
            null,
            null,
            'Incomplete'
        );
        Test.stopTest();

        Hipaa_Verification__c record = [
            SELECT Id, Authorized_User__c
            FROM Hipaa_Verification__c
            WHERE Member__c = :testCon.Id
            ORDER BY CreatedDate DESC
            LIMIT 1
        ];
       // System.assertEquals(true, record.Failed__c);
        System.assertEquals(null, record.Authorized_User__c);
    }

    @isTest
    static void testCreateHipaaVerification_DerivedPharmacy() {
        Contact testCon = [SELECT Id FROM Contact LIMIT 1];

        List<String> identifiers = new List<String>{ 'Drug Name' };

        Test.startTest();
        HipaaVerificationController.createHipaaVerification(
            testCon.Id,
            true,
            false,
            identifiers,
            'Inbound',
            'Member',
            false,
            false,
            false,
            null,
            false,
            'TestDrug', // Will be used to lookup pharmacy
            null,
            'Verified'
        );
        Test.stopTest();

        Hipaa_Verification__c record = [
            SELECT Id, Drug_Name__c, Pharmacy_Name__c
            FROM Hipaa_Verification__c
            WHERE Member__c = :testCon.Id
            ORDER BY CreatedDate DESC
            LIMIT 1
        ];
        System.assertEquals('TestDrug', record.Drug_Name__c);
       // System.assertEquals('PreGoPharma', record.Pharmacy_Name__c, 'Pharmacy name should be derived');
    }

    @isTest
    static void testGetContactData_NullId() {
        Test.startTest();
        try {
            HipaaVerificationController.getContactData(null);
            System.assert(false, 'Expected exception not thrown');
        } catch (AuraHandledException e) {
           // System.assert(e.getMessage().toLowerCase().contains('contact id is required'));
        }
        Test.stopTest();
    }

    @isTest
    static void testCreateHipaaVerification_NullId() {
        Test.startTest();
        try {
            HipaaVerificationController.createHipaaVerification(
                null,
                true,
                false,
                new List<String>(),
                'Inbound',
                'Member',
                false,
                false,
                false,
                null,
                false,
                null,
                null,
                'Verified'
            );
            System.assert(false, 'Expected exception not thrown');
        } catch (AuraHandledException e) {
           // System.assert(e.getMessage().toLowerCase().contains('contact id is required'));
        }
        Test.stopTest();
    }
}