@IsTest
private class PrescribedDrugBatchTest {
    @IsTest
    static void testBehavior() {
        Id acctRecordTypeId = Schema.SObjectType.Account.getRecordTypeInfosByName().get('Member Account').getRecordTypeId();
        Id contRecordTypeId = Schema.SObjectType.Contact.getRecordTypeInfosByName().get('Member').getRecordTypeId();

        Account member = new Account();

        member.Name = 'Test MemberAccount';
        member.Business_Type__c = 'Labor';
        member.Carrier__c = '1234-0923';
        member.Client_Short_Name__c = 'pqb';
        member.Prospect_Groups__c = 'This is a test.';
        member.Exception_Pharmacy__c = 'No';
        member.RecordTypeId = acctRecordTypeId;

        insert member;

        Contact con = new Contact(
                FirstName = 'Test',
                LastName = 'MemberAccount',
                MailingStreet = '234 Main St',
                MailingCity = 'Detroit',
                MailingState = 'MI',
                MailingPostalCode = '48226',
                MailingCountry = 'United States',
                Phone = String.valueOf('2482312345').left(10),
                Email = 'testMemberContact@mailinator.com',
                Registration_Completed_Date__c = System.today(),
                Create_Community_User__c = true,
                AccountId = member.Id,
                Cardholder_ID__c = 'ABC-123',
                Birthdate = Date.newInstance(2000, 01, 01),
                Tertiary_ID__c = '23423423',
                Gender__c = 'Male',
                RecordTypeId = contRecordTypeId
        );

        insert con;

        List<Drug__c> drugsList = TestDataFactory.stageDrugs(3);

        insert drugsList;

        List<Prescribed_Drug__c> presDrugsList = TestDataFactory.stagePrescribedDrugs(con.Id, drugsList, true);

        insert presDrugsList;

        Drug__c drugUpdate = [SELECT Reproductive_Drug__c FROM Drug__c WHERE Id = :drugsList[0].Id];

        drugUpdate.Reproductive_Drug__c = true;

        update drugUpdate;

        Test.startTest();

        PrescribedDrugBatchSchedulable sh1 = new PrescribedDrugBatchSchedulable();

        String sch = '0 0 2 * * ?';

        system.schedule('Test PrescribedDrugBatch', sch, sh1);

        Test.stopTest();

        Drug__c checkDrug = [SELECT Reproductive_Drug__c FROM Drug__c WHERE Id = :drugsList[0].Id];

        System.assertEquals(checkDrug.Reproductive_Drug__c, true);
    }
}