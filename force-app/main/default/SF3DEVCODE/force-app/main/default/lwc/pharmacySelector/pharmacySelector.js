import { LightningElement, api, track } from 'lwc';
import { ShowToastEvent } from 'lightning/platformShowToastEvent';
import { NavigationMixin } from 'lightning/navigation';
import { RefreshEvent } from 'lightning/refresh';
import { notifyRecordUpdateAvailable } from 'lightning/uiRecordApi';
import getRxDetails from '@salesforce/apex/PharmacySelectorController.getPrescriptionDetails';
import getPharmacyOptions from '@salesforce/apex/PharmacySelectorController.getPharmacyOptions';
import doUpdateRx from '@salesforce/apex/PharmacySelectorController.savePrescribedDrug';
import checkActiveClientMembers from '@salesforce/apex/PharmacySelectorController.checkActiveClientMembers';

export default class PharmacySelector extends LightningElement {

    @api recordId;

    hasPharmacy = false;
    @track saveDisabled = false;
    selectedPharmacyLabel = '';
    selectedPharmacyId = '';
    @track rx = {};
    @track pharmChoices = [];

    startLoading = false;

    isToggleChecked = true;
    toggleValue = 'Network Pharmacy';
    pharmacyName = '';
    pharmacyPhone = '';
    pharmacyNameDisplay = '';
    pharmacyPhoneDisplay = '';
    showSpinner = true;
    showPharmacyForm = false;

    hasActiveClientMember = false;


    get showPharmacyFields(){
        return this.showPharmacyForm;// && !this.isToggleChecked;
    }
    get showErrorMsg(){
        return !this.showPharmacyForm && !this.isToggleChecked;
    }
    get showButtons(){
        return (this.isToggleChecked || (!this.isToggleChecked && this.showPharmacyForm));
    }

    handleToggleChange(event){
        this.isToggleChecked = !this.isToggleChecked;
        this.saveDisabled = true;

    }

    handleOutsidePharamacyInputChange(event){
        this.saveDisabled = true;
        this[event.target.dataset.which] = event.detail.value;
        console.log('this.pharmacyName && !this.pharmacyPhone'+this.pharmacyName+this.pharmacyPhone);
        if(this.pharmacyName && this.pharmacyPhone){
            this.saveDisabled = false;
        }
    }

    connectedCallback() {
        this.saveDisabled = true;
        this.getPrescriptionDetails();
        this.checkActiveClientMembersTemp();
    }

    checkActiveClientMembersTemp(){
        checkActiveClientMembers({recordId:this.recordId})
            .then(result => {
                this.hasActiveClientMember = result;
            })
            .catch(error => {
                // TODO Error handling
            });
    }

    @api
    getPrescriptionDetails() {
        this.showSpinner = true;
        getRxDetails({
            prescribedDrugId: this.recordId,
        })
        .then((result) => {
            console.log(result);
            this.rx=result;
            this.processPrescribedDrug();
            this.getPharmacyChoices();
        })
        .catch((error) => {
            const errorEvent = new ShowToastEvent({
                title: 'An Error Occurred',
                message: error.body.message,
                variant: 'error'
            });
            this.dispatchEvent(errorEvent);
            this.showSpinner = false;
        });
    }
    
    processPrescribedDrug() {
        let result = this.rx;
        if((result.Selected_Pharmacy__c != null && result.Selected_Pharmacy__c != '' && result.Selected_Pharmacy__c != undefined)
            || result.Outside_Pharmacy_Name__c
        ) {
            this.hasPharmacy = true;
        } else {
            this.hasPharmacy = false;
        }
        if(result.Outside_Pharmacy_Name__c){
            this.pharmacyNameDisplay = result.Outside_Pharmacy_Name__c;
        }
        if(result.Outside_Pharmacy_Phone__c){
            this.pharmacyPhoneDisplay = result.Outside_Pharmacy_Phone__c;
        }
        
        // if((result.Contact__c && result.Contact__r.Client__c && result.Contact__r.Client__r.Exception_Pharmacy__c == 'Yes-Open Network Pharmacy') || (result.Drug__c && result.Drug__r.Drug_Level_Outside_Pharmacy__c == 'Yes') || result.Open_Pharmacy_Fill_Allowed__c == true){
        //     this.showPharmacyForm = true;
        // }
        //if(this.pharmacyName && this.pharmacyPhone){
            //this.saveDisabled = false;
            //this.isToggleChecked = false;
        //}
    }

    getPharmacyChoices() {
        getPharmacyOptions({
            prescribedDrugId : this.recordId,
        })
        .then((results) => {
            this.pharmChoices = results;
            this.showSpinner = false;
        })
        .catch((error) => {
            const errorEvent = new ShowToastEvent({
                title: 'An Error Occurred',
                message: error.body.message,
                variant: 'error'
            });
            this.dispatchEvent(errorEvent);
            this.showSpinner = false;
        });
    }

    handlePharmacySelection(event) {
        if(event.detail.value !='Outside Pharmacy'){
            this.pharmacyName = '';
            this.pharmacyPhone = '';
            this.showPharmacyForm = false;
            this.selectedPharmacyId = event.detail.value;
            if(this.rx.Pharmacy__c != undefined && this.rx.Pharmacy__c != null && this.rx.Pharmacy__c != '') {
                if(this.selectedPharmacyId === this.rx.Pharmacy__c) {
                    this.saveDisabled = true;
                } else {
                    this.saveDisabled = false;
                }
            } else {
                this.saveDisabled = false;
            }
            this.selectedPharmacyLabel = 'Select ' + event.detail.label + ' as the Pharmacy';
        }else{
            this.selectedPharmacyId = '';
            this.pharmacyName = '';
            this.pharmacyPhone = '';
            this.showPharmacyForm = true;
        }
    }

    selectPharmacy() {
        this.saveDisabled = true;

        this.doPharmacySelection();
    }

    doPharmacySelection() {
        if(!this.isToggleChecked){
            if(!this.pharmacyName || !this.pharmacyPhone){
                const errorEvent = new ShowToastEvent({
                    title: 'Error',
                    message: 'Please fill required fields',
                    variant: 'error'
                });
                this.dispatchEvent(errorEvent);
                return;
            }
        }
        this.showSpinner = true;
        let tempObj = {
            prescribedDrugId : this.recordId,
            pharmacyId : this.selectedPharmacyId,
            outsidePharmacyName: this.pharmacyName,
            outsidePharmacyPhone: this.pharmacyPhone
        }
        doUpdateRx({
           inputString:JSON.stringify(tempObj)
        })
        .then(async (result) => {
            console.log(result);
            this.rx=result;
            this.processPrescribedDrug();
             await notifyRecordUpdateAvailable([{ recordId: this.recordId }]);
             this.dispatchEvent(new RefreshEvent());
            this.showSpinner = false;
        })
        .catch((error) => {
            const errorEvent = new ShowToastEvent({
                title: 'An Error Occurred',
                message: error.body.message,
                variant: 'error'
            });
            this.dispatchEvent(errorEvent);
            this.showSpinner = false;
        });
    }

    changePharmacy() {
        this.hasPharmacy = false;
        this.saveDisabled = true;
    }

    handleCancel() {
        this.saveDisabled = true;
        this.pharmacyName = '';
        this.pharmacyPhone = '';
        this.showPharmacyForm = false;
        this.processPrescribedDrug();
    }

    openPharmacy() {
        let pharmId = this.selectedPharmacyId;
        const pharmclickedevt = new CustomEvent('pharmclicked', {
            detail: { recordid: pharmId },
        });

        // Fire the custom event
        this.dispatchEvent(pharmclickedevt);
    }

    showToastMessage(title, message, variant, type) {
        let mode = 'dismissable';
        if(type != '' && type != null && type != undefined) {
            mode = type;
        }
        this.dispatchEvent(
            new ShowToastEvent({
            title: title,
            message: message,
            variant: variant,
            mode: mode
            }),
        );
    }
}