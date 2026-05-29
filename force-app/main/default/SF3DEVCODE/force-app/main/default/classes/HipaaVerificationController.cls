public with sharing class HipaaVerificationController {

    public class HipaaDataWrapper {
        @AuraEnabled public Contact contact;
        @AuraEnabled public List<Prescribed_Drug__c> prescribedDrugs;
    }

    @AuraEnabled(cacheable=true)
    public static HipaaDataWrapper getContactData(Id contactId) {
        if (String.isBlank(contactId)) {
            throw new AuraHandledException('Contact Id is required.');
        }

        HipaaDataWrapper result = new HipaaDataWrapper();

        result.contact = [
            SELECT FirstName, LastName, Birthdate,
                   MailingStreet, MailingCity, MailingPostalCode, HomePhone, MobilePhone,
                   Phone, Email, Cardholder_ID__c,
                   Third_party_Consent_Type__c, Third_party_Consent_Completed_Date__c,
                   Third_party_authorized_user__c, Third_party_Relationship__c,
                   Third_party_Authorized_User_2__c, Third_party_Relationship_2__c,
                   Third_party_Authorized_User_3__c, Third_party_Relationship_3__c
            FROM Contact
            WHERE Id = :contactId
            LIMIT 1
        ];

        result.prescribedDrugs = [
            SELECT Id, Drug__c, Drug__r.Name,
                   Selected_Pharmacy__c, Selected_Pharmacy__r.Name,
                   Pre_Go_Live_Pharmacy__c
            FROM Prescribed_Drug__c
            WHERE Contact__c = :contactId
        ];

        return result;
    }

    @AuraEnabled
    public static void createHipaaVerification(
        Id contactId,
        Boolean verified,
        Boolean failed,
        List<String> checkedFields,
        String callType,
        String callerSelection,
        Boolean hipaaAuthenticated,
        Boolean callerListed,
        Boolean consentToSpeak,
        String selectedPartyId,
        Boolean clearAllThirdParties,
        String selectedDrugName,
        String selectedPharmacyName,
        String status
    ) {
        if (contactId == null) {
            throw new AuraHandledException('Contact Id is required.');
        }

        Contact con = [
            SELECT FirstName, LastName, Birthdate,
                   MailingStreet, MailingCity, MailingPostalCode,
                   Phone, Email, Cardholder_ID__c, HomePhone, MobilePhone,
                   Third_party_Consent_Type__c, Third_party_Consent_Completed_Date__c,
                   Third_party_authorized_user__c, Third_party_Relationship__c,
                   Third_party_Authorized_User_2__c, Third_party_Relationship_2__c,
                   Third_party_Authorized_User_3__c, Third_party_Relationship_3__c
            FROM Contact
            WHERE Id = :contactId
            LIMIT 1
        ];

        // Derive pharmacy name from drug if not explicitly passed
        String pharmacyName = selectedPharmacyName;
        if (String.isBlank(selectedPharmacyName) && !String.isBlank(selectedDrugName)) {
            List<Prescribed_Drug__c> match = [
                SELECT Selected_Pharmacy__r.Name, Selected_Pharmacy__c, Pre_Go_Live_Pharmacy__c, Drug__r.Name
                FROM Prescribed_Drug__c
                WHERE Contact__c = :contactId
                AND Drug__r.Name = :selectedDrugName
                LIMIT 1
            ];
            if (!match.isEmpty()) {
                pharmacyName = match[0].Selected_Pharmacy__r != null
                    ? match[0].Selected_Pharmacy__r.Name
                    : match[0].Pre_Go_Live_Pharmacy__c;
            }
        }

        Hipaa_Verification__c record = new Hipaa_Verification__c();
        record.Member__c = contactId;
        record.Call_Type__c = callType;
        record.Caller_Selection__c = callerSelection;
        record.Verification_Date__c = System.today();

        // ✅ Set Status and HIPAA_Authenticated__c based on verification outcome
        if (verified == true) {
            record.Status__c = 'Verified';
        
            // ✅ Set HIPAA_Authenticated__c ONLY IF it's Internal Transfer and flag is true
            if (callerSelection == 'InternalTransfer' && hipaaAuthenticated == true) {
                record.HIPAA_Authenticated__c = true;
            }
        } else if (failed == true) {
            record.Status__c = 'Incomplete';
        }

        record.Caller_Listed_Authorized_User__c = callerListed;
        record.Consent_to_Speak_to_3rd_Party__c = consentToSpeak;

        record.First_and_Last_Name__c = con.FirstName + ' ' + con.LastName;
        record.Date_of_Birth__c = String.valueOf(con.Birthdate);
        record.Zip_Code__c = con.MailingPostalCode;
        record.Street_Address__c = con.MailingStreet;
        record.City__c = con.MailingCity;

        String combinedPhone = null;
        if (!String.isBlank(con.HomePhone) && !String.isBlank(con.MobilePhone)) {
            combinedPhone = con.HomePhone + '; ' + con.MobilePhone;
        } else if (!String.isBlank(con.HomePhone)) {
            combinedPhone = con.HomePhone;
        } else if (!String.isBlank(con.MobilePhone)) {
            combinedPhone = con.MobilePhone;
        }
        record.Phone_Number__c = combinedPhone;

        record.Email_Address__c = con.Email;
        record.Cardholder_ID__c = con.Cardholder_ID__c;

        if (!String.isBlank(selectedDrugName)) {
            record.Drug_Name__c = selectedDrugName;
        }

        if (!String.isBlank(pharmacyName) && checkedFields.contains('Pharmacy Name')) {
    record.Pharmacy_Name__c = pharmacyName;
}

        for (String field : checkedFields) {
            if (field == 'First and Last Name') record.First_and_Last_Name_Verified__c = true;
            else if (field == 'Date of Birth') record.Date_of_Birth_Verified__c = true;
            else if (field == 'Zip Code') record.Zip_Code_Verified__c = true;
            else if (field == 'Street Address') record.Street_Address_Verified__c = true;
            else if (field == 'City') record.City_Verified__c = true;
            else if (field == 'Phone Number') record.Phone_Number_Verified__c = true;
            else if (field == 'Email Address') record.Email_Address_Verified__c = true;
            else if (field == 'Cardholder ID') record.Cardholder_ID_Verified__c = true;
            else if (field == 'Pharmacy Name') record.Pharmacy_Name_Verified__c = true;
            else if (field.startsWith('Drug Name')) record.Drug_Name_Verified__c = true;
        }

        if (clearAllThirdParties) {
            record.Authorized_User__c = null;
            record.Authorized_User_2__c = null;
            record.Authorized_User_3__c = null;
        } else {
            if (selectedPartyId == '1') {
                record.Authorized_User__c = con.Third_party_authorized_user__c;
                if (con.Third_party_authorized_user__c != null) {
                    record.Authorized_User_Verified__c = true;
                }
            } else if (selectedPartyId == '2') {
                record.Authorized_User__c = con.Third_party_Authorized_User_2__c;
                if (con.Third_party_Authorized_User_2__c != null) {
                    record.Authorized_User_2_Verified__c = true;
                }
            } else if (selectedPartyId == '3') {
                record.Authorized_User__c = con.Third_party_Authorized_User_3__c;
                if (con.Third_party_Authorized_User_3__c != null) {
                    record.Authorized_User_3_Verified__c = true;
                }
            }
        }

        record.Consent_Type__c = con.Third_party_Consent_Type__c;

        insert record;
    }
}