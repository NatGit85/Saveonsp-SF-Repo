/*********************************************************************************
* Name: CustomSelfRegistrationController
* Created by Seven Points {Date Created 01/05/2021} 
----------------------------------------------------------------------------------
* Purpose/Methods:/ 
* This is the controller for the custom lightning component to create a self-registered Community User.
----------------------------------------------------------------------------------
* Unit Test: CustomSelfRegistrationController_Test
----------------------------------------------------------------------------------  
* History:
* VERSION   DEVELOPER NAME          DATE                DETAIL
* 1.0       Seven Points Cons.      01/05/2021          Initial creation
* 1.1       SPC - PS                01/08/2020          Test coverage for language preference
*********************************************************************************/
public without sharing class CustomSelfRegistrationController {
        
    /**************************************************
    *   This method will attempt to locate a Contact with the provided code/PIN, first name, and last name that has not already completed registration.
    **************************************************/
    @AuraEnabled
    public static regCodeResponse confirmRegCode(String regCode, String firstName, String lastName) {
        if(String.isNotBlank(regCode) && String.isNotBlank(firstName) && String.isNotBlank(lastName)) {
            try {
                Contact c = [SELECT Id, FirstName, LastName, Email, Phone, MobilePhone, MailingStreet, MailingCity, MailingState, 
                            MailingPostalCode, MailingCountry, Registration_PIN__c, English_Primary_Language__c, Preferred_Language__c
                            FROM Contact
                            WHERE Registration_PIN__c =: regCode AND FirstName =: firstName AND LastName =: LastName
                            AND Registration_Completed_Date__c = null];

                return new regcodeResponse(c);
            } catch (exception e) {
                System.debug('error in reg code validation: ' + e.getMessage());
                return new regCodeResponse(new Contact());
            }
        } else {
            return new regCodeResponse(new Contact());
        }
    }

    /**************************************************
    *   This method will set the required fields to invoke the flow for new community user creation.  On creation the community welcome email is sent through default behavior.
    **************************************************/
    @AuraEnabled
    public static void updateContact(String contObjJson) {
        Contact c = (Contact) JSON.deserialize(contObjJson, Contact.class);

        c.Create_Community_User__c = true;
        c.Registration_Completed_Date__c = System.Today();

        try {
            update c;
        } catch (exception e) {
            AuraHandledException exc = new AuraHandledException(UtilityClass.extractErrorDetails(e.getMessage()).escapeHtml4());
            throw exc;
        }

    }

    /**************************************************
    *   This wrapper class contains the response from attempting to locate the contact record
    **************************************************/
    public class regCodeResponse {
        @AuraEnabled public Contact contactRecord;
        @AuraEnabled public String response;

        public regcodeResponse(Contact c) {
            this.contactRecord = c;

            if(String.isNotBlank(c.Id)) {
                this.response = 'success';
            } else {
                this.response = 'failure';
            }
        }
    }
}