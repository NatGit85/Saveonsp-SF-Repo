public without sharing class CaseTriggerHandler {
    public static void beforeInsert(List<Case> casesList){
        updateCase(casesList, null);
    }

    public static void afterInsert(Set<Id> caseIds){
        List<Case> casesToUpdate = getCases(caseIds);

        getPrescribedDrug(casesToUpdate);
    }

    public static void beforeUpdate(List<Case> newList, Map<Id, Case> oldMap){
        updateCase(newList, oldMap);
        getPrescribedDrug(newList);
    }

    // Update some of the Case fields based on other lookups being populated.
    public static void updateCase(List<Case> newList, Map<Id, Case> oldMap){
        Set<Id> cdlClaimIds = new Set<Id>();
        Map<Id, Claim__c> cdlClaimsMap = new Map<Id, Claim__c>();

        for(Case c: newList){
            if(c.CDL_Claim__c != null) {
                cdlClaimIds.add(c.CDL_Claim__c);
            } else{
                // Only clear the Benefit and Client Account if the CDL Claim is changed from a value to null. Do not do this for inserts.
                if(!Trigger.isInsert) {
                    if(c.CDL_Claim__c != oldMap.get(c.Id).CDL_Claim__c) {
                        c.Benefit__c = null;
                        c.Client_Account__c = null;
                    }
                }
            }
        }

        for(Claim__c claim: [SELECT Benefit__c, Client_Name__c FROM Claim__c WHERE Id in :cdlClaimIds]){
            cdlClaimsMap.put(claim.Id, claim);
        }

        for(Case cUpdate: newList){
            if(cUpdate.CDL_Claim__c != null) {
                if (cdlClaimsMap.containsKey(cUpdate.CDL_Claim__c)) {
                    // Update the Benefit and Client Account with the values on the related CDL Claim.
                    cUpdate.Benefit__c = cdlClaimsMap.get(cUpdate.CDL_Claim__c).Benefit__c;
                    cUpdate.Client_Account__c = cdlClaimsMap.get(cUpdate.CDL_Claim__c).Client_Name__c;
                }
            }
        }
    }

    // Query the inserted Cases so they can be updated after the Case ID is available.
    public static List<Case> getCases(Set<Id> caseIds){
        List<Case> casesToUpdate = new List<Case>();

        for(Case c: [SELECT ContactId, Drug__c, Prescribed_Drug__c, Card_Number__c FROM Case WHERE Id in :caseIds]){
            casesToUpdate.add(c);
        }

        return casesToUpdate;
    }

    // See if there is a Prescribed Drug that matches the criteria and should be related to each Case.
    public static void getPrescribedDrug(List<Case> newList){
        Set<Id> contactIds = new Set<Id>();
        Set<Id> drugIds = new Set<Id>();
        Map<String, Id> casesMap = new Map<String, Id>();
        Map<Id, Prescribed_Drug__c> caseIdsPrescribedDrugsMap = new Map<Id, Prescribed_Drug__c>();
        List<Case> updateCases = new List<Case>();

        // Loop through each Case and see if there is a Prescribed Drug that should be related to each one.
        for(Case c: newList){
            if(c.ContactId != null) {
                contactIds.add(c.ContactId);
            }

            if(c.Drug__c != null) {
                drugIds.add(c.Drug__c);
            }

            if(c.ContactId != null && c.Drug__c != null) {
                casesMap.put(c.ContactId + '' + c.Drug__c, c.Id);
            }
        }

        System.debug('contactIds value: ' + contactIds);
        System.debug('drugIds value: ' + drugIds);
        System.debug('casesMap value: ' + casesMap);

        for(Prescribed_Drug__c pd: [SELECT Card_Number__c, Contact__c, Drug__c FROM Prescribed_Drug__c WHERE Contact__c in :contactIds AND Drug__c in :drugIds]){
            String contactDrugIdsString = pd.Contact__c + '' + pd.Drug__c;

            System.debug('pd value: ' + pd);
            System.debug('contactDrugIdsString value: ' + contactDrugIdsString);
            System.debug('casesMap.get(contactDrugIdsString) value: ' + casesMap.get(contactDrugIdsString));

            if(casesMap.get(contactDrugIdsString) != null) {
                caseIdsPrescribedDrugsMap.put(casesMap.get(contactDrugIdsString), pd);
            }
        }

        System.debug('caseIdsPrescribedDrugsMap value: ' + caseIdsPrescribedDrugsMap);

        for(Case c2: newList){
            // Update the Case's Prescribed Drug if a match was found.
            if(caseIdsPrescribedDrugsMap.get(c2.Id) != null){
                c2.Prescribed_Drug__c = caseIdsPrescribedDrugsMap.get(c2.Id).Id;
                c2.Card_Number__c = caseIdsPrescribedDrugsMap.get(c2.Id).Card_Number__c;

                // If this was triggered by an after insert, update these Cases.
                if(trigger.isAfter && trigger.isInsert){
                    updateCases.add(c2);
                }
            }
        }

        // If this was triggered by an after insert, update these Cases.
        if(updateCases.size() > 0){
            update updateCases;
        }
    }
}