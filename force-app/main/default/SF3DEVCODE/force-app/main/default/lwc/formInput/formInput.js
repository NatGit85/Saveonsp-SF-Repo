import { LightningElement, track, api } from 'lwc';
import { ShowToastEvent } from 'lightning/platformShowToastEvent';
import { NavigationMixin } from 'lightning/navigation';
import getFieldSettings  from '@salesforce/apex/FormController.getFieldSettings';
import getUploadedFiles  from '@salesforce/apex/FormController.getUploadedFiles';
import deleteSingleFile  from '@salesforce/apex/FormController.deleteSingleFile';
import getUserWrapper  from '@salesforce/apex/FormController.getUserWrapper';
import getRecordId from '@salesforce/apex/FormController.getRecordId';
import setButtonField from '@salesforce/apex/FormController.updateWorkflowField';
import createPdf from '@salesforce/apex/FormController.createPdfDocument';
import stampSubmittedDate from '@salesforce/apex/FormController.updateSubmittedDate';

export default class FormInput extends NavigationMixin(LightningElement) {
    @api recordId;
    @api acctId;
    @api objectApiName;
    @api accountRelationshipField;
    @api formName;
    @api phaseNumber;
    @api taskNumber;
    @api nextTaskUrl;
    @api previousTaskUrl;
    @api pdfOnSubmission = false;
    @api submissionDateField;
    hasInitialized = false;

    formTitle = '';
    
    @track fieldSettings = [];
    @track uploadedFiles = [];

    @api startLoading = false;
    @api fileAttributesList = [];
    hasFiles = false;
    fileExemptList = []; //Used to track which field API name indicates files can be exempted/not required

    @track userWrap = {};
    submissionValuePairs = []; //List of Key-Value pairs for field API name and corresponding value to set

    userLanguageKey = '';
    onAccount = false;

    isSubmit = false; //Used to track if this should be submission or just save progress

    fileHeaderName = '';
    fileHeaderCreatedDate = '';
    fileHeaderCreatedBy = '';
    fileHeaderAction = '';
    fileLabelDownload = '';
    fileLabelDelete = '';
    saveLaterLabel = '';
    submitLabel = '';
    previousTaskLabel = '';
    restartLabel = '';
    nextTaskLabel = '';
    documentSuccessTitle = '';

    nextTask = false;
    previousTask = false;

    formSubmitted = false;

    connectedCallback() {
        console.log('received Id: ' + this.recordId);
        //this.recordId = '0015B000019Is71QAC';
        this.startLoading = true;

        //Load order should be:
        //1. Load the user wrapper to determine the user's Account Id and the Language preference
        //2. Load the field settings, incorporating the language preference for any text
        //3. Based on the Object Name, Account Relationship Field, and Account Id, look for an existing record to set the recordId
        //4. If a recordId is set, load files
        this.loadUserWrapper();
        //this.loadSettings();
    }

    handleSuccess(event) {
        
        console.log('success event: ' + JSON.stringify(event.detail));
        if(this.recordId === null || this.recordId === undefined || this.recordId === '') {
            this.recordId = event.detail.id;
        }

        if(this.isSubmit == true) {
            this.showToastMessage('Form successfully submitted!', null, 'success');
            //If generate PDF, call method
            this.doSubmissionSuccess();
        } else {
            this.showToastMessage('Form successfully saved!', null, 'success');
        }
        
        if(this.nextTask === true) {
            this.nextTaskUrl = this.nextTaskUrl.trim();
            this[NavigationMixin.Navigate]({
                type: 'comm__namedPage',
                attributes: {
                    pageName: this.nextTaskUrl,
                },
            });
        } else if(this.previousTask === true) {
            this[NavigationMixin.Navigate]({
                type: 'comm__namedPage',
                attributes: {
                    pageName: this.previousTaskUrl,
                },
            });
        } else {
            this.startLoading = false;
        }
        //this.showToastMessage('Record successfully updated!', 'The changes you made were saved.', 'success');
    }

    handleError(event) {
        this.startLoading = false;
        console.log('error event: ' + JSON.stringify(event.detail));
        let messageText = event.detail.detail;

        if(messageText === '' || messageText === undefined || messageText === null || messageText.length === 0) {
            messageText = 'Please scroll up to review fields highlighted with an error';
        }
        this.showToastMessage('An Error Occurred', messageText, 'error');
    }

    loadUserWrapper(){
        this.startLoading = true;
        getUserWrapper()
            .then(result => {
                this.userWrap = result;
                if(this.checkNotNullEmpty(result.ContactId)) {
                    this.acctId = result.Contact.AccountId;
                }
                this.userLanguageKey = 'en_US';
                this.formTitle = this.formName;
                this.fileHeaderName = 'File Name';
                this.fileHeaderCreatedDate = 'Created Date';
                this.fileHeaderCreatedBy = 'Created By';
                this.fileHeaderAction = 'Action';
                this.fileLabelDownload = 'Download';
                this.fileLabelDelete = 'Delete';
                this.submitLabel = 'Submit';
                this.previousTaskLabel = 'Previous Task';
                this.nextTaskLabel = 'Next Task';
                this.documentSuccessTitle = 'Document Generation Started';
            
                this.startLoading = false;

                this.loadSettings();                
            })
            .catch(error => {
                this.showToastMessage('An Error Occurred', error.body.message, 'error');
                this.startLoading = false;
            });

    }

    loadSettings(){
        this.startLoading = true;  
        let formNameToQuery = this.formName;
        let objectNameToQuery = this.objectApiName;
        let userLanguage = this.userLanguageKey;
        this.fileAttributesList = [];
        let includePdfItems = false;
        getFieldSettings({ formName: formNameToQuery, objectApiName: objectNameToQuery, languageKey: userLanguage, includePdf: includePdfItems})
            .then(result => {
                
                if(result != null && result != undefined){
                    for(let i=0; i<result.length; i++){
                        if(result[i].settingRecord.Non_Field_Type__c != null 
                                && result[i].settingRecord.Non_Field_Type__c != undefined
                                && result[i].settingRecord.Non_Field_Type__c == 'File Upload'
                                && result[i].settingRecord.File_Attribute__c != null
                                && result[i].settingRecord.File_Attribute__c != undefined){
                            result[i].uploadedFiles = [];
                            result[i].hasFiles = false;
                            this.fileAttributesList.push(result[i].settingRecord.File_Attribute__c);
                        }
                        
                        if(result[i].settingRecord.Exempt_Files__c === true) {
                            this.fileExemptList.push(result[i].settingRecord.Field_API_Name__c);
                        }

                        if(result[i].settingRecord.Non_Field_Type__c === 'Submission Value') {
                            let tempKeyValue = {};
                            tempKeyValue.key = result[i].settingRecord.Field_API_Name__c;
                            tempKeyValue.value = result[i].settingRecord.On_Submit_Value__c;
                            this.submissionValuePairs.push(tempKeyValue);
                        }
                    }
                }
                this.fieldSettings = result;
                this.startLoading = false;

                this.getExistingRecord();
                //this.checkFormSubmitted();
            })
            .catch(error => {
                this.showToastMessage('An Error Occurred', null, 'error');
                this.startLoading = false;
            });
    }

    getExistingRecord() {
        if(this.objectApiName === 'Account') {
            this.recordId = this.acctId;
            this.onAccount = true;

            //if(this.fileAttributeString != null && this.fileAttributeString != undefined){
            //    this.getFiles(this.fileAttributeString);
            //}
            //this.getFiles();
            this.hasInitialized = true;
        } else {
            //get new record Id
            this.startLoading = true;  
            this.onAccount = false;
            
            getRecordId({objectApiName: this.objectApiName, accountId: this.acctId, accountRelationship: this.accountRelationshipField})
                .then(result => {
                    this.recordId = result;
                    this.uploadedFiles = result;
                    this.startLoading = false;
                    this.hasInitialized = true;
                    //if(this.fileAttributeString != null && this.fileAttributeString != undefined){
                    //    this.getFiles(this.fileAttributeString);
                    //}
                    this.getFiles();
                })
                .catch(error => {
                    this.showToastMessage('An Error Occurred', null, 'error');
                    this.startLoading = false;
                });
        }
    }

    checkFormSubmitted() {
        this.startLoading = true;
            
        /*checkFormSubmission({accountId: this.acctId, formName: this.formName})
            .then(result => {
                this.formSubmitted = result;
                this.startLoading = false;
            })
            .catch(error => {
                this.showToastMessage('An Error Occurred', error.body.message, 'error');
                this.startLoading = false;
            });*/
    }

    getFilesAfterUpload(event){
        //this.getFiles(this.fileAttributeString);
        this.getFiles();
    }

    //getFiles(fileAttribute){
    getFiles() {
        this.startLoading = true;  
        let recordIdToQuery = this.recordId;
        getUploadedFiles({ recordId: recordIdToQuery, attributeValues: this.fileAttributesList})
            .then(result => {
                let settings = this.fieldSettings;

                for(let i=0; i<settings.length; i++) {
                    let fileAttribute = settings[i].settingRecord.File_Attribute__c;
                    if(fileAttribute != undefined && fileAttribute != '' && fileAttribute != null) {
                        settings[i].uploadedFiles = result.filter(file => file.ContentDocument.LatestPublishedVersion.Form_Name_fileupload__c === fileAttribute);
                        if(settings[i].uploadedFiles.length > 0) {
                            settings[i].hasFiles = true;
                        } else {
                            settings[i].hasFiles = false;
                        }
                    }
                }

                this.fieldSettings = settings;
                this.startLoading = false;
            })
            .catch(error => {
                this.showToastMessage('An Error Occurred', null, 'error');
                this.startLoading = false;
            });
    }

    deleteFile(event){
        this.startLoading = true;
        let recordIdToQuery = this.recordId;
        //let fileAttributeStringToDelete = this.fileAttributeString;
        deleteSingleFile({ documentId:event.currentTarget.dataset.fileid, 
                            recordId: recordIdToQuery, 
                            attributeValue: this.fileAttributesList})
            .then(result => {
                //this.uploadedFiles = result;
                this.startLoading = false;
                this.getFiles();
            })
            .catch(error => {
                this.showToastMessage('An Error Occurred', error.body.message, 'error');
                this.startLoading = false;
            });
    }

    navigateToFile(event){
        this.startLoading = true;
        window.open('/sfc/servlet.shepherd/document/download/'+event.currentTarget.dataset.cvid);
        
        /*this[NavigationMixin.Navigate]({
            type: 'standard__recordPage',
            attributes: {
                recordId: event.currentTarget.dataset.cvid,
                actionName: 'view',
            },
          })*/
        this.startLoading = false;
    }

    goToNext(event) {
        this.nextTask = true;
        this.previousTask = false;
        this.saveForLater(event);
    }

    goToPrevious(event) {
        this.previousTask = true;
        this.nextTask = false;
        this.saveForLater(event);
    }

    buttonPress(event) {
        this.startLoading = true;
        let bField = event.target.dataset.btnfield;

        var newObject = {'sobjectType':this.objectApiName};
        let activeRecordId = this.recordId;
        if(activeRecordId != null && activeRecordId != '' && activeRecordId != undefined){
            newObject['Id'] = activeRecordId;
        }

        const inputFields = this.template.querySelectorAll('lightning-input-field');

        if (inputFields) {
            inputFields.forEach(field => {
                newObject[field.fieldName] = field.value;
            });
        }        

        setButtonField({recordId: this.recordId, 
                        buttonField: bField, 
                        existingRecord: newObject,
                        objectApiName: this.objectApiName})
        .then(result => {
            let docMessage = '';
            for(var i = 0; i < this.fieldSettings.length; i++) {
                if(bField === this.fieldSettings[i].settingRecord.Button_Field__c) {
                    docMessage = this.fieldSettings[i].settingRecord.Button_Pressed_Message__c;
                }
            }
            this.showToastMessage(this.documentSuccessTitle, docMessage, 'success');
            this.startLoading = false;
        })
        .catch(error => {
            this.showToastMessage('An Error Occurred', error.body.message, 'error');
            this.startLoading = false;
        });
    }

    saveForLater(event){
        this.startLoading = true;
        this.isSubmit = false;
        
        event.preventDefault();       // stop the form from submitting

        this.template.querySelector('lightning-record-edit-form').submit();
    }

    submitForm(event) {
        this.startLoading = true;
        this.isSubmit = true;

        event.preventDefault();       // stop the form from submitting
        
        var newObject = {'sobjectType':this.objectApiName};

        let isFormValidated = true;
        const inputFields = this.template.querySelectorAll('lightning-input-field');
        let exemptValues = [];

        if (inputFields) {
            inputFields.forEach(field => {
                if(field.reportValidity()) {
                    if(this.fileExemptList.includes(field.fieldName)) {
                        if(field.value === true) {
                            exemptValues.push(field.fieldName);
                        }
                    }
                } else {
                    isFormValidated = false;
                }
            });
        }
        
        let errorMessage = 'Not all fields have been submitted';
        let settings = this.fieldSettings;
        let missingFiles = '';

        for(let i=0; i<settings.length; i++) {
            let fileAttribute = settings[i].settingRecord.File_Attribute__c;
            if(fileAttribute != undefined && fileAttribute != '' && fileAttribute != null) {
                if(settings[i].hasFiles === false && exemptValues.includes(settings[i].settingRecord.Field_API_Name__c) == false) {
                    isFormValidated = false;
                    errorMessage = 'Not all fields or files have been submitted';
                    if(missingFiles === '') {
                        missingFiles = fileAttribute;
                    } else {
                        missingFiles += ', ' + fileAttribute;
                    }
                }
            }
        }

        if(isFormValidated == true) {
            this.template.querySelector('lightning-record-edit-form').submit();
        } else {
            this.startLoading = false;
            this.isSubmit = false;

            if(missingFiles != '') {
                errorMessage += '. The following file(s) are missing: ' + missingFiles;
            }
            this.showToastMessage('Missing Required Information', errorMessage, 'error');
        }
    }

    doSubmissionSuccess() {
        this.startLoading = true;
        if(this.checkNotNullEmpty(this.submissionDateField) === true) {
            stampSubmittedDate({ objectApiName: this.objectApiName, recordId: this.recordId, submissionFieldApiName: this.submissionDateField,
                                additionalFieldValues: JSON.stringify(this.submissionValuePairs)})
            .then(result => {
                if(this.pdfOnSubmission === true) {
                    this.doCreatePdf();
                } else {
                    this.startLoading = false;
                }
            })
            .catch(error => {
                this.showToastMessage('An Error Occurred', error.body.message, 'error');
                this.startLoading = false;
            });
        }
    }

    doCreatePdf() {
        this.startLoading = true;
        createPdf({ formName: this.formName, objectApiName: this.objectApiName, recordId: this.recordId, languagePref: this.userLanguageKey})
            .then(result => {
                this.startLoading = false;
            })
            .catch(error => {
                this.showToastMessage('An Error Occurred', error.body.message, 'error');
                this.startLoading = false;
            });
    }

    restartForm() {
        this.startLoading = true;
        this.isSubmit = false;
    }

    checkNotNullEmpty(passedValue) {
        if(passedValue === '' || passedValue === null || passedValue === undefined) {
            return false;
        } else {
            return true;
        }
    }

    showToastMessage(title, message, variant) {
        this.dispatchEvent(
            new ShowToastEvent({
            title: title,
            message: message,
            variant: variant,
            }),
        );
    }

    

}