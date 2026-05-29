/*********************************************************************************
* Name: FormController_Test
* Created by Seven Points {Date Created 01/24/2020} 
----------------------------------------------------------------------------------
* Purpose/Methods:/ 
* This is the test class for the FormController behind the fromInput Lightning component and corresponding Visualforce page.
----------------------------------------------------------------------------------  
* History:
* VERSION   DEVELOPER NAME          DATE                DETAIL
* 1.0       Seven Points Cons.      01/29/2020          Initial creation
*********************************************************************************/
@isTest
public class FormController_Test {
   
    @TestSetup
    public static void createTestData(){
        //Id userRoleId = [Select Id From UserRole limit 1].Id;
        Id userRoleId = [Select Id From UserRole Where Name = 'System Administrator' limit 1].Id;
        String profileId = getProfileId('System Administrator');
        User usr = createSystemAdminUser('tutserFname','tuserLastname','tuserTest@test.org','tttuser@test.org',userRoleId,profileId, true);
    }

    @isTest
    public static void myUnitTest(){
        User sysAdminusr = [SELECT Id FROM User WHERE Username = 'tuserTest@test.org'];
       
        System.runAs(sysAdminusr){
            Account oAccount = createAccount('test account', true);
            Contact oContact = createContact('Test', 'Contact', 'test@test.com', oAccount.Id, true);
            String commprofileId = getProfileId('SaveonSP Community Login User');
            User commusr = createCommunityUser('tutserFname','tuserLastname','tuserTest@test11.org','tttuser@test.org',commprofileId,oContact.Id,true);

            //Community Sharing Sets Not Applied in Test Classes
            AccountShare acctShare = new AccountShare(AccountId=oAccount.Id, AccountAccessLevel='Edit', OpportunityAccessLevel='None', CaseAccessLevel='None',
                                    RowCause='Manual', UserOrGroupId=commusr.Id);
            //insert acctShare;

            createFile(oAccount.Id);
            
            System.runAs(commusr){
                List<FormController.FormSettingWrapper> lstFormSettingWrapper = FormController.getFieldSettings('TEST COVERAGE - DNU', 'Account', 'en_US', true);
                
                Id existingRecordId = FormController.getRecordId('Account', oAccount.Id, 'Id');
                try{
                    FormController.getRecordId('Test', 'Test', 'Test');
                }catch(Exception ex){
                    system.debug('***Exception***'+ex.getMessage());
                }
                
                List<ContentDocumentLink> lstContentDocumentLink = FormController.getUploadedFiles(oAccount.Id, new List<String>{'TEST COVERAGE - DNU'});
                lstContentDocumentLink = FormController.deleteSingleFile(lstContentDocumentLink[0].ContentDocumentId, oAccount.Id, new List<String>{'TEST COVERAGE - DNU'});
                User oCommunityUser = FormController.getUserWrapper();
                
                //Test method is used to get the Account Id from any object
                Id accountId = FormController.getAccountId(oAccount.Id, 'Id', 'Account');
                try{
                    FormController.getAccountId(oAccount.Id, 'Id', null);
                }catch(Exception ex){
                    system.debug('***Exception***'+ex.getMessage());
                }
                
                //Test method is used to trigger an update on a workflow field that will fire a conga automation once invoked by a user
                try{
                    FormController.updateWorkflowField(oAccount.Id, 'Description', oAccount, 'Account');
                }catch(Exception ex){
                    system.debug('***Exception***'+ex.getMessage());
                }
                try{
                    FormController.updateWorkflowField(oContact.Id, 'DoNotCall', oContact, 'Contact');
                }catch(Exception ex){
                    system.debug('***Exception***'+ex.getMessage());
                }
                
                try{
                    FormController.updateWorkflowField(oAccount.Id, 'Description', null, null);
                }catch(Exception ex){
                    system.debug('***Exception***'+ex.getMessage());
                }

                PageReference pr = Page.formPdf;
                pr.getParameters().put('id', oContact.Id);
                pr.getParameters().put('object', 'Contact');
                pr.getParameters().put('form', 'TEST COVERAGE - DNU');
                pr.getParameters().put('language', 'en_US');
                Test.setCurrentPage(pr);

                FormController controller = new FormController();
            }
            Test.startTest();
            FormController.createPdfDocument('TEST COVERAGE - DNU', 'Account', oAccount.Id, 'en_US');
            FormController.updateSubmittedDate('Contact', oContact.Id, 'Birthdate');
            Test.stopTest();
        }
    }
    
    public static Account createAccount(String name, boolean isInsert){
        Id memberAccountRecordTypeId = UtilityClass.getRecordTypeInfo('Account', null, 'Member_Account').getRecordTypeId();

        Account member = new Account();

        member.Name = name;
        member.Business_Type__c = 'Labor';
        member.Carrier__c = '1234-0923';
        member.Client_Short_Name__c = 'pqb';
        member.Prospect_Groups__c = 'This is a test.';
        member.Exception_Pharmacy__c = 'No';
        member.RecordTypeId = memberAccountRecordTypeId;

        if(isInsert){insert member;}
        return member;
    }
    
    public static Contact createContact(String firstname, String lastname, String email, String accId, boolean isInsert){
        Contact oContact = new Contact();

        oContact.FirstName = firstname;
        oContact.LastName = lastname;
        oContact.Email = email;
        oContact.AccountId = accId;
        oContact.Birthdate=Date.newInstance(2000, 01, 01);
        oContact.Cardholder_ID__c = '123USA123-123';
        oContact.MailingPostalCode = '11111';
        oContact.Gender__c = 'Male';

        if(isInsert){insert oContact;}
        return oContact;
    }
    
    public static String getProfileId(String profilename){
        String profileId;
        for(Profile oProfile : [SELECT Id FROM Profile WHERE Name=:profilename]){
            profileId = oProfile.Id;
        }
        return profileId;
    }
    
    
    public static User createCommunityUser(String firstname, String lastName, String username, String email, String profileId, String contactId, boolean isInsert){
        User commusr = new User();
        commusr.firstname = firstname;
        commusr.lastName = lastName;
        commusr.email = email;
        commusr.Username = username;
        commusr.EmailEncodingKey = 'ISO-8859-1';
        commusr.Alias ='tuser';
        commusr.TimeZoneSidKey = 'America/Los_Angeles';
        commusr.LocaleSidKey = 'en_US';
        commusr.LanguageLocaleKey = 'en_US';
        commusr.ProfileId = profileId;
        commusr.ContactId = contactId;
        commusr.PostalCode = '11111';
        if(isInsert){insert commusr;}
        return commusr;
    }
    
    public static User createSystemAdminUser(String firstname, String lastName, String username, String email,String userRoleId, String profileId, boolean isInsert){
        User usr = new User();
        usr.firstname = firstname;
        usr.lastName = lastName;
        usr.email = email;
        usr.Username = username;
        usr.EmailEncodingKey = 'ISO-8859-1';
        usr.Alias ='tuser';
        usr.TimeZoneSidKey = 'America/Los_Angeles';
        usr.LocaleSidKey = 'en_US';
        usr.LanguageLocaleKey = 'en_US';
        usr.ProfileId = profileId;
        usr.UserRoleId =userRoleId;
        if(isInsert){insert usr;}
        return usr;
    }
    
    public static void createFile(String parentId){
        ContentVersion cv = new ContentVersion();
        cv.Title = 'Test Document';
        cv.PathOnClient = 'TestDocument.pdf';
        cv.VersionData = Blob.valueOf('Test Content');
        cv.IsMajorVersion = true;
        cv.Form_Name_fileupload__c  = 'TEST COVERAGE - DNU';
        Insert cv;
        
        Id documentId = [SELECT ContentDocumentId FROM ContentVersion WHERE Id =:cv.Id].ContentDocumentId;
        
        ContentDocumentLink cdl = New ContentDocumentLink();
        cdl.LinkedEntityId = parentId;
        cdl.ContentDocumentId = documentId;
        cdl.shareType = 'V';
        cdl.Visibility = 'AllUsers';
        Insert cdl;
    }

}