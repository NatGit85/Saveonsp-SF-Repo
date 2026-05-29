/*********************************************************************************
* Name: PrescribedDrugController
* Created by Seven Points {Date Created 12/16/2020}
----------------------------------------------------------------------------------
* Purpose/Methods:/
* This is the controller for the custom lightning component to create new prescribed drug records based on a contact's associated Client account.
----------------------------------------------------------------------------------
* Unit Test: PrescribedDrugController_Test
----------------------------------------------------------------------------------
* History:
* VERSION   DEVELOPER NAME          DATE                DETAIL
* 1.0       Seven Points Cons.      12/16/2020          Initial creation
* 1.1       Truenorth               09/12/2025          Updated the logic to include current and future Client Drug Lists (SFT-3958)
* 1.2       Truenorth               11/05/2025          Updated the logic for how the Prescribed Drug's Client Drug Status and Enrollment Status are calculated in the LWC (SFT-4069)
* 1.3       Truenorth               12/01/2025          SFT-4102 Changed message in client status column when no match is found
* 1.4       Truenorth               12/22/2025          SFT-4121 Changed "Add New" button behavior to be inactive if client or member
*                                                       is inactive.  Add New button is set to inactive and a message is displayed
*                                                       notifying the user why the Add New buttin is inactive.  Also, changed
*                                                       ACTIVE status message to display max(end date) for the drug in the current
*                                                       and future CDL's on the client.
* 1.5        Truenorth              03/13/2026          SFT-4111 Change the Active date label to return 'ACTIVE' if max enddate is
*                                                       the evergreen date (12/31/2039), otherwise return 'ACTIVE [Term on mm/dd/yyyy]'
*
*********************************************************************************/
public without sharing class PrescribedDrugController {

    /**************************************************
    *   This method will return the current Prescribed Drugs registered to that user/contact in the system
    **************************************************/
    @AuraEnabled(cacheable=false)
    public static Map<String, Object> confirmActiveClient(String contactId) {
        Map<String, Object> result = new Map<String, Object>();
        result.put('isActive', false); // Default to disabled
        result.put('message', '');

        try {
            Contact c = [SELECT Id, Client__r.Client_Status__c FROM Contact WHERE Id = :contactId LIMIT 1];
            Boolean clientActive = (c.Client__r != null && c.Client__r.Client_Status__c == 'Active');

            List<Client_Member__c> activeMemberships = [
                SELECT Id FROM Client_Member__c 
                WHERE Member__c = :contactId AND Active__c = true 
                LIMIT 1
            ];
            Boolean memberActive = !activeMemberships.isEmpty();

            if (clientActive && memberActive) {
                result.put('isActive', true);
            } else if (!clientActive && !memberActive) {
                result.put('message', 'Client and member are inactive');
            } else if (!clientActive) {
                result.put('message', 'Client is inactive');
            } else if (!memberActive) {
                result.put('message', 'Member is inactive');
            }
        } catch (Exception e) {
            result.put('message', 'Error checking status');
        }
    return result;
    }

    /**************************************************
    *   This method will return the current Prescribed Drugs registered to that user/contact in the system
    **************************************************/
    @AuraEnabled
    public static List<Prescribed_Drug__c> loadExistingDrugs(String contactId, String userId, String singleRecordId) {
        List<Prescribed_Drug__c> presDrugs = new List<Prescribed_Drug__c>();
        Boolean isCommUser = false;

        if(String.isNotBlank(singleRecordId)) {
            presDrugs = [SELECT Id, Name, Drug__c, Drug__r.Name, Copay_Enrollment_Date__c, Enrollment_Status__c
                            FROM Prescribed_Drug__c
                            WHERE Id =: singleRecordId];
        } else {
            if(String.isBlank(contactId) && String.isNotBlank(userId)) {
                User u = [SELECT Id, ContactId FROM User WHERE Id =: userId];
                if(String.isNotBlank(u.ContactId)) {
                    contactId = u.ContactId;
                    isCommUser = true;
                }
            }

            if(String.isNotBlank(contactId)) {
                String rxQuery = 'SELECT Id, Name, Drug__c, Drug__r.Name, Copay_Enrollment_Date__c, Enrollment_Status__c FROM Prescribed_Drug__c WHERE Contact__c =: contactId';

                if(isCommUser == true) {
                    rxQuery += ' AND (Status__c = \'Active\' OR Status__c = null)';
                }

                rxQuery += ' ORDER BY Drug__r.Name ASC';

                for(Prescribed_Drug__c pd : Database.query(rxQuery)) {
                    presDrugs.add(pd);
                }
            }
        }

        return presDrugs;
    }

    /**************************************************
    *   This method will return the available Drug choices for a given Contact or User Id, based on the associated Client Account.
    **************************************************/
    @AuraEnabled
    public static List<DrugOption> getDrugChoices(String contactId, String userId) {
        List<DrugOption> options = new List<DrugOption>();
        Set<Id> formularyIds = new Set<Id>();
        Date todaysDate = System.today();

        if(String.isBlank(contactId) && String.isNotBlank(userId)) {
            User u = [SELECT Id, ContactId FROM User WHERE Id =: userId];
            if(String.isNotBlank(u.ContactId)) {
                contactId = u.ContactId;
            }
        }

        if(String.isNotBlank(contactId)) {
            //With the contact Id, first locate any prescribed drug records
            Set<Id> existingDrugIds = new Set<Id>();
            Id clientAcctId = null;

            for(Prescribed_Drug__c pd : [SELECT Id, Drug__c FROM Prescribed_Drug__c WHERE Contact__c =: contactId AND (Status__c = 'Active' OR Status__c = null)]) {
                existingDrugIds.add(pd.Drug__c);
            }

            // Get the Contact's Client Account Id, which will be used to get the related Client Drug Lists and their Formularies.
            for(Contact c: [SELECT Client__c FROM Contact WHERE Id = :contactId]){
                clientAcctId = c.Client__c;
            }

            System.debug('clientAcctId value: ' + clientAcctId);

            // Get the related Client Drug Lists and their Formularies.
            for(Client_Drug_List__c cdl: [SELECT Formulary__c, Name, Start_Date__c, End_Date__c, Status__c FROM Client_Drug_List__c WHERE Client_Account__c = :clientAcctId AND End_Date__c >= :todaysDate]){
                System.debug('cdl value: ' + cdl);

                formularyIds.add(cdl.Formulary__c);
            }

            System.debug('formularyIds value: ' + formularyIds);

            if(formularyIds.size() > 0) {
                //Last, with the formulary Id retrieved, get the list of Formulary Drugs and filter out any existing Drug Ids from earlier
                for(Formulary_Drug__c fd : [SELECT Id, Drug__c, Drug__r.Name FROM Formulary_Drug__c
                                                WHERE Formulary__c IN :formularyIds AND Drug__c NOT IN :existingDrugIds
                                                AND Effective_Start_Date__c <=: todaysDate AND Effective_End_Date__c >=: todaysDate
                                                ORDER BY Drug__r.Name ASC]) {
                    System.debug('fd value: ' + fd);

                    options.add(new DrugOption(fd.Drug__r.Name, fd.Drug__c));
                }
            }

            System.debug('existingDrugIds value: ' + existingDrugIds);
            System.debug('options value: ' + options);
        }

        return options;
    }

    /**************************************************
    *   This method will return the available Drug wrappers for a given Contact or User Id, based on the associated Client Account.
    **************************************************/
    @AuraEnabled
    public static List<DrugWrapper> getDrugWrappers(String contactId, String userId) {
        List<DrugWrapper> wrappers = new List<DrugWrapper>();
        Client_Drug_List__c currentCDL = new Client_Drug_List__c();
        Client_Drug_List__c futureCDL = new Client_Drug_List__c();
        Set<Id> formularyIds = new Set<Id>();
        Set<Id> drugIds = new Set<Id>();
        Boolean hasCurrentCDL = false;
        Boolean hasFutureCDL = false;
        Id clientAcctId = null;
        Date todaysDate = System.today();

        System.debug('contactId value: ' + contactId);
        System.debug('userId value: ' + userId);

        if(String.isBlank(contactId) && String.isNotBlank(userId)) {
            User u = [SELECT Id, ContactId FROM User WHERE Id =: userId];
            if(String.isNotBlank(u.ContactId)) {
                contactId = u.ContactId;
            }
        }

        if(String.isNotBlank(contactId)) {
            // Get the Contact's Client Account Id, which will be used to get the related Client Drug Lists and their Formularies.
            for(Contact c: [SELECT Client__c FROM Contact WHERE Id = :contactId]){
                clientAcctId = c.Client__c;
            }

            System.debug('clientAcctId value: ' + clientAcctId);

            // Get the related Client Drug Lists and their Formularies.
            for(Client_Drug_List__c cdl: [SELECT Formulary__c, Name, Start_Date__c, End_Date__c, Status__c FROM Client_Drug_List__c WHERE Client_Account__c = :clientAcctId AND End_Date__c >= :todaysDate]){
                System.debug('cdl value: ' + cdl);

                formularyIds.add(cdl.Formulary__c);

                if(cdl.Status__c == 'Active'){
                    // This is the current Client Drug List.
                    currentCDL = cdl;
                    hasCurrentCDL = true;
                }

                if(cdl.Start_Date__c > todaysDate){
                    // This is the future Client Drug List.
                    futureCDL = cdl;
                    hasFutureCDL = true;
                }
            }

            System.debug('formularyIds value: ' + formularyIds);
            System.debug('currentCDL value: ' + currentCDL);
            System.debug('futureCDL value: ' + futureCDL);

            // Get the Drug Ids for all Prescribed Drugs.
            for(Prescribed_Drug__c pd :[SELECT Id, Drug__c, Drug__r.Name, Contact__c, Enrollment_Status__c, Copay_Enrollment_Date__c FROM Prescribed_Drug__c WHERE Contact__c =: contactId]) {
                drugIds.add(pd.Drug__c);
            }

            System.debug('drugIds value: ' + drugIds);

            Map<Id, List<Formulary_Drug__c>> formularyMap = new Map<Id, List<Formulary_Drug__c>>(); //Key = Drug Id, List = Formulary Drug Entries for that Drug
            Map<Id, Set<Id>> currentFormularyIdsProductIdsMap = new Map<Id, Set<Id>>();
            Map<Id, Set<Id>> futureFormularyIdsProductIdsMap = new Map<Id, Set<Id>>();
            Map<String, String> formularyDrugIdsMap = new Map<String, String>();

            for(Formulary_Drug__c checkFD : [SELECT Id, Drug__c, Drug__r.Name, Effective_Start_Date__c, Effective_End_Date__c, Formulary__c
                                                FROM Formulary_Drug__c
                                                WHERE Formulary__c IN :formularyIds AND Drug__c IN :drugIds
                                                ORDER BY Drug__r.Name ASC, Effective_Start_Date__c ASC]) {
                String concatenatedIds = checkFD.Formulary__c + '' + checkFD.Drug__c;

                formularyDrugIdsMap.put(concatenatedIds, concatenatedIds);

                if(currentCDL.Formulary__c == checkFD.Formulary__c){
                    if(currentFormularyIdsProductIdsMap.containsKey(checkFD.Formulary__c)){
                        Set<Id> productIdsList = currentFormularyIdsProductIdsMap.get(checkFD.Formulary__c);

                        productIdsList.add(checkFD.Drug__c);

                        currentFormularyIdsProductIdsMap.put(checkFD.Formulary__c, productIdsList);
                    } else{
                        Set<Id> productIdsList = new Set<Id>();

                        productIdsList.add(checkFD.Drug__c);

                        currentFormularyIdsProductIdsMap.put(checkFD.Formulary__c, productIdsList);
                    }
                } else if(futureCDL.Formulary__c == checkFD.Formulary__c){
                    if(futureFormularyIdsProductIdsMap.containsKey(checkFD.Formulary__c)){
                        Set<Id> productIdsList = futureFormularyIdsProductIdsMap.get(checkFD.Formulary__c);

                        productIdsList.add(checkFD.Drug__c);

                        futureFormularyIdsProductIdsMap.put(checkFD.Formulary__c, productIdsList);
                    } else{
                        Set<Id> productIdsList = new Set<Id>();

                        productIdsList.add(checkFD.Drug__c);

                        futureFormularyIdsProductIdsMap.put(checkFD.Formulary__c, productIdsList);
                    }
                }
            }

            System.debug('formularyDrugIdsMap value: ' + formularyDrugIdsMap);
            System.debug('currentFormularyIdsProductIdsMap value: ' + currentFormularyIdsProductIdsMap);
            System.debug('futureFormularyIdsProductIdsMap value: ' + futureFormularyIdsProductIdsMap);

            for(Formulary_Drug__c fd: [SELECT Id, Drug__c, Drug__r.Name, Effective_Start_Date__c, Effective_End_Date__c, Formulary__c
                                            FROM Formulary_Drug__c
                                            WHERE Formulary__c IN :formularyIds AND Drug__c IN :drugIds
                                            ORDER BY Drug__r.Name ASC, Effective_Start_Date__c ASC]) {
                List<Formulary_Drug__c> tempFds = new List<Formulary_Drug__c>();
                Boolean drugExistsForCurrentFormulary = false;
                Boolean drugExistsForFutureFormulary = false;

                if(formularyMap.containsKey(fd.Drug__c)) {
                    tempFds = formularyMap.get(fd.Drug__c);
                }

                System.debug('fd.Drug__r.Name value: ' + fd.Drug__r.Name);
                System.debug('fd.Effective_Start_Date__c value: ' + fd.Effective_Start_Date__c);
                System.debug('fd.Effective_End_Date__c value: ' + fd.Effective_End_Date__c);
                System.debug('currentCDL.Start_Date__c value: ' + currentCDL.Start_Date__c);
                System.debug('currentCDL.End_Date__c value: ' + currentCDL.End_Date__c);
                System.debug('futureCDL.Start_Date__c value: ' + futureCDL.Start_Date__c);
                System.debug('futureCDL.End_Date__c value: ' + futureCDL.End_Date__c);

                if(currentFormularyIdsProductIdsMap.containsKey(currentCDL.Formulary__c)){
                    Set<Id> productIdsList = currentFormularyIdsProductIdsMap.get(currentCDL.Formulary__c);

                    // Go through the list of Drug Ids for this Formulary and see if a match is found.
                    for(Id drugId: productIdsList){
                        if(fd.Drug__c == drugId){
                            // This Drug exists for this Formulary, so a match was found.
                            drugExistsForCurrentFormulary = true;
                        }
                    }
                }

                if(futureFormularyIdsProductIdsMap.containsKey(futureCDL.Formulary__c)){
                    Set<Id> productIdsList = futureFormularyIdsProductIdsMap.get(futureCDL.Formulary__c);

                    // Go through the list of Drug Ids for this Formulary and see if a match is found.
                    for(Id drugId: productIdsList){
                        if(fd.Drug__c == drugId){
                            // This Drug exists for this Formulary, so a match was found.
                            drugExistsForFutureFormulary = true;
                        }
                    }
                }

                String concatenatedIds = fd.Formulary__c + '' + fd.Drug__c;

                System.debug('concatenatedIds value: ' + concatenatedIds);
                System.debug('fd.Drug__r.Name value: ' + fd.Drug__r.Name);
                System.debug('drugExistsForCurrentFormulary value: ' + drugExistsForCurrentFormulary);
                System.debug('drugExistsForFutureFormulary value: ' + drugExistsForFutureFormulary);

                //if(hasCurrentCDL & fd.Formulary__c != currentCDL.Formulary__c & formularyDrugIdsMap.containsKey(concatenatedIds)){
       /*         if(hasCurrentCDL & drugExistsForCurrentFormulary){
                    System.debug('hasCurrentCDL value: ' + hasCurrentCDL);

                    if(fd.Formulary__c != currentCDL.Formulary__c){
                        fd.Effective_Start_Date__c = currentCDL.Start_Date__c;
                        fd.Effective_End_Date__c = currentCDL.End_Date__c;
                    }
                } else if(hasFutureCDL & !drugExistsForCurrentFormulary & drugExistsForFutureFormulary){
                    System.debug('hasFutureCDL value: ' + hasFutureCDL);

                    // Use the Future Client Drug List dates if a Current Client Drug List does not have the current Drug__c
                    // If the Formulary Drug Effective Start Date is before the Client Drug List Start Date, then use the Client Drug List Start Date
                    // If the Formulary Drug Effective Start Date is after the Client Drug List Start Date, then use the Formulary Drug Effective Start Date
                    if(fd.Formulary__c != futureCDL.Formulary__c) {
                        if (fd.Effective_Start_Date__c < futureCDL.Start_Date__c) {
                            fd.Effective_Start_Date__c = futureCDL.Start_Date__c;
                        }

                        if (fd.Effective_End_Date__c <= fd.Effective_Start_Date__c) {
                            fd.Effective_End_Date__c = futureCDL.End_Date__c;
                        }
                    }
                }
     */
                System.debug('fd.Effective_Start_Date__c value: ' + fd.Effective_Start_Date__c);
                System.debug('fd.Effective_End_Date__c value: ' + fd.Effective_End_Date__c);

                tempFds.add(fd);

                formularyMap.put(fd.Drug__c, tempFds);
            }

            System.debug('formularyMap value: ' + formularyMap);
            System.debug('formularyMap.size() value: ' + formularyMap.size());

            for(Prescribed_Drug__c pd : [SELECT Id, Drug__c, Drug__r.Name, Contact__c, Enrollment_Status__c, Copay_Enrollment_Date__c
                                            FROM Prescribed_Drug__c
                                            WHERE Contact__c =: contactId]) {
                wrappers.add(new DrugWrapper(pd, computeFormularyStatus(pd.Drug__c, contactId, formularyMap, System.today())));
            }
        }

        System.debug('wrappers value: ' + wrappers);

        return wrappers;
    }

    @AuraEnabled
    public static String getFormularyStatus(String drugId, String contactId) {
    Date todaysDate = System.today();

    if (String.isBlank(drugId) || String.isBlank(contactId)) {
        return 'Not available in client drug list';
    }

    Id clientAcctId = null;
    Set<Id> formularyIds = new Set<Id>();

    // 1) Align with getDrugWrappers: Get Client directly from Contact
    // The previous code was failing here because it relied on Client_Member__c
    for(Contact c : [SELECT Client__c FROM Contact WHERE Id = :contactId LIMIT 1]) {
        clientAcctId = c.Client__c;
    }

    if (clientAcctId == null) {
        return 'Not available in client drug list';
    }

    // 2) Get related Client Drug Lists and their Formularies
    for (Client_Drug_List__c cdl : [
        SELECT Formulary__c, Start_Date__c, End_Date__c, Status__c
        FROM Client_Drug_List__c
        WHERE Client_Account__c = :clientAcctId
          AND End_Date__c >= :todaysDate
    ]) {
        formularyIds.add(cdl.Formulary__c);
    }

    if (formularyIds.isEmpty()) {
        return 'Not available in client drug list';
    }

    // 3) Build the formulary map for JUST this searched drug
    Map<Id, List<Formulary_Drug__c>> formularyMap = new Map<Id, List<Formulary_Drug__c>>();
    
    List<Formulary_Drug__c> fdList = [
        SELECT Id, Drug__c, Effective_Start_Date__c, Effective_End_Date__c, Formulary__c
        FROM Formulary_Drug__c
        WHERE Formulary__c IN :formularyIds
          AND Drug__c = :drugId
        ORDER BY Effective_Start_Date__c ASC
    ];

    if (fdList.isEmpty()) {
        return 'Not available in client drug list';
    }

    formularyMap.put(drugId, fdList);

    // 4) Delegate to computeFormularyStatus
    return computeFormularyStatus(drugId, contactId, formularyMap, todaysDate);
    }

    @AuraEnabled
    public static String computeFormularyStatus(String drugId, String contactId, Map<Id, List<Formulary_Drug__c>> formulary, Date effectiveDate) {
        String formularyStatus = 'Not available in client drug list'; 
        Boolean activeFound = false;
        Date earliestFutureDate = null;
        Date latestTermDate = null;
        Date maxEndDate = null; // Track the absolute furthest end date for Active drugs

        if(formulary.containsKey(drugId)) {
            List<Formulary_Drug__c> drugSegments = formulary.get(drugId);

            // 1. First Pass: Check if the drug is ACTIVE today and find the MAX end date
            for(Formulary_Drug__c fd : drugSegments) {
                // Is it active now? (Started today or earlier AND ends today or later)
                if(fd.Effective_Start_Date__c <= effectiveDate && (fd.Effective_End_Date__c == null || fd.Effective_End_Date__c >= effectiveDate)) {
                    activeFound = true;
                    
                    // Update maxEndDate if this segment ends later than the current max
                    if (fd.Effective_End_Date__c != null && (maxEndDate == null || fd.Effective_End_Date__c > maxEndDate)) {
                        maxEndDate = fd.Effective_End_Date__c;
                    }
                }
            }

            // 2. Second Pass: If Active, check if there are overlapping or future contiguous segments to extend maxEndDate
            if (activeFound) {
                for(Formulary_Drug__c fd : drugSegments) {
                    if (fd.Effective_End_Date__c != null && (maxEndDate == null || fd.Effective_End_Date__c > maxEndDate)) {
                        maxEndDate = fd.Effective_End_Date__c;
                    }
                }
                
                String datePart = (maxEndDate != null) ? ' [Term on ' + UtilityClass.generateDateString(maxEndDate) + ']' : '';

                // If the end date is the Evergreen date 12/31/2039, treat it as indefinitely active
                if (maxEndDate == Date.newInstance(2039, 12, 31)) {
                  return 'ACTIVE';
                }

                return 'ACTIVE' + datePart;  
                
            }

            // 3. Fallback: If NOT active, check for FUTURE or TERMED (as per your existing logic)
            for(Formulary_Drug__c fd : drugSegments) {
                if(fd.Effective_Start_Date__c > effectiveDate) {
                    if (earliestFutureDate == null || fd.Effective_Start_Date__c < earliestFutureDate) {
                        earliestFutureDate = fd.Effective_Start_Date__c;
                    }
                } else if (fd.Effective_End_Date__c < effectiveDate) {
                    if (latestTermDate == null || fd.Effective_End_Date__c > latestTermDate) {
                        latestTermDate = fd.Effective_End_Date__c;
                    }
                }
            }

            if (earliestFutureDate != null) {
                formularyStatus = 'FUTURE [Avail. on ' + UtilityClass.generateDateString(earliestFutureDate) + ']';
            } else if (latestTermDate != null) {
                formularyStatus = 'TERMED [As of ' + UtilityClass.generateDateString(latestTermDate) + ']';
            }
        }

        return formularyStatus;
    }

    
    /**************************************************
    *   This method will create a new Prescribed Drug record with the provided Drug and Contact Id, then return the Prescribed Drug Id
    **************************************************/
    @AuraEnabled
    public static String insertPrescribedDrug(String drugId, String contactId, String userId) {
        String prescribedDrugId = null;

        if(String.isBlank(contactId) && String.isNotBlank(userId)) {
            User u = [SELECT Id, ContactId FROM User WHERE Id =: userId];
            if(String.isNotBlank(u.ContactId)) {
                contactId = u.ContactId;
            }
        }

        if(String.isNotBlank(drugId) && String.isNotBlank(contactId)) {
            Prescribed_Drug__c pd = new Prescribed_Drug__c(Contact__c=contactId, Drug__c=drugId, Status__c=null, Enrollment_Status__c='Pending Enrollment',
                    Copay_Enrollment_Date__c=null, Group_Id__c=null, Copay_Id__c=null, Copay_Bin__c=null,
                    Card_Type__c=null, Card_Number__c=null, Card_Security_Code__c=null);

            List<Prescribed_Drug__c> existingRx = [SELECT Id FROM Prescribed_Drug__c WHERE Contact__c=:pd.Contact__c AND Drug__c=:pd.Drug__c LIMIT 1];

            if(existingRx.size()==1) {
                pd.Id = existingRx[0].Id;
            }

            try {
                upsert pd;
                prescribedDrugId = pd.Id;
            } catch (exception e) {
                AuraHandledException exc = new AuraHandledException(UtilityClass.extractErrorDetails(e.getMessage()).escapeHtml4());
                exc.setMessage(UtilityClass.extractErrorDetails(e.getMessage()).escapeHtml4());
                throw exc;
            }
        }

        return prescribedDrugId;
    }

    /**************************************************
    *   This method will create a new Prescribed Drug record with the provided Drug and Contact Id, then return the Prescribed Drug Id
    **************************************************/
    @AuraEnabled
    public static void updatePrescribedDrugs(String drugListJson) {
        if(String.isNotBlank(drugListJson)) {
            List<Prescribed_Drug__c> drugs = (List<Prescribed_Drug__c>) JSON.deserialize(drugListJson, List<Prescribed_Drug__c>.class);

            if(drugs.size()>0) {
                try {
                    update drugs;
                } catch (exception e) {
                    AuraHandledException exc = new AuraHandledException(UtilityClass.extractErrorDetails(e.getMessage()).escapeHtml4());
                    exc.setMessage(UtilityClass.extractErrorDetails(e.getMessage()).escapeHtml4());
                    throw exc;
                }
            }
        }
    }

    /**************************************************
    *   This wrapper will hold the picklist choices when showing available Drugs to an end user
    **************************************************/
    public class DrugOption {
        @AuraEnabled public String drugLabel;
        @AuraEnabled public String drugValue;

        public DrugOption(String drugName, String drugId) {
            this.drugLabel = drugName;
            this.drugValue = drugId;
        }
    }

    public class DrugWrapper {
        @AuraEnabled public Prescribed_Drug__c drugRecord {get;set;}
        @AuraEnabled public Boolean hasRecordId {get;set;}
        @AuraEnabled public String formularyStatus {get;set;}

        public DrugWrapper(Prescribed_Drug__c drugParam, String formStatusParam) {
            this.drugRecord = drugParam;
            this.hasRecordId = !String.isBlank(this.drugRecord.Id);
            this.formularyStatus = formStatusParam;
        }
    }
}