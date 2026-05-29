public without sharing class AccountTriggerHandler {
    public static void beforeInsertAccountTriggerHandler(List<Account> newList){
        getNextClientShortName(newList);
    }

    public static void beforeUpdateAccountTriggerHandler(List<Account> newList, Map<Id, Account> oldMap){
        getNextClientShortName(newList);
    }

    public static void beforeDeleteAccountTriggerHandler(List<Account> oldList, Map<Id, Account> oldMap) {
        checkIfUserCanDeleteAccounts(oldList, oldMap);
    }

    public static void checkIfUserCanDeleteAccounts(List<Account> oldList, Map<Id, Account> oldMap){
        // Check if the current User is allowed to delete any Account that is a Member Account.
        Boolean canDeleteAccounts = FeatureManagement.checkPermission('Delete_Accounts');

        // Check if the current User is allowed to delete ALL Accounts, including Member Accounts.
        Boolean canDeleteAllAccounts = FeatureManagement.checkPermission('Delete_All_Accounts');

        System.debug('canDeleteAccounts value: ' + canDeleteAccounts);
        System.debug('canDeleteAllAccounts value: ' + canDeleteAllAccounts);

        // Get the Member Account Record Type ID.
        ID memberAccountRecordTypeId = Schema.SObjectType.Account.getRecordTypeInfosByName().get('Member Account').getRecordTypeId();

        System.debug('memberAccountRecordTypeId value: ' + memberAccountRecordTypeId);

        for(Account acct: oldList){
            if(!canDeleteAllAccounts) {
                System.debug('acct.RecordTypeId value: ' + acct.RecordTypeId);
                System.debug('canDeleteAccounts value: ' + canDeleteAccounts);

                if (!canDeleteAccounts || (canDeleteAccounts && acct.RecordTypeId != memberAccountRecordTypeId)) {
                    // This User is not supposed to delete this Account, so show an error message.
                    Trigger.oldMap.get(acct.Id).addError('You do not have permission to delete this Account.');
                }
            }
        }
    }
    
    public static void getNextClientShortName(List<Account> newList){
        String clientShortName;
        String key = 'ABCDEFGHIJKLMNOPQRSTUVWXYZ';
        List<String> keyList = key.split('');

        // Get the most recently created Client Short Name.
        Account acctCSN = getMostRecentClientShortName();

        if(acctCSN != null){
            clientShortName = acctCSN.Client_Short_Name__c;
        }

        System.debug('clientShortName value: ' + clientShortName);

        // Get the Client Account's Record Type Id.
        Id clientAcctRecTypeId = Schema.SObjectType.Account.getRecordTypeInfosByName().get('Client Account').getRecordTypeId();

        for(Account acct: newList) {
            // Check to see if the Account's Record Type is Client Account and its Client_Short_Name__c is blank.  If so, assign the next available name.
            if(acct.RecordTypeId == clientAcctRecTypeId && acct.Client_Short_Name__c == null){
                if(clientShortName == null){
                    // Set the first name to 'AAAA', which will only happen once.
                    clientShortName = 'AAAA';

                    acct.Client_Short_Name__c = clientShortName;
                } else{
                    List<String> clientShortNameList = clientShortName.split('');

                    System.debug('clientShortNameList value: ' + clientShortNameList);

                    String firstLetter = clientShortNameList[0];
                    String secondLetter = clientShortNameList[1];
                    String thirdLetter = clientShortNameList[2];
                    String fourthLetter = clientShortNameList[3];

                    System.debug('firstLetter value: ' + firstLetter);
                    System.debug('secondLetter value: ' + secondLetter);
                    System.debug('thirdLetter value: ' + thirdLetter);
                    System.debug('fourthLetter value: ' + fourthLetter);

                    Integer firstNumber = key.indexOf(firstLetter);
                    Integer secondNumber = key.indexOf(secondLetter);
                    Integer thirdNumber = key.indexOf(thirdLetter);
                    Integer fourthNumber = key.indexOf(fourthLetter);

                    System.debug('firstNumber value: ' + firstNumber);
                    System.debug('secondNumber value: ' + secondNumber);
                    System.debug('thirdNumber value: ' + thirdNumber);
                    System.debug('fourthNumber value: ' + fourthNumber);

                    // Look at the fourth number first and see if it is 25.  If so, increment the number to the left by 1.
                    if(fourthNumber == 25){
                        fourthNumber = 0;

                        // Look at the third number and see if it is 25.  If so, increment the number to the left by 1.
                        if(thirdNumber == 25){
                            thirdNumber = 0;

                            // Look at the second number and see if it is 25.  If so, increment the number to the left by 1.
                            if(secondNumber == 25){
                                secondNumber = 0;

                                firstNumber = firstNumber + 1;
                            } else{
                                secondNumber = secondNumber + 1;
                            }
                        } else{
                            thirdNumber = thirdNumber + 1;
                        }
                    } else{
                        fourthNumber = fourthNumber + 1;
                    }

                    System.debug('firstNumber after logic value: ' + firstNumber);
                    System.debug('secondNumber after logic value: ' + secondNumber);
                    System.debug('thirdNumber after logic value: ' + thirdNumber);
                    System.debug('fourthNumber after logic value: ' + fourthNumber);

                    firstLetter = keyList[firstNumber];
                    secondLetter = keyList[secondNumber];
                    thirdLetter = keyList[thirdNumber];
                    fourthLetter = keyList[fourthNumber];

                    String newClientShortName = firstLetter + secondLetter + thirdLetter + fourthLetter;

                    System.debug('newClientShortName after logic value: ' + newClientShortName);

                    clientShortName = newClientShortName;

                    acct.Client_Short_Name__c = clientShortName;
                }
            }
        }

        System.debug('newList value: ' + newList);
    }

    public static Account getMostRecentClientShortName(){
        Account mostRecentAcct;

        for(Account acct: [SELECT Client_Short_Name__c FROM Account WHERE Client_Short_Name_Length__c = 4 ORDER BY Client_Short_Name__c DESC LIMIT 1]){
            mostRecentAcct = acct;
        }

        System.debug('mostRecentAcct value: ' + mostRecentAcct);

        return mostRecentAcct;
    }
}