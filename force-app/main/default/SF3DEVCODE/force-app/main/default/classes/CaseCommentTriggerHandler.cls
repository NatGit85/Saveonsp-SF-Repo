/**********************************************************************************************************************************************************
* Name: CaseCommentTriggerHandler
* Created by Truenorth
-----------------------------------------------------------------------------------------------------------------------------------------------------------
* Purpose/Methods:/
* CaseComment trigger handler used to update related Cases with the Case Comment Count.
-----------------------------------------------------------------------------------------------------------------------------------------------------------
* Unit Test: CaseCommentTriggerHandlerTest
-----------------------------------------------------------------------------------------------------------------------------------------------------------
* History:
* VERSION   DEVELOPER NAME          DATE                DETAIL
* 1.0       Truenorth               01/05/2025          Initial creation. Updates the Case Comments and related Cases with the Case Comment Count and
*                                                       updated values.
**********************************************************************************************************************************************************/

public without sharing class CaseCommentTriggerHandler {
    public static void beforeInsertCaseCommentTriggerHandler(List<CaseComment> newList){
        updateCaseComments(newList);
    }

    public static void beforeUpdateCaseCommentTriggerHandler(List<CaseComment> newList, Map<Id, CaseComment> oldMap){
        updateCaseComments(newList);
    }

    public static void afterInsertCaseCommentTriggerHandler(List<CaseComment> newList){
        updateCases(newList);
    }

    public static void afterUpdateCaseCommentTriggerHandler(List<CaseComment> newList, Map<Id, CaseComment> oldMap){
        updateCases(newList);
    }

    public static void afterDeleteCaseCommentTriggerHandler(List<CaseComment> oldList, Map<Id, CaseComment> oldMap){
        updateCases(oldList);
    }

    public static void updateCaseComments(List<CaseComment> newList){
        Set<Id> caseIds = new Set<Id>();
        Map<Id, Boolean> caseTypeIsSPAREscalation = new Map<Id, Boolean>();

        for(CaseComment cc: newList){
            if(cc.ParentId != null) {
                caseIds.add(cc.ParentId);
            }
        }

        System.debug('caseIds value: ' + caseIds);

        for(Case c: [SELECT Type FROM Case WHERE Id in :caseIds]){
            // Check if the Type is SPAR Escalation. If so, set IsPublished to TRUE.
            if(c.Type == Label.SPAR_Escalation_Case_Type){
                caseTypeIsSPAREscalation.put(c.Id, true);
            }
        }

        System.debug('caseTypeIsSPAREscalation value: ' + caseTypeIsSPAREscalation);

        for(CaseComment ccUpdate: newList){
            // Check if the Type is SPAR Escalation. If so, set IsPublished to TRUE.
            if(ccUpdate.ParentId != null) {
                if(caseTypeIsSPAREscalation.containsKey(ccUpdate.ParentId)){
                    ccUpdate.IsPublished = true;
                }
            }
        }
    }

    public static void updateCases(List<CaseComment> newList){
        Set<Id> caseIds = new Set<Id>();
        Map<Id, Integer> caseIdCaseCommentsCountMap = new Map<Id, Integer>();
        List<Case> updateCases = new List<Case>();

        for(CaseComment cc: newList){
            caseIds.add(cc.ParentId);
        }

        System.debug('caseIds value: ' + caseIds);

        // Query all of the existing Case Comments related to each Case and get the updated count.
        for(CaseComment cc2: [SELECT ParentId FROM CaseComment WHERE ParentId in :caseIds]){
            if(caseIdCaseCommentsCountMap.containsKey(cc2.ParentId)){
                Integer tempCount = caseIdCaseCommentsCountMap.get(cc2.ParentId);

                tempCount = tempCount + 1;

                caseIdCaseCommentsCountMap.put(cc2.ParentId, tempCount);
            } else{
                caseIdCaseCommentsCountMap.put(cc2.ParentId, 1);
            }
        }

        System.debug('caseIdCaseCommentsCountMap value: ' + caseIdCaseCommentsCountMap);

        // Get the current User's details so we can update fields on the Case based on the current User and their Type.
        User u = [SELECT FirstName, LastName, ContactId FROM User WHERE Id = :UserInfo.getUserId()];

        System.debug('u value: ' + u);

        for(Case c: [SELECT Case_Comment_Count__c, Last_Case_Comment_By__c, Last_Case_Comment_User_Type__c, Last_Case_Comment__c, Portal_Update_Received__c, Type FROM Case WHERE Id in :caseIdCaseCommentsCountMap.keySet()]){
            if(caseIdCaseCommentsCountMap.containsKey(c.Id)) {
                c.Case_Comment_Count__c = caseIdCaseCommentsCountMap.get(c.Id);
                c.Last_Case_Comment_By__c = u.FirstName + ' ' + u.LastName;
                c.Last_Case_Comment__c = System.now();

                // Check if this is a Community or Internal User.
                if(u.ContactId != null) {
                    // This is a Community User.
                    c.Last_Case_Comment_User_Type__c = Label.Last_Case_Comment_Portal_User_Type;
                    c.Portal_Update_Received__c = Label.Last_Case_Comment_Portal_Update_Received_Value;
                } else{
                    // This is a full license User.
                    c.Last_Case_Comment_User_Type__c = Label.Last_Case_Comment_Internal_User_Type;
                }

                updateCases.add(c);
            }
        }

        System.debug('updateCases value: ' + updateCases);

        update updateCases;
    }
}