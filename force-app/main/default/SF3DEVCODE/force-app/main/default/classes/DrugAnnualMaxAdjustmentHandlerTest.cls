@IsTest
private class DrugAnnualMaxAdjustmentHandlerTest {
    @IsTest
    static void testBehavior() {
        List<Drug__c> testDrugsUpdate = TestDataFactory.stageDrugs(1);

        insert testDrugsUpdate;

        List<Drug_Annual_Max_Adjustment__c> damasList = TestDataFactory.stageDrugAnnualMaxAdjustments(4, testDrugsUpdate[0].Id, 5000, System.today());

        Drug_Annual_Max_Adjustment__c lastYearsDAMA1 = damasList[0];

        lastYearsDAMA1.Effective_Date__c = System.today().addYears(-1);
        lastYearsDAMA1.Current_Annual_Max__c = 3000;
        lastYearsDAMA1.Category__c = 'Annual Limit, January 1st Reset';
        lastYearsDAMA1.Comments__c = 'Comments from last year.';

        Drug_Annual_Max_Adjustment__c lastYearsDAMA2 = damasList[1];

        lastYearsDAMA2.Effective_Date__c = System.today().addYears(-1);
        lastYearsDAMA2.Current_Annual_Max__c = 3000;
        lastYearsDAMA2.Category__c = 'Annual Limit, January 1st Reset';
        lastYearsDAMA2.Comments__c = 'Comments from last year.';

        insert damasList;

        update damasList;

        Test.startTest();

        DrugAnnualMaxAdjustmentBatchSchedulable sh1 = new DrugAnnualMaxAdjustmentBatchSchedulable();

        String sch = '0 0 2 * * ?';

        System.schedule('Test Case Check', sch, sh1);

        Test.stopTest();

        Drug__c checkDrug = [SELECT Current_Year_Adjusted_Annual_Max__c, Current_Year_Category__c, Current_Year_Comment__c, Prior_Year_Adjusted_Annual_Max__c, Prior_Year_Category__c, Prior_Year_Comment__c
                                FROM Drug__c
                                WHERE Id = :testDrugsUpdate[0].Id];

        System.assertEquals(checkDrug.Current_Year_Adjusted_Annual_Max__c, 5000);
        System.assertEquals(checkDrug.Current_Year_Category__c, 'Annual Limit, January 1st Reset');
        System.assertEquals(checkDrug.Current_Year_Comment__c, 'Test comments.');
        System.assertEquals(checkDrug.Prior_Year_Adjusted_Annual_Max__c, 3000);
        System.assertEquals(checkDrug.Prior_Year_Category__c, 'Annual Limit, January 1st Reset');
        System.assertEquals(checkDrug.Prior_Year_Comment__c, 'Comments from last year.');
    }
}