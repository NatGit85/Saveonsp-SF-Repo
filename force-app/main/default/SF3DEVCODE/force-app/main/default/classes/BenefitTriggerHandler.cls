public with sharing class BenefitTriggerHandler {
    public static void beforeInsertBenefitTriggerHandler(List<Benefit__c> newList){
        checkForDuplicates(newList);
    }

    public static void beforeUpdateBenefitTriggerHandler(List<Benefit__c> newList){
        checkForDuplicates(newList);
    }

    // Check to make sure there isn't an existing Benefit with an overlapping Service Offering Start/End Date.
    public static void checkForDuplicates(List<Benefit__c> newList){
        Set<Id> acctIds = new Set<Id>();
        Set<Id> benefitIds = new Set<Id>();
        Map<Id, List<Benefit__c>> acctIdsBenefitsMap = new Map<Id, List<Benefit__c>>();

        for(Benefit__c b: newList){
            if(b.Client_Account__c != null){
                if(b.Id != null) {
                    benefitIds.add(b.Id);
                }

                if(b.Id != b.Client_Account__c) {
                    acctIds.add(b.Client_Account__c);
                }
            }
        }

        System.debug('benefitIds value: ' + benefitIds);
        System.debug('acctIds value: ' + acctIds);

        // Get the Benefits related to each Account.
        for(Benefit__c currentBenefit: [SELECT Client_Account__c, Service_Offering__c, Service_Offering_Start_Date__c, Service_Offering_End_Date__c
                                            FROM Benefit__c
                                            WHERE Client_Account__c IN :acctIds AND Id NOT IN :benefitIds AND Benefit_Status__c = 'Active']){
            List<Benefit__c> benefits = new List<Benefit__c>();

            if(acctIdsBenefitsMap.get(currentBenefit.Client_Account__c) != null){
                benefits = acctIdsBenefitsMap.get(currentBenefit.Client_Account__c);

                benefits.add(currentBenefit);

                acctIdsBenefitsMap.put(currentBenefit.Client_Account__c, benefits);
            } else{
                benefits.add(currentBenefit);

                acctIdsBenefitsMap.put(currentBenefit.Client_Account__c, benefits);
            }
        }

        System.debug('acctIdsBenefitsMap value: ' + acctIdsBenefitsMap);

        // Compare the inserted or updated Benefit(s) with the existing Benefit(s) and make sure their dates do not overlap.
        for(Benefit__c checkBenefit: newList){
            Date newBenefitStartDate;
            Date newBenefitEndDate;

            if(acctIdsBenefitsMap.get(checkBenefit.Client_Account__c) != null){
                System.debug('acctIdsBenefitsMap.get(checkBenefit.Client_Account__c) value: ' + acctIdsBenefitsMap.get(checkBenefit.Client_Account__c));
                System.debug('checkBenefit.Service_Offering__c value: ' + checkBenefit.Service_Offering__c);
                System.debug('checkBenefit.Service_Offering_Start_Date__c value: ' + checkBenefit.Service_Offering_Start_Date__c);
                System.debug('checkBenefit.Service_Offering_End_Date__c value: ' + checkBenefit.Service_Offering_End_Date__c);

                // Set the Service_Offering_Start_Date__c to a temporary value in the past if it is blank.
                if(checkBenefit.Service_Offering_Start_Date__c == null){
                    newBenefitStartDate = Date.newInstance(1999, 1, 1);
                } else{
                    newBenefitStartDate = checkBenefit.Service_Offering_Start_Date__c;
                }

                // Set the Service_Offering_End_Date__c to a temporary value in the future if it is blank.
                if(checkBenefit.Service_Offering_End_Date__c == null){
                    newBenefitEndDate = Date.newInstance(2099, 12, 31);
                } else{
                    newBenefitEndDate = checkBenefit.Service_Offering_End_Date__c;
                }

                System.debug('newBenefitStartDate value: ' + newBenefitStartDate);
                System.debug('newBenefitEndDate value: ' + newBenefitEndDate);

                List<Benefit__c> benefitsList = acctIdsBenefitsMap.get(checkBenefit.Client_Account__c);

                // Loop through each Benefit and see if the current Benefit has the same Service Offering and a date that overlaps any of the existing Benefit(s).
                for(Benefit__c eb: benefitsList){
                    Date existingBenefitStartDate;
                    Date existingBenefitEndDate;

                    System.debug('eb.Service_Offering__c value: ' + eb.Service_Offering__c);
                    System.debug('eb.Service_Offering_Start_Date__c value: ' + eb.Service_Offering_Start_Date__c);
                    System.debug('eb.Service_Offering_End_Date__c value: ' + eb.Service_Offering_End_Date__c);

                    // Set the Service_Offering_Start_Date__c to a temporary value in the past if it is blank.
                    if(eb.Service_Offering_Start_Date__c == null){
                        existingBenefitStartDate = Date.newInstance(1999, 1, 1);
                    } else{
                        existingBenefitStartDate = eb.Service_Offering_Start_Date__c;
                    }

                    // Set the Service_Offering_End_Date__c to a temporary value in the future if it is blank.
                    if(eb.Service_Offering_End_Date__c == null){
                        existingBenefitEndDate = Date.newInstance(2099, 12, 31);
                    } else{
                        existingBenefitEndDate = eb.Service_Offering_End_Date__c;
                    }

                    System.debug('existingBenefitStartDate value: ' + existingBenefitStartDate);
                    System.debug('existingBenefitEndDate value: ' + existingBenefitEndDate);

                    if(checkBenefit.Service_Offering__c == eb.Service_Offering__c) {
                        if ((newBenefitStartDate >= existingBenefitStartDate && newBenefitStartDate <= existingBenefitEndDate) ||
                                (newBenefitEndDate >= existingBenefitStartDate && newBenefitEndDate <= existingBenefitEndDate) ||
                                (newBenefitStartDate < existingBenefitStartDate && newBenefitEndDate > existingBenefitEndDate)) {
                            // This Benefit's Service Offering and Service Offering Start/End Dates overlap an existing one, so throw an error.
                            checkBenefit.addError('A matching Benefit already exists with this Service Offering and overlapping Service Offering Start/End Date range. Please modify the existing one.');

                            System.debug('This is a duplicate.');
                        }
                    }
                }
            }
        }
    }
}