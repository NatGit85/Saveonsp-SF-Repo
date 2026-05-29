/*********************************************************************************
* Name: FormController
* Created by Seven Points {Date Created 01/24/2020} 
----------------------------------------------------------------------------------
* Purpose/Methods:/ 
* This is the controller for the custom lightning component to create forms to be completed/used by end-users.
----------------------------------------------------------------------------------
* Unit Test: FormController_Test
----------------------------------------------------------------------------------  
* History:
* VERSION   DEVELOPER NAME          DATE                DETAIL
* 1.0       Seven Points Cons.      01/24/2020          Initial creation
*********************************************************************************/
public without sharing class FormController {

    private static String startFieldKey = 'startField';
    private static String completeFieldKey = 'completeField';
  
    /**************************
    *   This method is used to retrieve all settings for a given form name and object, based on the current user's language preference
    **************************/
    @AuraEnabled
    public static List<FormSettingWrapper> getFieldSettings(String formName, String objectApiName, String languageKey, Boolean includePdf){
        List<FormSettingWrapper> lstFieldSetting = new List<FormSettingWrapper>();
        for(Form_Field__mdt oFormField : [SELECT MasterLabel, Label, DeveloperName, Form_Name__c,
                                                Object_API_Name__c, Field_API_Name__c, Field_Order__c,
                                                File_Attribute__c, Language__c, Non_Field_Type__c, Required__c,
                                                SLDS_Column_Width__c, Instructional_Text__c, Header__c, Button_Label__c, Button_Field__c,
                                                Button_Pressed_Message__c, Exempt_Files__c, CSS_Class__c, PDF_Only__c
                                            FROM Form_Field__mdt
                                            WHERE Form_Name__c=:formName AND Object_API_Name__c=:objectApiName
                                                AND (Language__c =: languageKey OR Language__c = null)
                                            ORDER BY Field_Order__c ASC]) {
            if(includePdf == false && oFormField.PDF_Only__c == false || includePdf == true) {
                lstFieldSetting.add(new FormSettingWrapper(oFormField));
            }
            
        }

        return lstFieldSetting;
    }

    /**************************
    *   This method is used to find an existing record Id for the specified object, based on the provided Account, if one exists (otherwise returns null)
    **************************/
    @AuraEnabled
    public static Id getRecordId(String objectApiName, String accountId, String accountRelationship) {
        try {
            Id existingRecordId = null;

            if(String.isNotBlank(objectApiName) && String.isNotBlank(accountId) && String.isNotblank(accountRelationship)) {
                List<sObject> records = Database.query('SELECT Id FROM ' + objectApiName + ' WHERE ' + accountRelationship + ' = \'' + accountId + '\'');

                if(records.size() >= 1) {
                    existingRecordId = String.valueOf(records[0].get('Id'));
                }
            }

            return existingRecordId;
        } catch (Exception e) {
            throw new AuraHandledException(UtilityClass.extractErrorDetails(e.getMessage()).escapeHtml4());
        }
    }

    /**************************
    *   This method is used to retrieve files related to a given record with the specified attribute
    **************************/
    @AuraEnabled
    public static List<ContentDocumentLink> getUploadedFiles(String recordId, List<String> attributeValues){
        List<ContentDocumentLink> lstContentDocumentLink = new List<ContentDocumentLink>();
        if(String.isNotBlank(recordId) && String.isNotEmpty(recordId)
            && attributeValues.size() > 0) {

            for(ContentDocumentLink cdl : [SELECT Id, LinkedEntityId, ContentDocumentId, ContentDocument.Title,
                                            ContentDocument.CreatedDate, ContentDocument.CreatedBy.Name,
                                                ContentDocument.LatestPublishedVersionId, ContentDocument.LatestPublishedVersion.Form_Name_fileupload__c                      
                                        FROM ContentDocumentLink
                                        WHERE LinkedEntityId=:recordId 
                                            AND ContentDocument.LatestPublishedVersion.Form_Name_fileupload__c in: attributeValues
                                            ORDER BY ContentDocument.CreatedDate DESC]){
            lstContentDocumentLink.add(cdl);
            }   
        }
        return lstContentDocumentLink;
    }

    /**************************
    *   This method is used to delete the requested files based on the provided document Id.  It will return an updated list of records based on the record Id and attribute value
    **************************/
    @AuraEnabled
    public static List<ContentDocumentLink> deleteSingleFile(String documentId, String recordId, List<String> attributeValues){
        if(String.isNotBlank(documentId) && String.isNotEmpty(documentId)){
            ContentDocument oContentDocument = new ContentDocument(Id=documentId);
            delete oContentDocument;
        }
        //return getUploadedFiles(recordId, attributeValues);
        return new List<ContentDocumentLink>();
    }

    /**************************
    *   This method is used to stamp the PIPL record with the right date values based on the action taken by the community user
    **************************/
    @AuraEnabled
    public static void updateIntegrationTaskTracker(String accountId, String formName, Boolean isComplete) {
        
    }

    /**************************
    *   This method is used to stamp the PIPL record with the right date values based on the action taken by the community user
    **************************/
    @AuraEnabled
    public static Boolean checkSubmission(String accountId, String formName) {
       

        return false;
    }

    /**************************
    *   This method is used to trigger an update on a workflow field that will fire a conga automation once invoked by a user (through a button click, etc)
    **************************/
    @AuraEnabled
    public static void updateWorkflowField(String recordId, String buttonField, sObject existingRecord, String objectApiName) {
        if(String.isNotBlank(recordId) && String.isNotBlank(buttonField) && existingRecord <> null) {
            //The try/catch will bubble up errors associated with incorrect Object or Field API names
            try {
                sObject recToUpdate = existingRecord;
                sObject currentRec = Schema.getGlobalDescribe().get(objectApiName).newSObject();
                currentRec = Database.query('SELECT Id, ' + buttonField + ' FROM ' + objectApiName + ' WHERE Id = \'' + recordId + '\'');
                Boolean currentValueReset = false;

                Map<String, Schema.SObjectField> fieldMap = Schema.describeSObjects(new List<String>{objectApiName})[0].fields.getMap();
                String fieldType = String.valueOf(fieldMap.get(buttonField).getDescribe().getType());
                if (fieldType == 'STRING' || fieldType == 'TEXTAREA' || fieldType == 'PICKLIST') {
                    recToUpdate.put(buttonField, 'true');
                    if(String.valueOf(currentRec.get(buttonField)) == 'true') {
                        currentRec.put(buttonField, 'false');
                        currentValueReset = true;
                    }
                } else if (fieldType == 'BOOLEAN') {
                    recToUpdate.put(buttonField, true);
                    if(Boolean.valueOf(currentRec.get(buttonField)) == true) {
                        currentRec.put(buttonField, false);
                        currentValueReset = true;
                    }
                } else {
                    throw new AuraHandledException('Unsupported field type for workflow button press: ' + fieldType + '.  Supported types are: Checkbox, Long Text Area, Picklist, Text, or Text Area.');
                }

                if(currentValueReset == true) {
                    update currentRec;
                }
            
                update recToUpdate;
            } catch (exception e) {
                throw new AuraHandledException(UtilityClass.extractErrorDetails(e.getMessage()).escapeHtml4());
            }
        } else {
            throw new AuraHandledException('Required parameters are missing to process the workflow field: recordId ' + recordId + ' - buttonField ' + buttonField + ' - objectApiName ' + objectApiName);
        }
    }

    /**************************
    *   This method is used to return information about the community user, using a wrapper class, including the active PIP record for that user
    **************************/
    @AuraEnabled
    public static User getUserWrapper() {
        return [SELECT Id, Name, Email, ContactId, Contact.AccountId FROM User WHERE Id =: System.UserInfo.getUserId()];
    }

    /**************************
    *   This method is used to get the Account Id from any object, so long as the relationship field and object name are passed in, along with the existing record Id
    **************************/
    @AuraEnabled
    public static Id getAccountId(String recId, String accountFieldName, String objectApiName) {
        Id acctId = null;

        if(String.isNotBlank(recId) && String.isNotBlank(accountFieldName) && String.isNotBlank(objectApiName)) {
            for(sObject sobj : Database.query('SELECT ' + accountFieldName + ' FROM ' + objectApiName + ' WHERE Id = \'' + recId + '\'')) {
                acctId = String.valueOf(sobj.get(accountFieldName));
            }
        } else {
            throw new AuraHandledException('Required parameters are missing for account Id: recId ' + recId + ' - accountFieldName ' + accountFieldName + ' - objectApiName ' + objectApiName);
        }

        return acctId;
    }

    /**************************
    *   This wrapper class is used to pass back fields to display on the form to the community user, and indicate which field type should apply
    **************************/
    public class FormSettingWrapper {
        @AuraEnabled public Boolean isField {get;set;}
        @AuraEnabled public Boolean isFileUpload {get;set;}
        @AuraEnabled public Boolean isHorizontalLine {get;set;}
        @AuraEnabled public Boolean isInstructionalText {get;set;}
        @AuraEnabled public Boolean isSpacing {get;set;}
        @AuraEnabled public Boolean isWorkflowButton {get;set;}
        @AuraEnabled public Boolean isMergeField {get;set;}
        @AuraEnabled public Boolean isTable {get;set;}
        @AuraEnabled public Form_Field__mdt settingRecord {get;set;}

        public FormSettingWrapper(Form_Field__mdt rec) {
            this.settingRecord = rec;

            if(String.isBlank(rec.Non_Field_Type__c)) {
                this.isField = true;
            } else {
                Switch on rec.Non_Field_Type__c {
                    when 'File Upload' {
                        this.isFileUpload = true;
                    }
                    when 'Horizontal Line Top' {
                        this.isHorizontalLine = true;

                        if(String.isBlank(this.settingRecord.CSS_Class__c)) {
                            this.settingRecord.CSS_Class__c = '';
                        }
                        this.settingRecord.CSS_Class__c = 'slds-border_top ' + this.settingRecord.CSS_Class__c;
                    }
                    when 'Horizontal Line Bottom' {
                        this.isHorizontalLine = true;

                        if(String.isBlank(this.settingRecord.CSS_Class__c)) {
                            this.settingRecord.CSS_Class__c = '';
                        }
                        this.settingRecord.CSS_Class__c = 'slds-border_bottom ' + this.settingRecord.CSS_Class__c;
                    }
                    when 'Instructional Text' {
                        this.isInstructionalText = true;
                    }
                    when 'Spacing' {
                        this.isSpacing = true;
                    }
                    when 'Workflow Button' {
                        this.isWorkflowButton = true;
                    }
                    when 'Merge Field' {
                        this.isMergeField = true;
                    }
                    when 'Table Override' {
                        this.isTable = true;
                    }
                }
            }
        }
    }

    public sObject sObjectRecord {get;set;}
    public List<FormSettingWrapper> settings {get;set;}
    public String formName {get;set;}
    public Id recId {get;set;}
    public String objectApiName {get;set;}
    public String languagePreference {get;set;}

    public FormController() {
        formName = ApexPages.currentPage().getParameters().get('form');
        recId = ApexPages.currentPage().getParameters().get('id');
        objectApiName = ApexPages.currentPage().getParameters().get('object');
        languagePreference = ApexPages.currentPage().getParameters().get('language');
        String selectQuery = 'SELECT Id';
        settings = new List<FormSettingWrapper>();
        for(FormSettingWrapper settingWrap : FormController.getFieldSettings(formName, objectApiName, languagePreference, true)) {
            settings.add(settingWrap);
            if(String.isNotBlank(settingWrap.settingRecord.Field_API_Name__c)) {
                selectQuery += ', ' + settingWrap.settingRecord.Field_API_Name__c;
            }
        }

        if(selectQuery <> 'SELECT Id') {
            selectQuery += ' FROM ' + objectApiName + ' WHERE Id = \'' + recId + '\'';
            sObjectRecord = Database.query(selectQuery);
        }
    }

    @AuraEnabled
    public static void createPdfDocument(String formName, String objectApiName, String recordId, String languagePref) {
        PageReference pr = Page.formPdf;
        pr.getParameters().put('id', recordId);
        pr.getParameters().put('object', objectApiName);
        pr.getParameters().put('form', formName);
        pr.getParameters().put('language', languagePref);

        pr.setRedirect(true);

        Blob pdfBlob = Test.isRunningTest() == true ? Blob.valueOf('TEST') : pr.getContent();

        ContentVersion formCV = new ContentVersion(
            Title = formName,
            VersionData = pdfBlob,
            PathOnClient = formName + '.pdf'
        );
        insert formCV;

        ContentDocument cd = [SELECT Id FROM ContentDocument WHERE LatestPublishedVersionId =: formCV.Id];

        ContentDocumentLink cdl = new ContentDocumentLink(
            LinkedEntityId = recordId, ContentDocumentId = cd.Id,
            ShareType = 'I'
        );
        insert cdl;
    }

    @AuraEnabled
    public static void updateSubmittedDate(String objectApiName, String recordId, String submissionFieldApiName) {
        sObject o = Schema.getGlobalDescribe().get(objectApiName).newSObject();
        o.put('Id', recordId);
        String fieldType = String.valueOf(Schema.getGlobalDescribe().get(objectApiName).getDescribe().fields.getMap().get(submissionFieldApiName).getDescribe().getType());
        if(fieldType == 'DATE') {
            o.put(submissionFieldApiName, System.today());
        } else if (fieldType == 'DATETIME') {
            o.put(submissionFieldApiName, System.now());
        }

        update o;
    }
}