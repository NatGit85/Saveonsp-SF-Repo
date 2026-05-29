import { LightningElement, api, track } from 'lwc';
import fetchContactNames from '@salesforce/apex/CampaignBenefitController.fetchContactNames';

export default class MultiselectAddcontacttoME extends LightningElement {
    @api picklistOrdered = []; 
    @api label;
    @api name;
    @api value;
    @api showValuesOnRender = false;
    @api disabled = false;
    @api campaignId;
    @api effectiveDate;

    @track searchResults = [];
    @track selectedSearchResult;
    @track dropdownVisible = false;

    connectedCallback() {
        if (this.value) {
            this.selectedSearchResult = this.picklistOrdered.find(opt => opt.value === this.value);
        }
        if (this.showValuesOnRender) {
            this.loadInitialOptions();
        }

        document.addEventListener('click', this.handleOutsideClick);
    }

    disconnectedCallback() {
        document.removeEventListener('click', this.handleOutsideClick);
    }

    loadInitialOptions() {
        if (this.name === 'contactName') {
            this.loadContactNames();
        }
    }

    @api
    refreshOptions(newOptions = []) {
        const unique = [...new Set(newOptions)];
        this.picklistOrdered = unique.map(name => ({ label: name, value: name }));
        this.searchResults = [...this.picklistOrdered];
        this.dropdownVisible = false;
    }

    loadContactNames() {
        fetchContactNames(this.campaignId || null)
            .then(result => {
                this.picklistOrdered = result.map(name => ({ label: name, value: name }));
                this.searchResults = [...this.picklistOrdered];
                this.dropdownVisible = false;
            })
            .catch(error => {
                console.error('Failed to fetch Contact Names:', error);
                this.picklistOrdered = [];
                this.searchResults = [];
                this.dropdownVisible = false;
            });
    }

    search(event) {
        const input = (event.detail.value || '').toLowerCase();
        this.searchResults = (this.picklistOrdered || []).filter(option =>
            option.label.toLowerCase().includes(input)
        );
        this.dropdownVisible = this.searchResults.length > 0;
    }

    get selectedValue() {
        if (this.selectedSearchResult) {
            return this.selectedSearchResult.label;
        }
        const matched = this.picklistOrdered.find(opt => opt.value === this.value);
        return matched ? matched.label : this.value || '';
    }

    @api
    clearValues() {
        this.selectedSearchResult = null;
        this.searchResults = [...this.picklistOrdered];
        this.dropdownVisible = true;

        this.dispatchEvent(new CustomEvent('selected', {
            detail: {
                value: '',
                label: '',
                name: this.name
            },
            bubbles: true,
            composed: true
        }));
    }

    @api
    closeDropdown() {
        this.dropdownVisible = false;
        this.searchResults = [];
    }

    showPicklistOptions() {
        this.searchResults = [...(this.picklistOrdered || [])];
        this.dropdownVisible = this.searchResults.length > 0;
    }

    handleKeyDown(event) {
        event.preventDefault();
        const current = event.target;
        if (event.keyCode === 40) {
            current?.nextElementSibling?.focus();
        } else if (event.keyCode === 38) {
            current?.previousElementSibling?.focus();
        } else if (event.keyCode === 13 || event.keyCode === 32) {
            this.selectSearchResult(event);
        }
    }

    selectSearchResult(event) {
        const selectedValue = event.currentTarget.dataset.value;
        this.selectedSearchResult = (this.picklistOrdered || []).find(opt => opt.value === selectedValue);
        this.dropdownVisible = false;

        this.dispatchEvent(new CustomEvent('selected', {
            detail: {
                value: this.selectedSearchResult?.value || '',
                label: this.selectedSearchResult?.label || '',
                name: this.name
            },
            bubbles: true,
            composed: true
        }));
    }

    handleOutsideClick = (event) => {
        try {
            if (!(event?.target instanceof Node) || !this.template.contains(event.target)) {
                this.dropdownVisible = false;
            }
        } catch (e) {
            console.error('handleOutsideClick error:', e);
            this.dropdownVisible = false;
        }
    };
}