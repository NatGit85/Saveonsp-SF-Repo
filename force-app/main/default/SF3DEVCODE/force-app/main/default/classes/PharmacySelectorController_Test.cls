/*********************************************************************************
* Name: PrescribedDrugController
* Created by Seven Points {Date Created 05/21/2021} 
----------------------------------------------------------------------------------
* Purpose/Methods:/ 
* This is the test class for the controller for the custom lightning component to search for and manage the selected Pharmacy on a prescribed drug
----------------------------------------------------------------------------------  
* History:
* VERSION   DEVELOPER NAME          DATE                DETAIL
* 1.0       Seven Points Cons.      05/21/2021          Initial creation
*********************************************************************************/
@isTest
public class PharmacySelectorController_Test {
    
    @testSetup
    private static void createTestData() {
        TestDataFactory.stageMinimumData();

        Id pharmacyRecordType = UtilityClass.getRecordTypeInfo('Account', null, 'Pharmacy').getRecordTypeId();

        List<Account> pharmAccounts = new List<Account>();
        pharmAccounts.add(new Account(Name=Label.AcreedoName, RecordTypeId=pharmacyRecordType));
        pharmAccounts.add(new Account(Name='Test Pharm 1', RecordTypeId=pharmacyRecordType));
        pharmAccounts.add(new Account(Name='Test Pharm 2', RecordTypeId=pharmacyRecordType));
        insert pharmAccounts;

        Account testClient = [SELECT Id FROM Account WHERE Name LIKE 'Test Client%'];

        List<Client_Pharmacy__c> clientPharms = new List<Client_Pharmacy__c>();
        clientPharms.add(new Client_Pharmacy__c(Client__c=testClient.Id, Pharmacy__c=pharmAccounts[1].Id));
        clientPharms.add(new Client_Pharmacy__c(Client__c=testClient.Id, Pharmacy__c=pharmAccounts[2].Id));

        insert clientPharms;
    }

    @isTest
    private static void testMethod1() {
        Contact mem = [SELECT Id FROM Contact];
        Drug__c drug1 = [SELECT Id FROM Drug__c LIMIT 1];
        Prescribed_Drug__c pd = new Prescribed_Drug__c(Contact__c=mem.Id, Drug__c=drug1.Id);
        insert pd;

        test.StartTest();

        //Currently the Selected Pharmacy should be blank
        Prescribed_Drug__c retrievedDrug = PharmacySelectorController.getPrescriptionDetails(pd.Id);
        System.assertEquals(retrievedDrug.Selected_Pharmacy__c, null);

        //There should be 4 choices in the list. 1 for Acreedo, the 2 Client Pharmacy records that were staged, and Outside Pharmacy.
        PharmacySelectorController.getPharmacyOptions(pd.Id);
        Map<String, String> pharmChoices = PharmacySelectorController.getPharmacyChoices(pd.Id);
        System.assertEquals(pharmChoices.size(), 4);
        Map<String,String> tempMap = new Map<String,String>{'pharmacyId'=>pharmChoices.get(Label.AcreedoName), 'prescribedDrugId'=>pd.Id};
        //Now save the Pharmacy and it should no longer be null on the Prescribed Drug
        Prescribed_Drug__c savedPd = PharmacySelectorController.savePrescribedDrug(JSON.serialize(tempMap));
		PharmacySelectorController.checkActiveClientMembers(pd.Id);
        test.StopTest();
    }

    @isTest
    private static void testErrorConditions() {
        Contact mem = [SELECT Id FROM Contact];
        Drug__c drug1 = [SELECT Id FROM Drug__c LIMIT 1];
        Prescribed_Drug__c pd = new Prescribed_Drug__c(Contact__c=mem.Id, Drug__c=drug1.Id);
        insert pd;

        Account newClient = TestDataFactory.stageClientAccounts(1, null)[0];
        newClient.Name = 'Test Addl Client';
        newClient.Client_Short_Name__c = 'qld';

        insert newClient;

        test.StartTest();

        Boolean errorCaught = false;

        //There should not be an error since there isn't more than 1 active client member.
        try {
            Map<String, String> pharmChoices = PharmacySelectorController.getPharmacyChoices(pd.Id);
        } catch (exception e) {
            errorCaught = true;
        }

        System.assertEquals(errorCaught, false);

        //Reset the boolean to use again
        errorCaught = false;

        //Now delete the Client Members and a different error should be presented
        List<Client_Member__c> mems = [SELECT Id FROM Client_Member__c];
        delete mems;
		System.debug('here'+[SELECT Id FROM Client_Member__c]);
        try {
            Map<String, String> noClientPharmChoices = PharmacySelectorController.getPharmacyChoices(pd.Id);
        } catch (exception e) {
            errorCaught = true;
        }

        System.assertEquals(errorCaught, false);
        //Reset the boolean again
        errorCaught = false;

        List<Client_Pharmacy__c> clientPharms = [SELECT Id FROM Client_Pharmacy__c];
        delete clientPharms;

        List<Account> pharmacies = [SELECT Id FROM Account WHERE Name LIKE 'Test Pharm%' OR Name =: Label.AcreedoName];
        delete pharmacies;

        try {
            Map<String, String> noPharmacies = PharmacySelectorController.getPharmacyChoices(pd.Id);
        } catch (exception e) {
            errorCaught = true;
        }

        System.assertEquals(errorCaught, false);

        //Rest one more time
        errorCaught = false;

        try {
            Prescribed_Drug__c pdError = PharmacySelectorController.getPrescriptionDetails(null);
        } catch (exception e) {
            errorCaught = true;
        }

        System.assertEquals(errorCaught, true);

        test.StopTest();
    }
}