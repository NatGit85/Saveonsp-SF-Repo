/*********************************************************************************
* Name: PrescribedDrugController
* Created by Seven Points {Date Created 05/10/2021} 
----------------------------------------------------------------------------------
* Purpose/Methods:/ 
* This is the controller for the custom lightning component to search for client accounts and create client member records.
----------------------------------------------------------------------------------
* Unit Test: PrescribedDrugController_Test
----------------------------------------------------------------------------------  
* History:
* VERSION   DEVELOPER NAME          DATE                DETAIL
* 1.0       Seven Points Cons.      05/10/2021          Initial creation
*********************************************************************************/
public with sharing class ClientSearchController {
    
    /* **************************************************
    *   Public method exposed to the controller to retrieve an active Client Member record for the component
    ************************************************** */
    @AuraEnabled
    public static List<Client_Member__c> getActiveMember(String contactId) {
        List<Client_Member__c> mems = new List<Client_Member__c>();

        if(String.isNotBlank(contactId)) {
            for(Client_Member__c mem : [SELECT Id, Client__c, Client__r.Name, Client__r.Client_Formulary__c, Active__c, Client_Go_Live_Date__c
                                        FROM Client_Member__c WHERE Member__c =: contactId
                                        AND Active__c = true]) {
                mems.add(mem);
            }
        }

        return mems;
    }

    /* **************************************************
    *   Public method exposed to the controller to retrieve records for the client results section of the component
    ************************************************** */
    @AuraEnabled
    public static List<ClientWrapper> doClientSearch(String searchCriteria) {
        List<ClientWrapper> clients = new List<ClientWrapper>();

        if(String.isNotBlank(searchCriteria) && searchCriteria.length() > 2) {
            Set<Id> idsFromGroups = new Set<Id>();

            String criteria = '%' + searchCriteria + '%';

            for(Client_Group__c cg : [SELECT Id, Client_Account__c FROM Client_Group__c WHERE Name LIKE: criteria]) {
                idsFromGroups.add(cg.Client_Account__c);
            }

            for(Account a : [SELECT Id, Name, Client_Status__c, Go_Live_Date__c, Client_Formulary__c
                                FROM Account WHERE RecordType.Name = 'Client Account' AND 
                                    (Name LIKE: criteria OR Id in: idsFromGroups)
                                    AND Client_Status__c = 'Active'
                                    ORDER BY Name ASC]) {
                clients.add(new ClientWrapper(a.Name, a.Id, a.Client_Status__c, a.Go_Live_Date__c, a.Client_Formulary__c));
            }
        }

        return clients;
    }

    /* **************************************************
    *   Public method exposed to the controller to retrieve records for the group results section of the component
    ************************************************** */
    @AuraEnabled
    public static List<GroupWrapper> doGroupSearch(String groupIdCriteria, String clientId) {
        List<GroupWrapper> groups = new List<GroupWrapper>();

        if(String.isNotBlank(clientId)) {
            String groupSearch = 'SELECT Id, Name, Type__c, Effective_Date__c FROM Client_Group__c';
            groupSearch += ' WHERE Client_Account__c = \'' + clientId + '\'';

            if(String.isNotBlank(groupIdCriteria) && groupIdCriteria.length() > 2) {
                groupSearch += ' AND Name like \'%' + groupIdCriteria + '%\'';
            }

            groupSearch += ' ORDER BY Name ASC';

            for(Client_Group__c cg : Database.query(groupsearch)) {
                groups.add(new GroupWrapper(cg.Name, cg.Id, cg.Type__c, cg.Effective_Date__c));
            }
        }

        return groups;
    }

    /* **************************************************
    *   Public method exposed to the controller to retrieve records for the drug results section of the component
    ************************************************** */
    @AuraEnabled
    public static List<DrugWrapper> doDrugSearch(String drugSearchCriteria, String formularyId) {
        List<DrugWrapper> drugs = new List<DrugWrapper>();

        if(String.isNotBlank(formularyId)) {
            Date todaysDate = System.today();
            Date todaysDatePlus60 = System.today().addDays(60);

            String drugSearch = 'SELECT Id, Drug__r.Name, Drug__c, Drug__r.Payment_Method__c, Drug__r.Sign_Up_Method__c, Effective_Start_Date__c FROM Formulary_Drug__c';
            drugSearch += ' WHERE Formulary__c = \'' + formularyId + '\'';

            if(String.isNotBlank(drugSearchCriteria) && drugSearchCriteria.length() > 2) {
                drugSearch += ' AND Drug__r.Name like \'%' + drugSearchCriteria + '%\'';
            }

            drugSearch += ' AND Effective_Start_Date__c <= ' + UtilityClass.generateSfDateString(todaysDatePlus60) + ' AND Effective_End_Date__c >= ' + UtilityClass.generateSfDateString(todaysDate);

            drugSearch += ' ORDER BY Drug__r.Name ASC';

            for(Formulary_Drug__c fd : Database.query(drugSearch)) {
                drugs.add(new DrugWrapper(fd.Drug__r.Name, fd.Drug__c, fd.Drug__r.Sign_Up_Method__c, fd.Drug__r.Payment_Method__c, fd.Effective_Start_Date__c));
            }
        }

        return drugs;
    }

    /* **************************************************
    *   Public method exposed to the controller to retrieve records for the drug results section of the component
    ************************************************** */
    @AuraEnabled
    public static String doCreateMember(String memberId, String clientId) {
        Client_Member__c newMem = new Client_Member__c(Member__c=memberId, Client__c=clientId, Active__c=true);

        try {
            insert newMem;

            return 'Success';
        } catch (exception e) {
            throw new AuraHandledException(UtilityClass.extractErrorDetails(e.getMessage()).escapeHtml4());
        }
    }

    /* **************************************************
    *   Public wrapper class returned to the component to house required client information
    ************************************************** */
    public class ClientWrapper {
        @AuraEnabled public String nameUrl {get;set;}
        @AuraEnabled public String clientName {get;set;}
        @AuraEnabled public String clientId {get;set;}
        @AuraEnabled public String status {get;set;}
        @AuraEnabled public Date goLiveDate {get;set;}
        @AuraEnabled public String formularyId {get;set;}
        @AuraEnabled public String enrollmentLevel {get;set;}

        public ClientWrapper(String clientNameParam, String clientIdParam, String statusParam, Date goLiveDataParam, String formularyIdParam) {
            this.clientName = clientNameParam;
            this.clientId = clientIdParam;
            this.nameUrl = '/' + this.clientId;
            this.status = statusParam;
            this.goLiveDate = goLiveDataParam;
            this.formularyId = formularyIdParam;
            this.enrollmentLevel = 'TBD';
        }
    }

    /* **************************************************
    *   Public wrapper class returned to the component to house required group information
    ************************************************** */
    public class GroupWrapper {
        @AuraEnabled public String nameUrl {get;set;}
        @AuraEnabled public String groupName {get;set;}
        @AuraEnabled public String groupId {get;set;}
        @AuraEnabled public String type {get;set;}
        @AuraEnabled public Date effectiveDate {get;set;}

        public GroupWrapper(String groupNameParam, String groupIdParam, String typeParam, Date effectiveDateParam) {
            this.groupName = groupNameParam;
            this.groupId = groupIdParam;
            this.nameUrl = '/' + this.groupId;
            this.type = typeParam;
            this.effectiveDate = effectiveDateParam;
        }
    }

    /* **************************************************
    *   Public wrapper class returned to the component to house required drug information
    ************************************************** */
    public class DrugWrapper {
        @AuraEnabled public String nameUrl {get;set;}
        @AuraEnabled public String drugName {get;set;}
        @AuraEnabled public String drugId {get;set;}
        @AuraEnabled public String signUpMethod {get;set;}
        @AuraEnabled public String paymentMethod {get;set;}
        @AuraEnabled public Date effectiveDate {get;set;}

        public DrugWrapper(String drugNameParam, String drugIdParam, String signUpMethodParam, String paymentMethodParam, Date effectiveDateParam) {
            this.drugName = drugNameParam;
            this.drugId = drugIdParam;
            this.nameUrl = '/' + this.drugId;
            this.signUpMethod = signUpMethodParam;
            this.paymentMethod = paymentMethodParam;
            this.effectiveDate = effectiveDateParam;
        }
    }
}