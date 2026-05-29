/*********************************************************************************
* Name: CustomSelfRegistrationController_Test
* Created by Seven Points {Date Created 01/05/2021} 
----------------------------------------------------------------------------------
* Purpose/Methods:/ 
* This is the test class for the controller for the custom lightning component to self-register a Community User.
----------------------------------------------------------------------------------  
* History:
* VERSION   DEVELOPER NAME          DATE                DETAIL
* 1.0       Seven Points Cons.      01/05/2021          Initial creation
*********************************************************************************/
@isTest
public without sharing class CustomSelfRegistrationController_Test {
    
    /**************************************************
    *   This method will stage necessary data for the test methods
    **************************************************/
    @testSetup
    private static void makeData() {
        String memberRecTypeId = Schema.SObjectType.Account.getRecordTypeInfosByDeveloperName().get('Member_Account').getRecordTypeId();

        Account testAcct = new Account(Name='Test Testeron', RecordTypeId=memberRecTypeId);
        insert testAcct;

        Contact testCont = new Contact(FirstName='Test', LastName='MemberContact0', Email='mailinatorSSPtest@mailinator.com', Phone='1231231234',
                                        MailingStreet = '1234 Main St', MailingCity = 'Detroit', MailingState = 'MI', MailingPostalCode = '48226',
                                        MailingCountry = 'United States', Registration_PIN__c='0ABZTEST', AccountId=testAcct.Id, cardholder_ID__c ='11111-111',
                                        Birthdate=Date.newInstance(2000, 01, 01),Gender__c='Male');
        insert testCont;
    }

    /**************************************************
    *   This method will assert behavior of attempting to locate and create a contact through self-registration
    **************************************************/
    @isTest
    private static void testSelfRegistration() {

        //Attempt to locate the contact, confirm they were located and are eligible
        CustomSelfRegistrationController.regCodeResponse resp = CustomSelfRegistrationController.confirmRegCode('0ABZTEST', 'Test', 'MemberContact0');
        System.assertEquals(resp.response, 'success');

        Test.startTest();
        //Finish off the registration details for that contact and submit them. This should invoke the flow for the community user creation
        CustomSelfRegistrationController.updateContact(JSON.serialize(resp.contactRecord));
        Test.stopTest();
        System.assertEquals([SELECT Id, Community_User_Status__c FROM Contact WHERE Id=:resp.contactRecord.Id].Community_User_Status__c, 'Active');

        //Attempting to locate that same contact again should now provide a failure response
        CustomSelfRegistrationController.regCodeResponse registeredResp = CustomSelfRegistrationController.confirmRegCode('0ABZTEST', 'Test', 'MemberContact0');
        System.assertEquals(registeredResp.response, 'failure');
    }

}