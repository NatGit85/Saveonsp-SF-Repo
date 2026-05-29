import { LightningElement, api, track } from 'lwc';
import { ShowToastEvent } from 'lightning/platformShowToastEvent';
import { NavigationMixin } from 'lightning/navigation';
import loadExistingDrugs from '@salesforce/apex/PrescribedDrugController.getDrugWrappers';
import loadFormularyStatus from '@salesforce/apex/PrescribedDrugController.getFormularyStatus';
import createNewDrug from '@salesforce/apex/PrescribedDrugController.insertPrescribedDrug';
import confirmClientStatus from '@salesforce/apex/PrescribedDrugController.confirmActiveClient';

export default class InternalPrescribedDrug extends NavigationMixin(LightningElement) {

    @api recordId;
    @track existingDrugIds = [];
    @track tableRows = [];
    @track activeStatusMessage = ''; // NEW: Holds the message from Apex

    startLoading = false;
    hasChanges = false;
    saveDisabled = false;
    tableRefresh = false;
    tableSaving = false;
    allRowsCommitted = false;
    disableNew = false;

    rowCount = 0;

    connectedCallback() {
        this.saveDisabled = true;
        this.getPrescribedDrugs();
        this.getClientStatus(false);
    }

    @api
    getPrescribedDrugs() {
        this.startLoading = true;
        this.allRowsCommitted = true;
        loadExistingDrugs({ contactId: this.recordId, userId: null})
        .then(results => {
            let drugIds = [];
            results.forEach(rx => {
                this.rowCount = this.rowCount + 1;
                drugIds.push(rx.drugRecord.Drug__c);
                rx.localIndex = this.rowCount
            });
            this.existingDrugIds = drugIds;
            this.tableRows = results;
            this.startLoading = false;
        })
        .catch(error => {
            let errorString = this.checkNotNullEmpty(error.body.message) === true ? error.body.message : error;
            this.showToastMessage('An Error Occurred', errorString, 'error', '');
            this.startLoading = false;
        });
    }

    @api
    getClientStatus(fromAddNew) {
        this.startLoading = true;
        confirmClientStatus({ contactId: this.recordId })
        .then(result => {
            // result is now a Map/Object: { isActive: boolean, message: string }
            this.disableNew = !result.isActive; 
            this.activeStatusMessage = result.message; 
            this.startLoading = false;

            if(result.isActive === true && fromAddNew === true) {
                this.addTableRow();
            } else if (result.isActive === false && fromAddNew === true) {
                // Use the message returned from Apex in the Toast for consistency
                const toastTitle = result.message ? result.message : 'Action Restricted';
                this.showToastMessage(toastTitle, 'Cannot add new drugs at this time.', 'error', '');
            }
        })
        .catch(error => {
            let errorString = this.checkNotNullEmpty(error.body.message) === true ? error.body.message : error;
            this.showToastMessage('An Error Occurred', errorString, 'error', '');
            this.startLoading = false;
        });
    }

    addRow() {
        this.getClientStatus(true);
    }

    addTableRow() {
        this.rowCount = this.rowCount + 1;
        let existingRows = [...this.tableRows]; // Use spread to ensure reactivity
        let newRow = {
            drugRecord: {
                Drug__c: ''
            },
            hasRecordId: false,
            formularyStatus: '',
            selectedResult: {},
            hasSelected: false,
            localIndex: this.rowCount
        };
        existingRows.push(newRow);
        this.tableRows = existingRows;
        this.allRowsCommitted = false;
    }

    removeTableRow(event) {
        let rowIndex = event.target.dataset.index;
        let existingRows = [...this.tableRows];
        let drugIdToRemove = existingRows[rowIndex].selectedResult.recordId;

        if(this.checkNotNullEmpty(drugIdToRemove) === true) {
            this.existingDrugIds = this.existingDrugIds.filter(entry => entry !== drugIdToRemove);
        }        

        existingRows.splice(rowIndex, 1);
        this.tableRows = existingRows;
        this.checkForChanges();
    }

    saveTableRow(event) {
        this.tableSaving = true;
        let rowIndex = event.target.dataset.index;
        let newDrugId = this.tableRows[rowIndex].selectedResult.recordId;

        this.startLoading = true;
        createNewDrug({ drugId: newDrugId, contactId: this.recordId, userId: null})
        .then(result => {
            let tempRows = [...this.tableRows];
            tempRows[rowIndex].drugRecord = {
                Drug__c: newDrugId,
                Id: result,
                Drug__r: { Name: tempRows[rowIndex].selectedResult.recordName }
            };
            tempRows[rowIndex].hasRecordId = true;
            tempRows[rowIndex].hasSelected = false;
            tempRows[rowIndex].selectedResult = {};
            this.tableRows = tempRows;
            this.tableSaving = false;
            this.doRecomputeFormularyStatus(newDrugId, rowIndex);
        })
        .catch(error => {
            this.tableSaving = false;
            let errorString = this.checkNotNullEmpty(error.body.message) === true ? error.body.message : error;
            this.showToastMessage('An Error Occurred', errorString, 'error', '');
            this.startLoading = false;
        });
    }

    doRecomputeFormularyStatus(drugId, tableIndex) {
        loadFormularyStatus({ drugId: drugId, contactId: this.recordId})
        .then(result => {
            let tempRows = [...this.tableRows];
            tempRows[tableIndex].formularyStatus = result;
            this.tableRows = tempRows;
            this.checkForChanges();
        })
        .catch(error => {
            let errorString = this.checkNotNullEmpty(error.body.message) === true ? error.body.message : error;
            this.showToastMessage('An Error Occurred', errorString, 'error', '');
        });
    }

    checkForChanges() {
        this.allRowsCommitted = !this.tableRows.some(row => row.hasRecordId === false);
    }

    openPrescribedDrug(event) {
        let prescribedId = event.target.dataset.rxId;
        this.dispatchEvent(new CustomEvent('prescribeclicked', {
            detail: { recordid: prescribedId },
        }));
    }

    handleSearchResult(event) {
        let incomingResult = event.detail.selectedResult;
        let rowIndex = incomingResult.rowIndex;

        let tempRows = [...this.tableRows];
        tempRows[rowIndex].selectedResult = incomingResult;
        tempRows[rowIndex].hasSelected = true;
        this.tableRows = tempRows;

        this.existingDrugIds = [...this.existingDrugIds, incomingResult.recordId];
        this.doRecomputeFormularyStatus(incomingResult.recordId, rowIndex);        
    }

    handleClearSearchResult(event) {
        let rowIndex = event.detail.selectedResult.rowIndex;
        let drugId = event.detail.selectedResult.recordId;

        this.existingDrugIds = this.existingDrugIds.filter(entry => entry !== drugId);

        let tempRows = [...this.tableRows];
        tempRows[rowIndex].formularyStatus = '';
        tempRows[rowIndex].selectedResult = {};
        tempRows[rowIndex].hasSelected = false;
        this.tableRows = tempRows;
    }

    checkNotNullEmpty(passedValue) {
        return (passedValue !== '' && passedValue !== null && passedValue !== undefined && passedValue.length !== 0);
    }

    showToastMessage(title, message, variant, type) {
        let mode = type || 'dismissable';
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