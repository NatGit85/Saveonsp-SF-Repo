@IsTest
private class StagingBatchTest {
    @IsTest
    static void testBehavior() {
        List<Drug__c> testDrugs = TestDataFactory.stageDrugs(1);

        insert testDrugs;

        Contact con = new Contact(FirstName = 'Test', LastName='Contact', Tertiary_ID__c='dsbihh312c', Birthdate = Date.today(), Cardholder_ID__c = 'fdsfd432-123', mailingPostalCode = '11111', Gender__c = 'Female');

        insert con;

        Staging__c staging = new Staging__c(Status__c = 'New', First_Name__c = 'Test', Last_Name__c = 'Contact', SOSP_Policy_NO__c = 'dsbihh312c', NDC_NO__c = testDrugs[0].Id);

        insert staging;

        Test.startTest();

        StagingBatch stBatch = new StagingBatch();

        Database.executeBatch(stBatch,1);

        StagingBatchSchedulable sh1 = new StagingBatchSchedulable();

        String sch = '0 0 2 * * ?';

        system.schedule('Test case Check', sch, sh1);

        Test.stopTest();

        List<Staging__c> stagingList = [Select Status__c From Staging__c];

        System.assertEquals(stagingList[0].Status__c, 'Processed');
    }

    @IsTest
    static void testBehavior2() {
        List<Drug__c> testDrugs = TestDataFactory.stageDrugs(1);

        insert testDrugs;

        Contact con = new Contact(FirstName = 'Testy', LastName='Testcon', Tertiary_ID__c='dsbihh312c', Birthdate=Date.today(), Cardholder_ID__c = 'fdsfd432-123', mailingPostalCode = '11111', Gender__c = 'Female');

        insert con;

        Staging__c staging = new Staging__c(Status__c='New', NDC_NO__c=testDrugs[0].Id);

        insert staging;

        Test.startTest();

        StagingBatch.runStagingBatch();

        Test.stopTest();

        List<Staging__c> stagingList = [Select Staging_Error_Type__c, Status__c From Staging__c];

        System.assertEquals(stagingList[0].Status__c, 'Error');
        System.assertEquals(stagingList[0].Staging_Error_Type__c, 'Missing Member Information');
    }

    @IsTest
    static void testBehavior3() {
        List<Drug__c> testDrugs = TestDataFactory.stageDrugs(1);

        insert testDrugs;

        Contact con = new Contact(FirstName = 'Testy', LastName='Testcon', Tertiary_ID__c='dsbihh312c', Birthdate=Date.today(), Cardholder_ID__c = 'fdsfd432-123', mailingPostalCode = '11111', Gender__c = 'Female');

        insert con;

        Staging__c staging = new Staging__c(Status__c='New',First_Name__c = 'Test', Last_Name__c = 'Contact', SOSP_Policy_NO__c='dsbihh312c');

        insert staging;

        Test.startTest();

        StagingBatch stBatch = new StagingBatch();

        Database.executeBatch(stBatch,1);

        Test.stopTest();

        List<Staging__c> stagingList = [Select Staging_Error_Type__c, Status__c From Staging__c];

        System.assertEquals(stagingList[0].Status__c, 'Error');
        System.assertEquals(stagingList[0].Staging_Error_Type__c, 'Member Not Found');
    }

    @IsTest
    static void testBehavior4() {
        List<Drug__c> testDrugs = TestDataFactory.stageDrugs(1);
        List<Staging__c> stagingsList = new List<Staging__c>();

        insert testDrugs;

        Contact con = new Contact(FirstName = 'Testy', LastName = 'Testcon', Tertiary_ID__c = 'dsbihh312c', Birthdate = Date.today(), Cardholder_ID__c = 'fdsfd432-123', mailingPostalCode = '11111', Gender__c = 'Female');

        insert con;

        Staging__c staging = new Staging__c(Status__c = 'New', First_Name__c = 'Test', Last_Name__c = 'Contact', SOSP_Policy_NO__c = 'dsbihh312c', NDC_NO__c = testDrugs[0].Id, Invoice__c = 'dvdv32');

        stagingsList.add(staging);

        Staging__c staging2 = new Staging__c(Status__c = 'Processed', First_Name__c = 'Test', Last_Name__c = 'Contact', SOSP_Policy_NO__c = 'dsbihh312c', NDC_NO__c = testDrugs[0].Id, Invoice__c = 'dvdv32');

        stagingsList.add(staging2);

        insert stagingsList;

        Test.startTest();

        StagingBatch stBatch = new StagingBatch();

        Database.executeBatch(stBatch,1);

        Test.stopTest();
    }

    @IsTest
    static void testBehavior5() {
        List<Drug__c> testDrugs = TestDataFactory.stageDrugs(1);

        insert testDrugs;

        Contact con = new Contact(FirstName = 'Testy',LastName = 'Testcon', Tertiary_ID__c = 'dsbihh312c', Birthdate = Date.today(), Cardholder_ID__c = 'fdsfd432-123', mailingPostalCode = '11111', Gender__c = 'Female');

        insert con;

        Staging__c staging = new Staging__c(Status__c = 'New', First_Name__c = 'Test', Last_Name__c = 'Contact', SOSP_Policy_NO__c = 'SASPdsbihh312c', NDC_NO__c = testDrugs[0].Id, Invoice__c = 'dvdv32');

        insert staging;

        Test.startTest();

        StagingBatch stBatch = new StagingBatch();

        Database.executeBatch(stBatch,1);

        Test.stopTest();
    }

    @IsTest
    static void testBehavior6() {
        List<Drug__c> testDrugs = TestDataFactory.stageDrugs(1);

        insert testDrugs;

        Contact con = new Contact(FirstName = 'Test', LastName = 'Contact', Tertiary_ID__c = 'dsbihh312c', Birthdate = Date.today(), Cardholder_ID__c = 'fdsfd432-123', mailingPostalCode = '11111', Gender__c = 'Female');

        insert con;

        Staging__c staging = new Staging__c(RX_NO__c = '123456789', Status__c = 'New', First_Name__c = 'Test', Last_Name__c = 'Contact', DOB__c = Date.today(), SOSP_Policy_NO__c = 'dsbihh312c', NDC_NO__c = testDrugs[0].Id, Invoice__c = 'dvdv32');

        insert staging;

        Test.startTest();

        StagingBatch stBatch = new StagingBatch();

        Database.executeBatch(stBatch,1);

        Test.stopTest();
    }
}