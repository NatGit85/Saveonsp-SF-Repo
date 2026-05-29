@isTest
public class DeleteClientGroupsControllerTest {

    @isTest
    static void getClientGroupMembersTest(){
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
        
        DeleteClientGroupsController.getClientGroupMembers(clients[0].Id);
        DeleteClientGroupsController.deleteClientGroups(new List<String>{groups[0].Id});
    }
}