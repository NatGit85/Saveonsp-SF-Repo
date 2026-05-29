@IsTest
private class DeactivateMembersTest {
    @IsTest
    static void testBehavior() {
        List<Account> accountsList = new List<Account>();
        List<Benefit__c> benefitsList = new List<Benefit__c>();
        List<Client_Member__c> clientMembersList = new List<Client_Member__c>();
        List<Id> acctIds = new List<Id>();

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

        accountsList.add(memberAcct);

        Account clientAcct = new Account(
                Name = 'Test Client Account',
                Type = 'Client',
                RecordTypeId = clientAcctRecordTypeId,
                Client_Status__c = 'Active',
                Business_Type__c = 'Labor',
                Carrier__c = '123321'
        );

        accountsList.add(clientAcct);

        insert accountsList;

        acctIds.add(memberAcct.Id);
        acctIds.add(clientAcct.Id);

        Benefit__c benefit1 = new Benefit__c(
                Name = 'Test Client Account 1-Standard SaveOnSP',
                Client_Account__c = clientAcct.Id,
                Benefit_Status__c = 'Active',
                Service_Offering__c = 'Standard SaveOnSP',
                Service_Offering_Start_Date__c = System.today(),
                Service_Offering_End_Date__c = System.today().addYears(1)
        );

        benefitsList.add(benefit1);

        Benefit__c benefit2 = new Benefit__c(
                Name = 'Test MemberAccount',
                Client_Account__c = memberAcct.Id,
                Benefit_Status__c = 'Active',
                Service_Offering__c = 'Standard SaveOnSP',
                Service_Offering_Start_Date__c = System.today(),
                Service_Offering_End_Date__c = System.today().addYears(1)
        );

        benefitsList.add(benefit2);

        insert benefitsList;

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
                Phone = String.valueOf('2482312345').left(10),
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

        Client_Member__c cm = new Client_Member__c(
                Client__c = clientAcct.Id,
                Member__c = cont.Id,
                Start_Date__c = System.today().addMonths(-2),
                End_Date__c = System.today().addMonths(-1),
                Active__c = true,
                Tertiary_ID__c = '0123456789',
                Cardholder_ID__c = '1098D76-001',
                Benefit__c = benefit1.Id,
                Contact_Source__c = 'New'
        );

        clientMembersList.add(cm);

        Client_Member__c cm2 = new Client_Member__c(
                Client__c = clientAcct.Id,
                Member__c = cont.Id,
                Start_Date__c = System.today().addMonths(1),
                End_Date__c = System.today().addMonths(2),
                Active__c = false,
                Tertiary_ID__c = '0123456789',
                Cardholder_ID__c = '1098D76-001',
                Benefit__c = benefit1.Id,
                Contact_Source__c = 'New'
        );

        clientMembersList.add(cm2);

        // Insert the first active Client Member alone to commit it
        insert cm;

        // To avoid any chance of two active CMs for same Member, explicitly deactivate the first before inserting the second
        cm.Active__c = false;
        update cm;

        // Ensure the second Client Member is inactive before inserting it
        cm2.Active__c = false;
        insert cm2;

        AccountContactRelation acr = new AccountContactRelation(
                IsActive = true, AccountId = clientAcct.Id, ContactId = cont.Id
        );

        insert acr;

        Drug__c drug = new Drug__c(
                Name = 'Test Drug'
        );

        insert drug;

        Prescribed_Drug__c pd = new Prescribed_Drug__c(
                Contact__c = cont.Id,
                Drug__c = drug.Id,
                Enrollment_Status__c = 'Enrolled'
        );

        insert pd;

        // Ensure client member records are inactive to avoid custom validation during batch updates
        cm.Active__c = false;
        update cm;
        cm2.Active__c = false;
        update cm2;

        DeactivateMembers.deactivateMember(acctIds);
        
        DeactivateMembers.getAccountDetails(clientAcct.Id);

        Test.startTest();

        DeactivateMembersPrescribedDrugsBatch dmpdBatch = new DeactivateMembersPrescribedDrugsBatch();

        Database.executeBatch(dmpdBatch, 1);

        Test.stopTest();

        Contact checkContact = [SELECT Patient_Status__c FROM Contact WHERE Id = :cont.Id];

        System.assertEquals(checkContact.Patient_Status__c, 'Excluded');

        Prescribed_Drug__c checkPrescribedDrug = [SELECT Enrollment_Status__c FROM Prescribed_Drug__c WHERE Id = :pd.Id];

        System.assertEquals(checkPrescribedDrug.Enrollment_Status__c, 'Not Eligible');
    }
}