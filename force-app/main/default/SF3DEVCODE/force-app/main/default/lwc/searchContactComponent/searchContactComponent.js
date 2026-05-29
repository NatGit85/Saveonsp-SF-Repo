import { LightningElement, track, api, wire } from 'lwc';
import searchContacts from '@salesforce/apex/CampaignBenefitController.searchContacts';
import addCampaignMembers from '@salesforce/apex/CampaignBenefitController.addCampaignMembers';
import getCampaignBenefit from '@salesforce/apex/CampaignBenefitController.getCampaignBenefit';
import { getPicklistValues, getObjectInfo } from 'lightning/uiObjectInfoApi';
import CONTACT_OBJECT from '@salesforce/schema/Contact';
import CONTACT_SOURCE_FIELD from '@salesforce/schema/Contact.Contact_Source__c';
import PATIENT_STATUS_FIELD from '@salesforce/schema/Contact.Patient_Status__c';
import { ShowToastEvent } from 'lightning/platformShowToastEvent';

export default class MultiselectAddcontacttoME extends LightningElement {
    @api clientId;

    _campaignId;
    @api
    get campaignId() {
        return this._campaignId;
    }
    set campaignId(value) {
        this._campaignId = value;
        this.isCampaignSelected = !!value;

        if (!this.benefitId && value) {
            this.loadBenefitId();
        }
    }

    @api benefitId;
    @api recordId;

    contacts = [];
    selectedContacts = [];
    contactSourceValues = [];
    patientStatusValues = [];
    isCampaignSelected = false;
    isLoading = false;
    errorMessage = '';

    lastNameOptions = [];
    filters = this.getDefaultFilters();

 // --- Table Columns (sortable) ---
    columns = [
        { label: 'Contact Name', fieldName: 'Name', sortable: true },
        { label: 'Benefit Name', fieldName: 'BenefitName', sortable: true },
        { label: 'Client Name', fieldName: 'ClientName', sortable: true }
    ];

 // --- Sorting State ---
    @track sortBy = 'Name';
    @track sortDirection = 'asc';

    connectedCallback() {
        if (!this._campaignId && this.recordId) {
            this._campaignId = this.recordId;
            this.isCampaignSelected = true;

            if (!this.benefitId) {
                this.loadBenefitId();
            }
        }
    }

    // --- Load Benefit ---
    async loadBenefitId() {
        if (!this._campaignId) return;

        try {
            const benefit = await getCampaignBenefit({ campaignId: this._campaignId });
            this.benefitId = benefit;
            console.log('Auto-loaded BenefitId:', this.benefitId);
        } catch (error) {
            console.error('Failed to auto-load BenefitId:', error);
        }
    }

    // --- Picklists ---
    @wire(getObjectInfo, { objectApiName: CONTACT_OBJECT })
    contactMetadata;

    @wire(getPicklistValues, { 
        recordTypeId: '$contactMetadata.data.defaultRecordTypeId', 
        fieldApiName: CONTACT_SOURCE_FIELD 
    })
    wiredContactSourceValues({ data, error }) {
        if (data) {
            this.contactSourceValues = data.values;
        } else if (error) {
            console.error('Contact Source Picklist Error', error);
        }
    }

    @wire(getPicklistValues, { 
        recordTypeId: '$contactMetadata.data.defaultRecordTypeId', 
        fieldApiName: PATIENT_STATUS_FIELD 
    })
    wiredPatientStatusValues({ data, error }) {
        if (data) {
            this.patientStatusValues = data.values;
        } else if (error) {
            console.error('Patient Status Picklist Error', error);
        }
    }

    // --- Search Contacts ---
    async searchContacts() {
        if (!this.isCampaignSelected) {
            this.errorMessage = 'Please select a campaign first.';
            return;
        }

        this.isLoading = true;
        this.errorMessage = '';

        const formattedGoLiveDate = this.formatDate(this.filters.goLiveDate);
        const formattedDrugAddDate = this.formatDate(this.filters.drugAddDate);

        const noFiltersSelected = 
            !this.filters.contactSource &&
            !formattedGoLiveDate &&
            !this.filters.patientStatus &&
            !formattedDrugAddDate &&
            !this.filters.lastName;

        try {
            const result = await searchContacts({
                contactSource: this.filters.contactSource,
                goLiveDate: formattedGoLiveDate,
                patientStatus: this.filters.patientStatus,
                drugAddDate: formattedDrugAddDate,
                lastName: this.filters.lastName,
                benefitId: this.benefitId,
                clientAccountId: this.clientId,
                campaignId: this._campaignId,
                fetchAllMembers: noFiltersSelected
            });

            this.contacts = (result || []).map(contact => ({
                ...contact,
                BenefitName: contact.Benefit__r?.Name || 'N/A',
                ClientName: contact.Client__r?.Name || 'N/A'
            }));


           // Apply current sort after data load
            this.sortData(this.sortBy, this.sortDirection);

            const uniqueLastNames = [...new Set(this.contacts.map(c => c.LastName).filter(Boolean))];
            this.lastNameOptions = uniqueLastNames.map(name => ({ label: name, value: name }));

            this.template.querySelector('c-multiselect-addcontactto-m-e')?.refreshOptions(uniqueLastNames);

            console.log('Contacts Fetched:', this.contacts);
            console.log('Last Name Options:', this.lastNameOptions);

        } catch (error) {
            console.error('Error fetching contacts:', error);
            this.errorMessage = 'Failed to fetch contacts. Please try again.';
            this.contacts = [];
        } finally {
            this.isLoading = false;
        }
    }
    // --- Sorting Helpers ---
    handleSort(event) {
        const { fieldName: sortedBy, sortDirection } = event.detail || {};
        this.sortBy = sortedBy;
        this.sortDirection = sortDirection;
        this.sortData(sortedBy, sortDirection);
    }

    sortData(field, direction) {
        if (!field || !this.contacts || this.contacts.length === 0) return;

        const isAsc = direction !== 'desc';

        const normalize = (val) => {
            if (val === null || val === undefined) return '';
            // For objects or numbers fallback to string comparison
            return String(val).toLowerCase();
        };

        // Stable sort: decorate with index, sort, undecorate
        const withIndex = this.contacts.map((rec, idx) => ({ rec, idx }));
        withIndex.sort((a, b) => {
            const aVal = normalize(a.rec[field]);
            const bVal = normalize(b.rec[field]);

            if (aVal < bVal) return isAsc ? -1 : 1;
            if (aVal > bVal) return isAsc ? 1 : -1;

            // Ensure stability
            return a.idx - b.idx;
        });

        this.contacts = withIndex.map(x => x.rec);
    }

    
    // --- Add Contacts ---
    async addSelectedContactsToCampaign() {
        if (!this.isCampaignSelected) {
            this.errorMessage = 'Please select a MemberEvent.';
            return;
        }

        if (this.selectedContacts.length === 0) {
            this.errorMessage = 'Please select at least one contact.';
            return;
        }

        try {
            await addCampaignMembers({ contactIds: this.selectedContacts, campaignId: this._campaignId });

            this.dispatchEvent(
                new ShowToastEvent({
                    title: 'Success',
                    message: 'Contacts successfully added to MemberEvent',
                    variant: 'success'
                })
            );

            this.selectedContacts = [];

            await this.searchContacts();

        } catch (error) {
            console.error('Error adding contacts to campaign:', error);
            this.errorMessage = 'Failed to add contacts. Please try again.';
        }
    }

    
     // --- Sorting ---
    handleSort(event) {
        const { fieldName: sortedBy, sortDirection } = event.detail;
        this.sortBy = sortedBy;
        this.sortDirection = sortDirection;
        this.contacts = this.getSortedData(this.contacts, this.sortBy, this.sortDirection);
    }

    getSortedData(data, sortBy, sortDirection) {
        const clone = [...(data || [])];
        const isAsc = sortDirection === 'asc';

        const getValue = (record, field) => {
            const v = record[field];
            // Normalize nulls and ensure string compare for our fields
            return v === null || v === undefined ? '' : String(v);
        };

        clone.sort((a, b) => {
            const av = getValue(a, sortBy);
            const bv = getValue(b, sortBy);
            const cmp = av.localeCompare(bv, undefined, { sensitivity: 'base' });
            return isAsc ? cmp : -cmp;
        });

        return clone;
    }
    // --- Filters ---
    handleFilterChange(event) {
        const { name, value } = event.target;
        this.filters = { ...this.filters, [name]: value };
        console.log('Updated Filters:', this.filters);
    }

    clearFilters() {
        this.filters = this.getDefaultFilters();
        this.contacts = [];
        this.errorMessage = '';

        this.template.querySelectorAll('lightning-input, lightning-combobox').forEach(input => {
            input.value = null;
        });

        this.template.querySelector('c-multiselect-addcontactto-m-e')?.clearValues();
        this.template.querySelector('c-multiselect-addcontactto-m-e')?.refreshOptions([]);

        console.log('Filters cleared.');
    }

    handleLastNameSelect(event) {
        this.filters = {
            ...this.filters,
            lastName: event.detail.value
        };
        console.log('Selected Last Name:', this.filters.lastName);

        // Always re-search when last name changes or is cleared
        this.searchContacts();
    }

    handleRowSelection(event) {
        this.selectedContacts = event.detail.selectedRows.map(row => row.Id);
    }

    getDefaultFilters() {
        return {
            contactSource: null,
            goLiveDate: null,
            patientStatus: null,
            drugAddDate: null,
            lastName: null
        };
    }

    formatDate(dateValue) {
        return dateValue ? new Date(dateValue).toISOString().split('T')[0] : null;
    }
}