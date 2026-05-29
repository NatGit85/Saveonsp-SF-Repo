import { LightningElement, api, track } from 'lwc';
import { ShowToastEvent } from 'lightning/platformShowToastEvent';
import { NavigationMixin } from 'lightning/navigation';
import loadExistingDrugs from '@salesforce/apex/PrescribedDrugController.loadExistingDrugs';
import getDrugChoices from '@salesforce/apex/PrescribedDrugController.getDrugChoices';
import insertPrescribedDrug from '@salesforce/apex/PrescribedDrugController.insertPrescribedDrug';
import updatePrescribedDrugs from '@salesforce/apex/PrescribedDrugController.updatePrescribedDrugs';
import confirmActiveClient from '@salesforce/apex/PrescribedDrugController.confirmActiveClient';
import Id from '@salesforce/user/Id';

const columns = [
    { label: 'Prescription Name', fieldName: 'nameUrl', type: 'url', typeAttributes: {label: {fieldName: 'drugName' }} },
    { label: 'Enrollment Date', fieldName: 'copayEnrollmentDate', type: 'date-local'},
    { label: 'Enrollment Status', fieldName: 'enrollmentStatus' },
];

export default class PrescribedDrug extends NavigationMixin(LightningElement) {
    @api recordId;
    @api contId;
    @api isCommunity;

    @track activeStatusMessage = '';
    @track isAddButtonDisabled = true;
    @track existingPrescriptions = [];
    @track drugOptions = [];

    isModalOpen = false;
    isModalNew = false;
    isModalUpdate = false;
    isModalRemove = false;
    startLoading = false;
    blockContinue = false;
    showCommunityHeader = false;
    showInternalHeader = false;
    prescriptionColumns = columns;
    selectedDrugId = '';
    drugNames = '';
    userId = Id;

    // This getter controls the toggle between the "List" view and the "Record Detail" view
    get isPrescriptionRecord() {
        // If the ID starts with 003, we are on a Contact page, not a Prescription record page.
        return (this.recordId && !this.recordId.startsWith('003'));
    }

    connectedCallback() {
        console.log('DEBUG: Component connected');
        
        // 1. Identify context: If recordId is a Contact ID (starts with 003)
        if (this.recordId && this.recordId.startsWith('003')) {
            this.contId = this.recordId;
        } 
        
        console.log('DEBUG: Final Contact ID (contId): ', this.contId);
        console.log('DEBUG: System recordId: ', this.recordId);
        console.log('DEBUG: Is Prescription Detail View: ', this.isPrescriptionRecord);

        // Set Headers
        if (this.isCommunity === 'yes') {
            this.showCommunityHeader = true;
            this.showInternalHeader = false;
        } else {
            this.showCommunityHeader = false;
            this.showInternalHeader = true;
        }

        this.loadExisting();

        // Only run status check if we are in the "List" view (Contact page)
        if (this.contId && !this.isPrescriptionRecord) {
            this.checkActiveStatus();
        } else if (!this.contId && !this.isPrescriptionRecord) {
            this.activeStatusMessage = 'Error: No Contact context found.';
        }
    }

    checkActiveStatus() {
        console.log('DEBUG: Calling Apex confirmActiveClient with ID: ' + this.contId);
        confirmActiveClient({ contactId: this.contId })
            .then(result => {
                console.log('DEBUG: Apex Response: ', JSON.stringify(result));
                if (result) {
                    this.isAddButtonDisabled = !result.isActive;
                    this.activeStatusMessage = result.message || '';
                }
            })
            .catch(error => {
                console.error('DEBUG: Apex Error: ', error);
                this.activeStatusMessage = 'Error checking status';
            });
    }

    loadExisting() {
        loadExistingDrugs({ contactId: this.contId, userId: this.userId, singleRecordId: this.recordId })
            .then(result => {
                this.existingPrescriptions = result.map(rx => ({
                    id: rx.Id,
                    drugName: rx.Drug__r.Name,
                    copayEnrollmentDate: rx.Copay_Enrollment_Date__c,
                    enrollmentStatus: rx.Enrollment_Status__c,
                    nameUrl: '/' + rx.Id
                }));
            })
            .catch(error => {
                console.error('Error loading existing drugs', error);
            });
    }

    openModalNew() {
        this.isModalNew = true;
        this.isModalOpen = true;
        this.loadDrugChoices();
    }

    loadDrugChoices() {
        getDrugChoices({ contactId: this.contId, userId: this.userId })
            .then(result => {
                this.drugOptions = result.map(d => ({ label: d.drugLabel, value: d.drugValue }));
            });
    }

    handleDrugChange(event) {
        this.selectedDrugId = event.detail.value;
        this.blockContinue = !this.selectedDrugId;
    }

    closeModal() {
        this.isModalOpen = false;
        this.isModalNew = false;
    }

    showToastMessage(title, message, variant) {
        this.dispatchEvent(new ShowToastEvent({ title, message, variant }));
    }
}