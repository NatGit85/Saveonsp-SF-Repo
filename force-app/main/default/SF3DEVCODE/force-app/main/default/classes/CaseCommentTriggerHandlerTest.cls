/**********************************************************************************************************************************************************
* Name: CaseCommentTriggerHandlerTest
* Created by Truenorth
-----------------------------------------------------------------------------------------------------------------------------------------------------------
* Purpose/Methods:/
* Test class that tests the CaseCommentTriggerHandler class.
-----------------------------------------------------------------------------------------------------------------------------------------------------------
* Unit Test: CaseCommentTriggerHandlerTest
-----------------------------------------------------------------------------------------------------------------------------------------------------------
* History:
* VERSION   DEVELOPER NAME          DATE                DETAIL
* 1.0       Truenorth               01/05/2025          Initial creation.
**********************************************************************************************************************************************************/

@IsTest
private class CaseCommentTriggerHandlerTest {
    @IsTest
    static void testBehavior() {
        List<CaseComment> caseComments = new List<CaseComment>();
        List<Contact> contactsList = new List<Contact>();
        Id acctRecordTypeId = Schema.SObjectType.Account.getRecordTypeInfosByName().get('Member Account').getRecordTypeId();
        Id contRecordTypeId = Schema.SObjectType.Contact.getRecordTypeInfosByName().get('Member').getRecordTypeId();

        Account acct = new Account();

        acct.Name = 'Test MemberAccount';
        acct.Business_Type__c = 'Labor';
        acct.Carrier__c = '1234-0923';
        acct.Client_Short_Name__c = 'pqb';
        acct.Prospect_Groups__c = 'This is a test.';
        acct.Exception_Pharmacy__c = 'No';
        acct.RecordTypeId = acctRecordTypeId;
        acct.Type = 'Client';

        insert acct;

        Contact cont = new Contact(
                FirstName = 'Test',
                LastName = ' MemberAccount',
                MailingStreet = '234 Main St',
                MailingCity = 'Detroit',
                MailingState = 'MI',
                MailingPostalCode = '48226',
                MailingCountry = 'United States',
                Phone = String.valueOf('2482312345').left(10),
                Email = 'test.member@example.com',
                Registration_Completed_Date__c = System.today(),
                Create_Community_User__c = true,
                Patient_Status__c = 'Eligible',
                AccountId = acct.Id,
                Cardholder_ID__c = 'ABC-123',
                Birthdate = Date.newInstance(2000, 01, 01),
                Gender__c = 'Male',
                RecordTypeId = contRecordTypeId
        );

        contactsList.add(cont);

        Contact cont2 = new Contact(
                FirstName = 'Test',
                LastName = ' MemberAccount',
                MailingStreet = '234 Main St',
                MailingCity = 'Detroit',
                MailingState = 'MI',
                MailingPostalCode = '48226',
                MailingCountry = 'United States',
                Phone = String.valueOf('2482312345').left(10),
                Email = 'test.member2@example.com',
                Registration_Completed_Date__c = System.today(),
                Create_Community_User__c = true,
                Patient_Status__c = 'Eligible',
                AccountId = acct.Id,
                Cardholder_ID__c = 'ABC-124',
                Birthdate = Date.newInstance(2000, 01, 01),
                Gender__c = 'Male',
                RecordTypeId = contRecordTypeId
        );

        contactsList.add(cont2);

        insert contactsList;

        Case c = new Case(
                AccountId = acct.Id,
                ContactId = cont.Id,
                Status = 'New',
                Type = 'SPAR Escalation',
                Date_of_Service__c = Date.today()
        );

        insert c;

        CaseComment cm = new CaseComment(
                ParentId = c.Id,
                CommentBody = 'Test Case Comment'
        );

        caseComments.add(cm);

        CaseComment cm2 = new CaseComment(
                ParentId = c.Id,
                CommentBody = 'Test Case Comment 2'
        );

        caseComments.add(cm2);

        CaseComment cm3 = new CaseComment(
                ParentId = c.Id,
                CommentBody = 'Test Case Comment 3'
        );

        caseComments.add(cm3);

        insert caseComments;

        CaseComment deleteCaseComment = [SELECT CommentBody FROM CaseComment WHERE Id = :cm3.Id];

        delete deleteCaseComment;

        CaseComment updateCaseComment = [SELECT CommentBody FROM CaseComment WHERE Id = :cm2.Id];

        updateCaseComment.CommentBody = 'Updated Test Case Comment 2';

        update updateCaseComment;

        Case checkCase = [SELECT Case_Comment_Count__c, Last_Case_Comment_User_Type__c, Portal_Update_Received__c FROM Case WHERE Id = :c.Id];

        System.assertEquals(checkCase.Case_Comment_Count__c, 2);
        System.assertEquals(checkCase.Last_Case_Comment_User_Type__c, 'Internal');
        System.assertEquals(checkCase.Portal_Update_Received__c, null);
    }
}