/*********************************************************************************
* Name: CustomPathController
* Created by Seven Points {Date Created 12/28/2020} 
----------------------------------------------------------------------------------
* Purpose/Methods:/ 
* This is a utility class to hold methods and variables that should be re-used across code.
----------------------------------------------------------------------------------  
* History:
* VERSION 	DEVELOPER NAME 		    DATE 		        DETAIL
* 1.0		Seven Points Cons.      12/28/2020          Initial creation
*********************************************************************************/
public without sharing class UtilityClass {
    
    /***********************************************
    * Public method that will take a string to look for the corresponding Trigger_Switch__mdt entry and confirm it is active or inactive.  If active, then
    *   user permissions will also be checked by looking at the user override text area for a matching user Id as the running user.
    ***********************************************/
    public static Account getAcreedoRecord() {
        try {
            Account a = [SELECT Id, Name FROM Account WHERE Name =: Label.AcreedoName];
            return a;
        } catch (exception e) {
            AuraHandledException exc = new AuraHandledException(UtilityClass.extractErrorDetails(e.getMessage()).escapeHtml4());
            throw exc;
        }
    }

    /***********************************************
    * Public method that will take a string to look for the corresponding Trigger_Switch__mdt entry and confirm it is active or inactive.  If active, then
    *   user permissions will also be checked by looking at the user override text area for a matching user Id as the running user.
    ***********************************************/
    public static Boolean executeTrigger(String triggerSettingName, Boolean checkUserOverride) {
        Boolean response = true;
        List<Trigger_Switch__mdt> trigSwitch = [SELECT Id, Active__c, Users_to_Skip_Execution__c FROM Trigger_Switch__mdt WHERE DeveloperName =: triggerSettingName];

        if(trigSwitch.size() == 0) {
            throw new AuraHandledException('Missing Expected Trigger_Switch__mdt for DeveloperName ' + triggerSettingName);
        } else {
            //Only the first entry will count, but this should be unique using DeveloperName anyways
            Trigger_Switch__mdt switchEntry = trigSwitch[0];

            if(switchEntry.Active__c == true) {
                if(String.isNotBlank(switchEntry.Users_to_Skip_Execution__c)) {
                    String userId = String.valueOf(System.UserInfo.getUserId());
                    if(switchEntry.Users_to_Skip_Execution__c.contains(userId)) {
                        response = false;
                    }
                }
            } else {
                response = false;
            }
        }

        return response;
    }

    /***********************************************
    * Public method that will take a string from an error message and extract out the message text, if applicable
    ***********************************************/
    @AuraEnabled
    public static String extractErrorDetails(String incomingError) {
        String errorDetails = '';

        System.debug('incoming error: ' + JSON.serialize(incomingError));
        
        if(String.isNotBlank(incomingError)) {
            Integer firstErrorStart = incomingError.lastIndexOf('first error');
            if(firstErrorStart > 0) {
                String truncatedMessage = incomingError.substring(firstErrorStart+11, incomingError.length()-1);
                Integer customErrorStart = truncatedMessage.indexOf(', ');
                if(customErrorStart > 0) {
                    Integer customErrorEnd = truncatedMessage.indexOf(': [');
                    if(customErrorEnd > 0) {
                        errorDetails = truncatedMessage.substring(customErrorStart+2, customErrorEnd);
                    } else {
                        errorDetails = truncatedMessage.substring(customErrorStart+2, truncatedMessage.length()-1);
                    }                    
                } else {
                    errorDetails = truncatedMessage;
                }
            } else {
                errorDetails = incomingError;
            }
        }

        return errorDetails;
    }

    /* **********************************************************
    * Public utility method takes a date value and returns a formatted string.
    * Returns: Date string in MM/dd/YYYY format
    *********************************************************** */
    public static String generateDateString(Date dateObj) {
        String month = String.valueOf(dateObj.month());
        if(month.length() == 1) {
            month = '0' + month;
        }

        String day = String.valueOf(dateObj.day());
        if(day.length() == 1) {
            day = '0' + day;
        }

        return month + '/' + day + '/' + dateObj.year();
    }

    public static String generateSfDateString(Date dateObj) {
        String month = String.valueOf(dateObj.month());
        if(month.length() == 1) {
            month = '0' + month;
        }

        String day = String.valueOf(dateObj.day());
        if(day.length() == 1) {
            day = '0' + day;
        }

        return dateObj.year() + '-' + month + '-' + day;
    }

    public static RecordTypeInfo getRecordTypeInfo(String objectApiName, String name, String devName) {
        if(String.isNotBlank(name)) {
            return Schema.getGlobalDescribe().get(objectApiName).getDescribe().getRecordTypeInfosByName().get(name);
        } else if (String.isNotBlank(devName)) {
            return Schema.getGlobalDescribe().get(objectApiName).getDescribe().getRecordTypeInfosByDeveloperName().get(devName);
        } else {
            return null;
        }        
    }
}