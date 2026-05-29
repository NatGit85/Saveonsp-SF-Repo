public with sharing class DrugAnnualMaxAdjustmentHandler {
    public static void afterInsertDrugAnnualMaxAdjustmentHandler(List<Drug_Annual_Max_Adjustment__c> newList){
        calculateDrugAnnualMaxAdjustments(newList);
    }

    public static void afterUpdateDrugAnnualMaxAdjustmentHandler(List<Drug_Annual_Max_Adjustment__c> newList){
        calculateDrugAnnualMaxAdjustments(newList);
    }

    // Calculate the Drug Annual Max Adjustments for each Client Account.
    public static void calculateDrugAnnualMaxAdjustments(List<Drug_Annual_Max_Adjustment__c> newList){
        Set<Id> drugIds = new Set<Id>();
        Map<Id, Drug_Annual_Max_Adjustment__c> drugIdsDAMAsCurrentYearMap = new Map<Id, Drug_Annual_Max_Adjustment__c>();
        Map<Id, Drug_Annual_Max_Adjustment__c> drugIdsDAMAsPriorYearMap = new Map<Id, Drug_Annual_Max_Adjustment__c>();
        List<Drug__c> drugsList = new List<Drug__c>();

        for(Drug_Annual_Max_Adjustment__c dama: newList){
            if(dama.Drug__c != null){
                drugIds.add(dama.Drug__c);
            }
        }

        System.debug('drugIds value: ' + drugIds);

        // Query all Drug Annual Max Adjustments related to each Drug.
        for(Drug_Annual_Max_Adjustment__c checkDAMA: [SELECT Category__c, Comments__c, Current_Annual_Max__c, Drug__c, Effective_Date__c
                                                        FROM Drug_Annual_Max_Adjustment__c
                                                        WHERE Drug__c in :drugIds AND Effective_Date__c != NULL ORDER BY Drug__c, Effective_Date__c DESC]){
            System.debug('checkDAMA value: ' + checkDAMA);

            Boolean thisYear = false;

            Integer todaysYear = System.today().year();
            Integer effectiveDatesYear = checkDAMA.Effective_Date__c.year();

            System.debug('todaysYear value: ' + todaysYear);
            System.debug('effectiveDatesYear value: ' + effectiveDatesYear);

            // If this Effective Date is for a future year, continue to the next Drug Annual Max Adjustment.
            if(todaysYear < effectiveDatesYear){
                continue;
            } else if(todaysYear == effectiveDatesYear){
                thisYear = true;
            }

            if(thisYear) {
                // This Drug Annual Max Adjustment's Effective Date is for this year.
                if (drugIdsDAMAsCurrentYearMap.get(checkDAMA.Drug__c) != null) {
                    Drug_Annual_Max_Adjustment__c tempDAMA = drugIdsDAMAsCurrentYearMap.get(checkDAMA.Drug__c);

                    System.debug('tempDAMA value: ' + tempDAMA);

                    if(checkDAMA.Effective_Date__c > tempDAMA.Effective_Date__c){
                        drugIdsDAMAsCurrentYearMap.put(checkDAMA.Drug__c, checkDAMA);
                    }
                } else {
                    drugIdsDAMAsCurrentYearMap.put(checkDAMA.Drug__c, checkDAMA);
                }
            } else{
                // This Drug Annual Max Adjustment's Effective Date is in a past year.
                if (drugIdsDAMAsPriorYearMap.get(checkDAMA.Drug__c) != null) {
                    Drug_Annual_Max_Adjustment__c tempDAMA = drugIdsDAMAsPriorYearMap.get(checkDAMA.Drug__c);

                    System.debug('tempDAMA value: ' + tempDAMA);

                    if(checkDAMA.Effective_Date__c > tempDAMA.Effective_Date__c){
                        drugIdsDAMAsPriorYearMap.put(checkDAMA.Drug__c, checkDAMA);
                    }
                } else {
                    drugIdsDAMAsPriorYearMap.put(checkDAMA.Drug__c, checkDAMA);
                }
            }
        }

        System.debug('drugIdsDAMAsCurrentYearMap value: ' + drugIdsDAMAsCurrentYearMap);
        System.debug('drugIdsDAMAsPriorYearMap value: ' + drugIdsDAMAsPriorYearMap);

        // Update the related Drugs.
        for(Drug__c drug: [SELECT Current_Year_Adjusted_Annual_Max__c, Current_Year_Category__c, Current_Year_Comment__c, Prior_Year_Adjusted_Annual_Max__c, Prior_Year_Category__c, Prior_Year_Comment__c
                            FROM Drug__c
                            WHERE Id in :drugIdsDAMAsCurrentYearMap.keySet() OR Id in :drugIdsDAMAsPriorYearMap.keySet()]){
            if(drugIdsDAMAsCurrentYearMap.get(drug.Id) != null){
                drug.Current_Year_Adjusted_Annual_Max__c = drugIdsDAMAsCurrentYearMap.get(drug.Id).Current_Annual_Max__c;
                drug.Current_Year_Category__c = drugIdsDAMAsCurrentYearMap.get(drug.Id).Category__c;
                drug.Current_Year_Comment__c = drugIdsDAMAsCurrentYearMap.get(drug.Id).Comments__c;
            }

            if(drugIdsDAMAsPriorYearMap.get(drug.Id) != null){
                drug.Prior_Year_Adjusted_Annual_Max__c = drugIdsDAMAsPriorYearMap.get(drug.Id).Current_Annual_Max__c;
                drug.Prior_Year_Category__c = drugIdsDAMAsPriorYearMap.get(drug.Id).Category__c;
                drug.Prior_Year_Comment__c = drugIdsDAMAsPriorYearMap.get(drug.Id).Comments__c;
            }

            drugsList.add(drug);
        }

        System.debug('drugsList value: ' + drugsList);

        // Update the Drugs with the Drug Annual Max Adjustment values.
        List<Database.SaveResult> sr = Database.update(drugsList, false);
    }
}