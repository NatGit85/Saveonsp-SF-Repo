/*********************************************************************************
* Name: ClientSearchController_Test
* Created by Seven Points {Date Created 05/12/2021} 
----------------------------------------------------------------------------------
* Purpose/Methods:/ 
* This is the test class for the controller for the custom lightning component to search for client accounts and create client member records.
----------------------------------------------------------------------------------  
* History:
* VERSION   DEVELOPER NAME          DATE                DETAIL
* 1.0       Seven Points Cons.      05/12/2021          Initial creation
*********************************************************************************/
@isTest
public without sharing class ClientSearchController_Test {
    
    /* **************************************************
    *   This method will stage necessary data for the test methods
    ************************************************** */
    @testSetup
    private static void makeData(){
        List<Drug__c> testDrugs = TestDataFactory.stageDrugs(3);
        insert testDrugs;

        Formulary__c testFormulary = TestDataFactory.stageFormulary('Test Formulary');
        insert testFormulary;

        List<Formulary_Drug__c> testFormularyDrugs = TestDataFactory.stageFormularyDrugs(testFormulary.Id, testDrugs);
        insert testFormularyDrugs;

        List<Account> clients = TestDataFactory.stageClientAccounts(5, testFormulary.Id);
        insert clients;

        List<Client_Group__c> groups = new List<Client_Group__c>();
        for(integer i = 0; i<40; i++) {
            Client_Group__c cg = new Client_Group__c();
            cg.Name = '123' + String.valueOf(Integer.valueOf(Math.random()*10000));
            Integer r = Integer.valueOf(Math.random()*10);
            if(r < 3) {
                cg.Type__c = 'Group';
                cg.Effective_Date__c = System.Today().addDays(Integer.valueOf(Math.random()*100)*-1);
            } else {
                cg.Type__c = 'Group';
                cg.Effective_Date__c = System.Today().addDays(Integer.valueOf(Math.random()*20)*-1);
            }
            if(i < 5) {
                cg.Client_Account__c = clients[0].Id;
            } else if (i < 15) {
                cg.Client_Account__c = clients[1].Id;
            } else if (i < 28) {
                cg.Client_Account__c = clients[2].Id;
            } else if (i < 38) {
                cg.Client_Account__c = clients[3].Id;
            } else {
                cg.Client_Account__c = clients[4].Id;
            }
            groups.add(cg);
        }

        insert groups;
    }

    /* **************************************************
    *   This method will assert behavior of the controller for an internal user
    ************************************************** */
    @isTest
    private static void testController() {
        Contact newMember = new Contact(FirstName='Paul', LastName='Atreides', Birthdate=Date.newInstance(1965, 8, 1), Cardholder_Id__c = '99999-999',
                                        mailingpostalcode = '48348', Gender__c = 'Male');
        insert newMember;

        Test.startTest();

        List<Client_Member__c> existingMems = ClientSearchController.getActiveMember(newMember.Id);
        System.assertEquals(existingMems.size(), 0); //Assert that no client members exist yet
        List<ClientSearchController.ClientWrapper> clients = ClientSearchController.doClientSearch('Test');
        System.assertEquals(clients.size(), 5); //Assert that all five staged accounts show up, since all five start with 'Test'
        String selectedClientId = clients[0].clientId;
        List<ClientSearchController.GroupWrapper> groups = ClientSearchController.doGroupSearch(null,selectedClientId);
        System.assertEquals(groups.size(), 5); //Assert that 5 groups were found for client 0
        List<ClientSearchController.GroupWrapper> filteredGroups = ClientSearchController.doGroupSearch('123', selectedClientId);
        System.assertEquals(filteredGroups.size(), 5); //Assert that 5 groups were still found for client 0 as they all start with 123
        List<ClientSearchController.DrugWrapper> clientDrugs = ClientSearchController.doDrugSearch(null, clients[0].formularyId);
        System.assertEquals(clientDrugs.size(), 3); //Assert that 3 drugs were found for client 0
        List<ClientSearchController.DrugWrapper> filteredClientDrugs = ClientSearchController.doDrugSearch('rug', clients[0].formularyId);
        System.assertEquals(filteredClientDrugs.size(), 3); //Assert that 3 drugs were still found found for client 0 as they all contain 'Drug'
        //String clientMemberCreation = ClientSearchController.doCreateMember(newMember.Id, selectedClientId);
        //System.assertEquals(clientMemberCreation, 'Success'); //Assert that the client member was created successfully
        //List<Client_Member__c> createdClientMems = ClientSearchController.getActiveMember(newMember.Id);
        //System.assertEquals(createdClientMems.size(), 1); //Assert that now 1 client member was created

        Test.stopTest();
    }
}