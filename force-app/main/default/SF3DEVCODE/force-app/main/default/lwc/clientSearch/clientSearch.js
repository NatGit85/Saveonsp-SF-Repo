import { LightningElement, api, track } from 'lwc';
import { ShowToastEvent } from 'lightning/platformShowToastEvent';
import { NavigationMixin } from 'lightning/navigation';
import retrieveActiveMember from '@salesforce/apex/ClientSearchController.getActiveMember';
import executeClientSearch from '@salesforce/apex/ClientSearchController.doClientSearch';
import executeGroupSearch from '@salesforce/apex/ClientSearchController.doGroupSearch';
import executeDrugSearch from '@salesforce/apex/ClientSearchController.doDrugSearch';
import doCreateMember from '@salesforce/apex/ClientSearchController.doCreateMember';

export default class ClientSearch extends LightningElement {

    @api recordId;

    searchCriteria;
    @track searchResults = [];
    selectedClientId;
    selectedClientName;
    selectedFormularyId;
    groupIdCriteria;
    @track groupResults = [];
    drugSearchCriteria;
    @track drugResults = [];
    @track existingMember = {};

    addMemberLabel;

    startLoading = false;
    isExistingMember = false;
    isClientSelected = false;
    isClientExpanded = false;
    isGroupExpanded = false;
    tooManyClients = false;
    tooManyGroups = false;
    tooManyDrugs = false;
    allowCreate = false;
    createDisabled = false;

    clientColumns = [
        { label: 'Client Name', fieldName: 'nameUrl', type: 'url', typeAttributes: {label: {fieldName: 'clientName' }, tooltip: {fieldName: 'clientName'}} },
        { label: 'Status', fieldName: 'status'},
        { label: 'Go-Live Date', fieldName: 'goLiveDate', type: 'date-local' },
        { label: 'Enrollment Level', fieldName: 'enrollmentLevel'},
    ];
    groupColumns = [
        { label: 'Group Id', fieldName: 'nameUrl', type: 'url', typeAttributes: {label: {fieldName: 'groupName' }, tooltip: {fieldName: 'groupName'}} },
        { label: 'Type', fieldName: 'type'},
        { label: 'Effective Date', fieldName: 'effectiveDate', type: 'date-local' }
    ];
    drugColumns = [
        { label: 'Drug Name', fieldName: 'nameUrl', type: 'url', typeAttributes: {label: {fieldName: 'drugName' }, tooltip: {fieldName: 'drugName'}} },
        { label: 'Sign-Up Method', fieldName: 'signUpMethod'},
        //{ label: 'Payment Method', fieldName: 'paymentMethod'},
        { label: 'Effective Date', fieldName: 'effectiveDate'}
    ];

    @track selectedClient = {};

    connectedCallback() {
        this.getExistingClientMembers();
    }

    @api
    getExistingClientMembers() {
        this.isExistingMember = false;
        this.isClientSelected = false;
        this.isClientExpanded = false;
        this.isGroupExpanded = false;
        this.tooManyGroups = false;
        retrieveActiveMember({
            contactId : this.recordId
        })
        .then((results) => {
            if(results.length > 1) {
                this.isExistingMember = true;
                this.hasMoreThanOneActiveMember = true;
            } else if (results.length === 1) {
                this.isExistingMember = true;
                this.hasMoreThanOneActiveMember = false;
                this.existingMember = results[0];
                this.isClientSelected = true;
                this.selectedClientId = results[0].Client__c;
                this.selectedClientName = results[0].Client__r.Name;
                this.selectedFormularyId = results[0].Client__r.Client_Formulary__c;
                //this.doDrugSearch();
            } else {
                this.isExistingMember = false;
                this.hasMoreThanOneActiveMember = false;
            }
        })
        .catch((error) => {
            const errorEvent = new ShowToastEvent({
                title: 'An Error Occurred',
                message: error.body.message,
                variant: 'error'
            });
            this.dispatchEvent(errorEvent);
            this.startLoading = false;
        });
    }

    handleClientCriteriaChange(event) {
        this.searchCriteria = event.detail.value;
        this.doClientSearch();
    }

    doClientSearch() {
        //Placeholder to execute a SOSL based search for Client records based on the search string
        executeClientSearch({
            searchCriteria : this.searchCriteria
        })
        .then((results) => {
            if(results.length > 10) {
                this.tooManyClients = true;
            } else {
                this.tooManyClients = false;
            }
            let tempResults = [];
            for(let i = 0; i < Math.min(10, results.length); i++) {
                tempResults.push(results[i]);
            }

            this.searchResults = tempResults;
            this.isClientExpanded = true;
        })
        .catch((error) => {
            const errorEvent = new ShowToastEvent({
                title: 'An Error Occurred',
                message: error.body.message,
                variant: 'error'
            });
            this.dispatchEvent(errorEvent);
            this.startLoading = false;
        });
    }

    getClientSelectedRow(event) {
        const selectedRows = event.detail.selectedRows;
        for(let i = 0; i< selectedRows.length; i++) {
            this.selectedClientId = selectedRows[i].clientId;
        }

        if(this.selectedClientId != null && this.selectedClientId != undefined && this.selectedClientId != '') {
            for(let j = 0; j<this.searchResults.length; j++) {
                if(this.searchResults[j].clientId === this.selectedClientId) {
                    this.selectedClientName = this.searchResults[j].clientName;
                    this.addMemberLabel = 'Add Member for ' + this.selectedClientName;
                    this.selectedFormularyId = this.searchResults[j].formularyId;
                }
            }
            this.allowCreate = true;
            this.isClientSelected = true;
        } else {
            this.allowCreate = false;
            this.isClientSelected = false;
        }
        this.startLoading = true;
        this.doGroupSearch();
        //this.doDrugSearch();
    }

    handleGroupCriteriaChange(event) {
        this.groupIdCriteria = event.detail.value;
        this.doGroupSearch();
    }

    doGroupSearch() {
        //Placeholder to retrieve group IDs for the selected client
        executeGroupSearch({
            groupIdCriteria : this.groupIdCriteria,
            clientId : this.selectedClientId
        })
        .then((results) => {
            if(results.length > 10) {
                this.tooManyGroups = true;
            } else {
                this.tooManyGroups = false;
            }
            let tempResults = [];
            for(let i = 0; i < Math.min(10, results.length); i++) {
                tempResults.push(results[i]);
            }

            this.groupResults = tempResults;
            
            this.isGroupExpanded = true;
            this.startLoading = false;
        })
        .catch((error) => {
            const errorEvent = new ShowToastEvent({
                title: 'An Error Occurred',
                message: error.body.message,
                variant: 'error'
            });
            this.dispatchEvent(errorEvent);
            this.startLoading = false;
        });
    }

    doAddClientMember() {
        //Placeholder to add a new client member record for the selected Client and provided Contact
    }

    handleDrugCriteriaChange(event) {
        this.drugSearchCriteria = event.detail.value;
        this.doDrugSearch();
    }

    doDrugSearch() {
        //Placeholder to retrieve the drugs in the formulary for the specified client
        executeDrugSearch({
            drugSearchCriteria : this.drugSearchCriteria,
            formularyId : this.selectedFormularyId
        })
        .then((results) => {
            if(results.length > 10) {
                this.tooManyDrugs = true;
            } else {
                this.tooManyDrugs = false;
            }
            let tempResults = [];
            for(let i = 0; i < Math.min(10, results.length); i++) {
                tempResults.push(results[i]);
            }

            this.drugResults = tempResults;
            this.startLoading = false;
        })
        .catch((error) => {
            const errorEvent = new ShowToastEvent({
                title: 'An Error Occurred',
                message: error.body.message,
                variant: 'error'
            });
            this.dispatchEvent(errorEvent);
            this.startLoading = false;
        });
    }

    toggleClientExpansion() {
        this.isClientExpanded = !this.isClientExpanded;
    }

    toggleGroupExpansion() {
        this.isGroupExpanded = !this.isGroupExpanded;
    }

    openClient() {
        let clientId = this.selectedClientId;
        const clientclickedevt = new CustomEvent('clientclicked', {
            detail: { recordid: clientId },
        });

        // Fire the custom event
        this.dispatchEvent(clientclickedevt);
    }

    createNewMember() {
        this.createDisabled = true;
        doCreateMember({
            memberId : this.recordId,
            clientId : this.selectedClientId
        })
        .then((result) => {
            this.allowCreate = false;
            this.createDisabled = false;
            this.getExistingClientMembers();

            let contactid = this.recordId;
            const dorefreshparent = new CustomEvent('refreshparentab', {
                detail: { recordid: contactid },
            });

            // Fire the custom event
            this.dispatchEvent(dorefreshparent);
        })
        .catch((error) => {
            const errorEvent = new ShowToastEvent({
                title: 'An Error Occurred',
                message: error.body.message,
                variant: 'error'
            });
            this.dispatchEvent(errorEvent);
            this.createDisabled = false;
            this.startLoading = false;
        });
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