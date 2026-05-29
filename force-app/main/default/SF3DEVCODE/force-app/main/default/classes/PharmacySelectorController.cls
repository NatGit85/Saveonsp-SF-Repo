/*********************************************************************************
* Name: PrescribedDrugController
* Created by Seven Points {Date Created 05/20/2021} 
----------------------------------------------------------------------------------
* Purpose/Methods:/ 
* This is the controller for the custom lightning component to search for and manage the selected Pharmacy on a prescribed drug
----------------------------------------------------------------------------------
* Unit Test: PharmacySelectorController_Test
----------------------------------------------------------------------------------  
* History:
* VERSION   DEVELOPER NAME          DATE                DETAIL
* 1.0       Seven Points Cons.      05/20/2021          Initial creation
*********************************************************************************/
public with sharing class PharmacySelectorController {
    
    /* **************************************************
    *   Public method exposed to the controller to retrieve details for a Prescribed Drug
    ************************************************** */
    @AuraEnabled
    public static Prescribed_Drug__c getPrescriptionDetails(String prescribedDrugId) {
        try {
            Prescribed_Drug__c rx = [SELECT Selected_Pharmacy__c, Selected_Pharmacy__r.Name, Outside_Pharmacy_Name__c, Outside_Pharmacy_Phone__c, Contact__c, Contact__r.Client__c, Contact__r.Client__r.Exception_Pharmacy__c,
                                                Drug__c, Drug__r.Drug_Level_Outside_Pharmacy__c, Open_Pharmacy_Fill_Allowed__c
                                        FROM Prescribed_Drug__c WHERE Id =: prescribedDrugId];
            System.debug('Prescribed Drug value: ' + rx);

            return rx;
        } catch (exception e) {
            AuraHandledException exc = new AuraHandledException(UtilityClass.extractErrorDetails(e.getMessage()).escapeHtml4());
            throw exc;
        }
    }

    /* **************************************************
    *   Public method exposed to the controller to retrieve available Pharmacy records for a Prescribed Drug
    ************************************************** */
    @AuraEnabled
    public static List<Option> getPharmacyOptions(String prescribedDrugId) {
        Map<String, String> mapChoices = getPharmacyChoices(prescribedDrugId);

        List<SelectOption> sOptions = new List<SelectOption>();
        for(String key:mapChoices.keySet()) {
            sOptions.add(new SelectOption(key, mapChoices.get(key)));
        }
        sOptions.sort();

        List<Option> options = new List<Option>();
        for(SelectOption op:sOptions) {
            options.add(new Option(op.getValue(), op.getLabel()));
        }
        return options;
    }

    @AuraEnabled
    public static Map<String, String> getPharmacyChoices(String prescribedDrugId) {
        Map<String, String> pharmacyChoices = new Map<String, String>();

        Prescribed_Drug__c pd = [SELECT Id, Contact__c, Contact__r.Client__r.Include_Accredo__c FROM Prescribed_Drug__c WHERE Id =: prescribedDrugId];

        System.debug('pd value: ' + pd);

        Boolean hasMultipleClients = false;
        Id clientId;

        for(Client_Member__c cm : [SELECT Id, Client__c FROM Client_Member__c WHERE Member__c =: pd.Contact__c AND Member__c != null AND Active__c = true]) {
            if(String.isBlank(clientId)) {
                clientId = cm.Client__c;
            } else {
                hasMultipleClients = true;
            }
        }

        System.debug('clientId value: ' + clientId);
        System.debug('hasMultipleClients value: ' + hasMultipleClients);

        if(String.isNotBlank(clientId)) {
            if(hasMultipleClients == false) {
                Boolean excludeAcreedo = false;

                // Only add the Acreedo Pharmacy if Include_Accredo__c == Yes.
                if(pd.Contact__r.Client__r.Include_Accredo__c != 'Yes') {
                    excludeAcreedo = true;
                }

                Account acreedoDefault = UtilityClass.getAcreedoRecord();

                if(!excludeAcreedo) {
                    pharmacyChoices.put(acreedoDefault.Name, acreedoDefault.Id);
                }

                System.debug('pd.Contact__r.Client__r.Include_Accredo__c value: ' + pd.Contact__r.Client__r.Include_Accredo__c);
                System.debug('pharmacyChoices value: ' + pharmacyChoices);

                Set<Id> setPharmacyNetworkId = new Set<Id>();
                Set<Id> setDeDuplicatePharmacyId = new Set<Id>();

                for(Client_Pharmacy__c cp : [SELECT Id, Pharmacy__c, Pharmacy__r.Name, Pharmacy_Network__c FROM Client_Pharmacy__c WHERE Client__c =: clientId]) {
                    if(cp.Pharmacy__c != null) {
                        if(excludeAcreedo && cp.Pharmacy__c == acreedoDefault.Id){
                            // Don't add the Acreedo Pharmacy.
                        } else{
                            pharmacyChoices.put(cp.Pharmacy__r.Name, cp.Pharmacy__c);
                            setDeDuplicatePharmacyId.add(cp.Pharmacy__c);
                        }
                    } else if(cp.Pharmacy_Network__c != null) {
                        setPharmacyNetworkId.add(cp.Pharmacy_Network__c);
                    }
                }

                System.debug('pharmacyChoices value: ' + pharmacyChoices);
                System.debug('setDeDuplicatePharmacyId value: ' + setDeDuplicatePharmacyId);
                System.debug('setPharmacyNetworkId value: ' + setPharmacyNetworkId);

                if(setPharmacyNetworkId.size() > 0) {
                    for(Pharmacy_in_Network__c junctionObj:[SELECT Id, Pharmacy__c, Pharmacy__r.Name
                                                                    FROM Pharmacy_in_Network__c WHERE Pharmacy_Network__c IN:setPharmacyNetworkId AND Pharmacy__c Not IN:setPharmacyNetworkId]) {
                        if(excludeAcreedo && junctionObj.Pharmacy__c == acreedoDefault.Id) {
                            // Don't add the Acreedo Pharmacy.
                        } else{
                            pharmacyChoices.put(junctionObj.Pharmacy__r.Name, junctionObj.Pharmacy__c);
                        }
                    }
                }

                // Add "Outside Pharmacy" to the end of the list.
                pharmacyChoices.put('Outside Pharmacy', 'Outside Pharmacy');

                System.debug('pharmacyChoices value: ' + pharmacyChoices);
                System.debug('pharmacyChoices.size() value: ' + pharmacyChoices.size());

                if(pharmacyChoices.size() == 0) {
                    AuraHandledException exc = new AuraHandledException('There are either no Client Pharmacies established for the related Client Account, or the Member has no active Client Members, so no pharmacy can be selected. Please contact your Salesforce Administrator if you have any questions.');
                    throw exc;
                } else {
                    return pharmacyChoices;
                }
            } else {
                //AuraHandledException exc = new AuraHandledException('This Member has more than 1 active Client Member record. Please adjust their Client Member records to continue.');
                //throw exc;

                return pharmacyChoices;
            }
        } else {
            //AuraHandledException exc = new AuraHandledException('This Member does not have an active Client Member. Please adjust their Client Member to continue.');
            //throw exc;

            return pharmacyChoices;
        }
    }

    /* **************************************************
    *   Public method exposed to the controller to update the Pharmacy for a Prescribed Drug
    ************************************************** */
    @AuraEnabled
    public static Prescribed_Drug__c savePrescribedDrug(String inputString) {
        try {
            Map<String,Object> inputMap = (Map<String,Object>)JSON.deserializeUntyped(inputString);
            String prescribedDrugId = inputMap.get('prescribedDrugId') != null ? String.valueOf(inputMap.get('prescribedDrugId')) : '';
            String pharmacyId = inputMap.get('pharmacyId') != null ? String.valueOf(inputMap.get('pharmacyId')) : null;
            String outsidePharmacyName = inputMap.get('outsidePharmacyName') != null ? String.valueOf(inputMap.get('outsidePharmacyName')) : '';
            String outsidePharmacyPhone = inputMap.get('outsidePharmacyPhone') != null ? String.valueOf(inputMap.get('outsidePharmacyPhone')) : '';
            
            Prescribed_Drug__c pd = new Prescribed_Drug__c(Id=prescribedDrugId);
            if (String.isNotBlank(pharmacyId)) {
    // Network Pharmacy (e.g., Accredo)
    pd.Selected_Pharmacy__c = pharmacyId;
    pd.Outside_Pharmacy_Name__c = null;
    pd.Outside_Pharmacy_Phone__c = null;
} else if (String.isNotBlank(outsidePharmacyName)) {
    // Outside Pharmacy
    // CRITICAL: Explicitly nullify the lookup so it doesn't stay 'Accredo'
    pd.Selected_Pharmacy__c = null; 
    pd.Outside_Pharmacy_Name__c = outsidePharmacyName;
    pd.Outside_Pharmacy_Phone__c = outsidePharmacyPhone;
}

update pd;

            pd = getPrescriptionDetails(pd.Id);
            return pd;
        } catch (exception e) {
            AuraHandledException exc = new AuraHandledException(UtilityClass.extractErrorDetails(e.getMessage()).escapeHtml4());
            throw exc;
        }
    }

    Class Option {
        @AuraEnabled public String label {get;set;}
        @AuraEnabled public String value {get;set;}
        public Option(String label, String value) {
            this.label = label;
            this.value = value;
        }
    }
    

    @AuraEnabled
    public static Boolean checkActiveClientMembers(String recordId){
        try {
            if(String.isNotBlank(recordId)){
            	List<Prescribed_Drug__c> pdList = [SELECT Id,Contact__c FROM Prescribed_Drug__c WHERE Id=:recordId];
            	if(pdList.size()>0){
                	List<Client_Member__c> cl = [SELECt Id FROM Client_Member__c WHERE Active__c = true AND Member__c=:pdList[0].Contact__c];
                	return cl.size()>0;
            	}
            }
            return false;
        } catch (Exception e) {
            throw new AuraHandledException(e.getMessage());
        }
    }
}