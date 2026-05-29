/***************************************************************************************
* Name: TypeAheadSearchController_Test
* Created by SevenPoints Consulting 05/17/2021
----------------------------------------------------------------------------------------
* Purpose/Methods:
* This is the test class for the controller of the TypeAheadSearch component
----------------------------------------------------------------------------------------
* History:
*   VERSION        DEVELOPER NAME           DATE            DETAIL/FEATURES
    1.0            SevenPoints Consulting   05/17/2021      Initial creation
****************************************************************************************/
@isTest
public without sharing class TypeAheadSearchController_Test {
    
    @isTest
    private static void testSearchLogic() {
        List<Account> testAccountRecords = TestDataFactory.stageClientAccounts(5, null);

        insert testAccountRecords;

        List<Id> acctIds = new List<Id>();

        for(Account a : testAccountRecords) {
            acctIds.add(a.Id);
        }

        acctIds.remove(0);
        
        Test.setFixedSearchResults(acctIds);

        Test.startTest();

        List<TypeAheadSearchController.ResultWrapper> results = TypeAheadSearchController.doSearch('Account', 'Name like \'Account\'', 'Description', 'ALL', new List<String>{testAccountRecords[0].Id});

        Test.stopTest();
    }
}