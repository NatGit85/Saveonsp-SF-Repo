@IsTest
public class UpdateInvoiceEmailsBatchTest {
    
    @TestSetup
    static void setupTestData() {
        // Get the RecordTypeId for 'Business Contact'
        RecordType businessContactRecordType = [SELECT Id FROM RecordType WHERE SObjectType = 'Contact' AND Name = 'Client Contact' LIMIT 1];
        
        // Create test accounts
        Account account1 = new Account(Name = 'Test Account 1',Business_Type__c = 'Labor', Carrier__c = '1234');
        Account account2 = new Account(Name = 'Test Account 2',Business_Type__c = 'Labor', Carrier__c = '1234');
        insert new List<Account>{account1, account2};

        // Create test contacts
        Contact contact1 = new Contact(FirstName = 'John', LastName = 'Doe', Email = 'john.doe@example.com', AccountId = account1.Id, Gender__c = 'Male',
                           RecordTypeId = businessContactRecordType.Id);
        Contact contact2 = new Contact(FirstName = 'Jane', LastName = 'Smith', Email = 'jane.smith@example.com', AccountId = account1.Id, Gender__c = 'Male',
                           RecordTypeId = businessContactRecordType.Id);
        Contact contact3 = new Contact(FirstName = 'Mike', LastName = 'Brown', Email = 'mike.brown@example.com', AccountId = account2.Id, Gender__c = 'Male',
                           RecordTypeId = businessContactRecordType.Id);
        insert new List<Contact>{contact1, contact2, contact3};

        // Create AccountContactRelation records
        AccountContactRelation acr1 = new AccountContactRelation(AccountId = account2.Id, ContactId = contact1.Id, Roles = 'Billing POC', IsActive = true);
        AccountContactRelation acr2 = new AccountContactRelation(AccountId = account2.Id, ContactId = contact2.Id, Roles = 'Invoice POC', IsActive = true);
        AccountContactRelation acr3 = new AccountContactRelation(AccountId = account1.Id, ContactId = contact3.Id, Roles = 'Billing POC', IsActive = true);
        insert new List<AccountContactRelation>{acr1, acr2, acr3};
    }
    
    @IsTest
    static void testBatchExecution() {
        // Verify initial state
        List<Account> accounts = [SELECT Id, Invoice_Emails__c FROM Account];
        System.assertEquals(0, accounts[0].Invoice_Emails__c == null ? 0 : accounts[0].Invoice_Emails__c.length());
        System.assertEquals(0, accounts[1].Invoice_Emails__c == null ? 0 : accounts[1].Invoice_Emails__c.length());
        
        // Run the batch
        Test.startTest();
        UpdateInvoiceEmailsBatch batch = new UpdateInvoiceEmailsBatch();
        Database.executeBatch(batch, 200);
        Test.stopTest();
        
        // Verify updated accounts
        accounts = [SELECT Id, Invoice_Emails__c FROM Account];
        
        // Verify account1's email addresses
        System.assert(accounts[1].Invoice_Emails__c.contains('john.doe@example.com'));
        System.assert(accounts[1].Invoice_Emails__c.contains('jane.smith@example.com'));
        System.assertEquals(2, accounts[1].Invoice_Emails__c.split(',').size());
        
        // Verify account2's email addresses
        System.assertEquals('mike.brown@example.com', accounts[0].Invoice_Emails__c);
    }

    @IsTest
    static void testScheduledBatch() {
        // Schedule the batch
        Test.startTest();
        String cronExpression = '0 0 0 * * ?';
        System.schedule('Test Invoice Email Batch', cronExpression, new UpdateInvoiceEmailsBatch());
        Test.stopTest();
        
        // Verify the scheduled job
        List<CronTrigger> jobs = [SELECT Id, State FROM CronTrigger WHERE CronJobDetail.Name = 'Test Invoice Email Batch'];
        System.assertEquals(1, jobs.size());
        System.assertEquals('WAITING', jobs[0].State);
    }
}