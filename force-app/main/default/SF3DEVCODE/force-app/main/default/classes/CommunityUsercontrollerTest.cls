/*********************************************************************************
* Name: CommunityUsercontrollerTest
* Created by Seven Points {Date Created 12/31/2020} 
----------------------------------------------------------------------------------
* Purpose/Methods:/ 
* This is the test class for the controller for the custom lightning component to manage a Community User profile.
----------------------------------------------------------------------------------  
* History:
* VERSION   DEVELOPER NAME          DATE                DETAIL
* 1.0       Seven Points Cons.      12/31/2020          Initial creation
* 1.1       SPC - PS                01/08/2020          Test coverage for language preference
*********************************************************************************/
@isTest
public with sharing class CommunityUsercontrollerTest {

    /**************************************************
    *   This method will stage necessary data for the test methods
    **************************************************/
    @testSetup
    private static void makeData(){
        List<User> users = TestDataFactory.stageCommunityUsers(1);
    }

    /**************************************************
    *   This method will assert behavior of the controller for a community user
    **************************************************/
    @isTest
    private static void testControllerCommunity() {
        User testCommUser = [SELECT Id, FirstName FROM User WHERE LastName LIKE 'MemberContactUpdated%' LIMIT 1];

        System.runAs(testCommUser) {
            //Assert wrapper attributes from loading
            CommunityUserController.commUser testWrapper = CommunityUserController.loadUser(testCommUser.Id);
            System.assertEquals(testWrapper.rec.Id, testCommUser.Id);
            System.assertEquals(testWrapper.allowEmails, true);

            CommunityUserController.commUser cm = new CommunityUserController.commUser();
        }

        System.runAs(testCommUser) {
            testCommUser.FirstName = 'ChangedName';
            User updatedUser = CommunityUserController.updateUser(JSON.serialize(testCommUser));
            System.assertEquals(updatedUser.FirstName, 'ChangedName');
        }

        System.runAs(testCommUser) {
            CommunityUserController.updateToggle(testCommUser.Id, 'Email', true, '');
            System.assertEquals([SELECT Id, Contact.HasOptedOutOfEmail FROM User WHERE Id=:testCommUser.Id].Contact.HasOptedOutOfEmail, true);
            System.assertEquals(CommunityUserController.loadUser(testCommUser.Id).allowEmails, false);
        }

        System.runAs(testCommUser) {
            CommunityUserController.updateToggle(testCommUser.Id, 'Language', false, 'German');
            System.assertEquals([SELECT Id, Contact.English_Primary_Language__c FROM User WHERE Id=:testCommUser.Id].Contact.English_Primary_Language__c, false);
            System.assertEquals([SELECT Id, Contact.Preferred_Language__c FROM User WHERE Id=:testCommUser.Id].Contact.Preferred_Language__c, 'German');
            System.assertEquals(CommunityUserController.loadUser(testCommUser.Id).englishPrimary, false);
        }
    }
}