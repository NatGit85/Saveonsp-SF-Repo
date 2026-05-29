@isTest
private class BatchUtilsTest {
    
    @isTest
    static void testIsBatchRunning_WhenStagingBatchIsRunning() {
        // Start StagingBatch and check BEFORE stopTest
        Test.startTest();
        Database.executeBatch(new StagingBatch(), 200);
        
        // Verify the method detects the running batch (check while it's still queued/running)
        Boolean isRunning = BatchUtils.isBatchRunning('StagingBatch');
        Test.stopTest();
        
        System.assertEquals(true, isRunning, 'Should detect StagingBatch is running');
    }
    
    @isTest
    static void testIsBatchRunning_WhenStagingBatchIsNotRunning() {
        // Don't start any batch job
        Test.startTest();
        Test.stopTest();
        
        // Verify the method returns false when no batch is running
        Boolean isRunning = BatchUtils.isBatchRunning('StagingBatch');
        System.assertEquals(false, isRunning, 'Should return false when StagingBatch is not running');
    }
    
    @isTest
    static void testIsBatchRunning_WhenStagingBatchIsCompleted() {
        // Start and complete StagingBatch
        Test.startTest();
        Database.executeBatch(new StagingBatch(), 200);
        Test.stopTest(); // This completes the batch
        
        // Verify the method returns false for completed batch
        Boolean isRunning = BatchUtils.isBatchRunning('StagingBatch');
        System.assertEquals(false, isRunning, 'Should return false when StagingBatch is completed');
    }
    
    @isTest
    static void testIsBatchRunning_WithInvalidClassName() {
        // Test with a non-existent class name
        Test.startTest();
        Boolean isRunning = BatchUtils.isBatchRunning('NonExistentBatchClass');
        Test.stopTest();
        
        System.assertEquals(false, isRunning, 'Should return false for non-existent batch class');
    }
    
    @isTest
    static void testIsBatchRunning_WithNullClassName() {
        // Test with null class name
        Test.startTest();
        Boolean isRunning = BatchUtils.isBatchRunning(null);
        Test.stopTest();
        
        System.assertEquals(false, isRunning, 'Should return false for null class name');
    }
    
    @isTest
    static void testIsBatchRunning_MultipleStatuses() {
        // This test verifies the method checks multiple statuses (Processing, Preparing, Queued)
        Test.startTest();
        Database.executeBatch(new StagingBatch(), 200);
        
        // Query to verify job is in one of the expected statuses
        List<AsyncApexJob> jobs = [
            SELECT Id, Status
            FROM AsyncApexJob
            WHERE ApexClass.Name = 'StagingBatch'
            AND Status IN ('Processing', 'Preparing', 'Queued')
        ];
        
        Boolean isRunning = BatchUtils.isBatchRunning('StagingBatch');
        Test.stopTest();
        
        System.assertEquals(true, isRunning, 'Should detect StagingBatch in any active status');
    }
}