/*********************************************************************************
* Name: CommunityUserController
* Created by Seven Points {Date Created 12/28/2020} 
----------------------------------------------------------------------------------
* Purpose/Methods:/ 
* This is the controller for the custom lightning component to manage a Community User profile.
----------------------------------------------------------------------------------
* Unit Test: CommunityUserController_Test
----------------------------------------------------------------------------------  
* History:
* VERSION   DEVELOPER NAME          DATE                DETAIL
* 1.0       Seven Points Cons.      12/28/2020          Initial creation
* 1.1       SPC - PS                01/08/2020          Test coverage for language preference
*********************************************************************************/
public without sharing class CommunityUserController {
    
    /**************************************************
    *   This method will return the user record based on the passed user Id
    **************************************************/
    @AuraEnabled
    public static commUser loadUser(String userId) {
        
        User u = [SELECT Id, FirstName, LastName, Email, Street, City, State, PostalCode, Phone, MobilePhone, Contact.HasOptedOutOfEmail,
                    Contact.DoNotCall, Contact.Text_Opt_Out__c, Contact.English_Primary_Language__c, Contact.Preferred_Language__c
                    FROM User WHERE Id =: userId];

        commUser cm = new commUser(u);

        return cm;
    }

    /**************************************************
    *   This method will return the updated user record by upserting the passed record
    **************************************************/
    @AuraEnabled
    public static User updateUser(String userObjJson) {
        User u = (User) JSON.deserialize(userObjJson, User.class);

        System.debug('user: ' + u);
        try {
            update u;
        } catch (exception e) {
            String emsg = UtilityClass.extractErrorDetails(e.getMessage()).escapeHtml4();
            AuraHandledException exc = new AuraHandledException(emsg);
            exc.setmessage(emsg);
            throw exc;
        }

        return u;
    }

    /**************************************************
    *   This method will return the updated user record by upserting the passed record
    **************************************************/
    @AuraEnabled
    public static void updateToggle(String userId, String toggleName, Boolean value, String languageVal) {
        if(String.isNotBlank(userId) && String.isNotBlank(toggleName)) {
            User u = [SELECT Id, ContactId FROM User WHERE Id =: userId];

            if(String.isNotBlank(u.ContactId)) {
                Contact c = [SELECT Id, DoNotcall, HasOptedOutOfEmail, Text_Opt_Out__c, English_Primary_Language__c, Preferred_Language__c
                            FROM Contact WHERE Id =: u.ContactId];

                if(toggleName == 'Phone') {
                    c.DoNotCall = value;
                } else if (toggleName == 'Text') {
                    c.Text_Opt_Out__c = value;
                } else if (toggleName == 'Email') {
                    c.HasOptedOutOfEmail = value;
                } else if (toggleName == 'Language') {
                    c.English_Primary_Language__c = value;
                    c.Preferred_Language__c = languageVal;
                }

                try {
                    update c;
                } catch (exception e) {
                    String emsg = UtilityClass.extractErrorDetails(e.getMessage()).escapeHtml4();
                    AuraHandledException exc = new AuraHandledException(emsg);
                    exc.setmessage(emsg);
                    throw exc;
                }
            }
        }
    }

    public class commUser {
        @AuraEnabled public User rec;
        @AuraEnabled public Boolean allowEmails;
        @AuraEnabled public Boolean allowPhoneCalls;
        @AuraEnabled public Boolean allowTextMessages;
        @AuraEnabled public Boolean englishPrimary;
        @AuraEnabled public String otherLanguage;

        public commUser(User u) {
            this.rec = u;
            if(String.isNotBlank(u.ContactId)) {
                this.allowEmails = !u.Contact.HasOptedOutOfEmail;
                this.allowPhoneCalls = !u.Contact.DoNotCall;
                this.allowTextMessages = !u.Contact.Text_Opt_Out__c;
                this.englishPrimary = u.Contact.English_Primary_Language__c;
                this.otherLanguage = u.Contact.Preferred_Language__c;
            }
        }

        public commUser() {
            this.rec = new User();
            this.allowEmails = false;
            this.allowPhoneCalls = false;
            this.allowTextMessages = false;
            this.englishPrimary = true;
            this.otherLanguage = '';
        }
    }
}