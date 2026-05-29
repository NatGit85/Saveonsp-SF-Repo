// hipaaVerification.js
import { LightningElement, api, wire, track } from 'lwc';
import getContactData from '@salesforce/apex/HipaaVerificationController.getContactData';
import createHipaaVerification from '@salesforce/apex/HipaaVerificationController.createHipaaVerification';
import { ShowToastEvent } from 'lightning/platformShowToastEvent';

export default class HipaaVerification extends LightningElement {
    @api recordId;

    @track contactData;
    @track callType;
    @track callerSelection;
    @track started = false;
    @track hipaaAuthenticated;
    @track isCallerListed;
    @track consentToSpeak;
    @track prescribedDrugs = [];
    @track selectedAuthorizedPartyId = null;
    @track selectedDrugName;
    @track selectedPharmacyName;

    @track drugOptions = [];
    @track pharmacyOptions = [];

    // NEW: guard against double submit
    @track submitting = false;

    hipaaFieldSelections = new Set();

    callTypeOptions = [
        { label: 'Inbound', value: 'Inbound' },
        { label: 'Outbound', value: 'Outbound' }
    ];

    callerOptions = [
        { label: 'Member', value: 'Member' },
        { label: '3rd Party', value: '3rdParty' },
        { label: 'Internal Transfer', value: 'InternalTransfer' },
        { label: 'Pharma/Dr/Ins', value: 'PharmaDrIns' }
    ];

    yesNoOptions = [
        { label: 'Yes', value: true },
        { label: 'No', value: false }
    ];

    get showCallerSelection() {
        return !!this.callType;
    }

    get showHipaaAuthenticatedSection() {
        return this.callerSelection === 'InternalTransfer';
    }

    get showThirdPartySections() {
        return this.callerSelection === '3rdParty';
    }

    get isVerifiedButtonDisabled() {
        // disable while submitting to prevent duplicates
        if (this.submitting) return true;

        if (this.callerSelection === 'InternalTransfer' && this.hipaaAuthenticated === true) {
            return false;
        }
        return !this.showHipaaSection;
    }

    get showHipaaSection() {
        if (this.callerSelection === '3rdParty') {
            return (
                (this.isCallerListed === false && this.consentToSpeak === true) ||
                (this.isCallerListed === true && this.selectedAuthorizedPartyId)
            );
        }

        if (this.callerSelection === 'InternalTransfer') {
            return this.hipaaAuthenticated === false;
        }

        return (
            this.callerSelection === 'Member' ||
            this.callerSelection === 'PharmaDrIns'
        );
    }

    get showActionButtons() {
        if (this.callerSelection === '3rdParty' && this.isCallerListed === false) {
            return true;
        }

        if (this.callerSelection === 'InternalTransfer') {
            return true;
        }

        return this.showHipaaSection;
    }

    get hipaaFields() {
        if (!this.contactData) return [];

        const contact = this.contactData;

        const staticFields = [
            { label: 'First and Last Name', value: `${contact.FirstName} ${contact.LastName}` },
            { label: 'Date of Birth', value: contact.Birthdate },
            { label: 'Zip Code', value: contact.MailingPostalCode },
            { label: 'Street Address', value: contact.MailingStreet },
            { label: 'City', value: contact.MailingCity },
            { label: 'Phone Number', value: this.getCombinedPhoneNumber(contact) },
            { label: 'Email Address', value: contact.Email },
            { label: 'Cardholder ID', value: contact.Cardholder_ID__c }
        ];

        const picklistFields = [
            {
                label: 'Pharmacy Name',
                type: 'picklist',
                value: this.selectedPharmacyName,
                options: this.pharmacyOptions
            },
            {
                label: 'Drug Name',
                type: 'picklist',
                value: this.selectedDrugName,
                options: this.drugOptions
            }
        ];

        const allFields = [...staticFields, ...picklistFields];

        allFields.forEach(f => {
            f.disabled = !(f.value || f.value === 'New');
        });

        return allFields;
    }

    getCombinedPhoneNumber(contact) {
        const home = contact.HomePhone;
        const mobile = contact.MobilePhone;
        if (home && mobile) return `${home}; ${mobile}`;
        if (home) return home;
        if (mobile) return mobile;
        return '';
    }

    get authorizedParties() {
        if (!this.contactData) return [];
        return [
            {
                id: '1',
                name: this.contactData.Third_party_authorized_user__c,
                relationship: this.contactData.Third_party_Relationship__c,
                completedDate: this.contactData.Third_party_Consent_Completed_Date__c
            },
            {
                id: '2',
                name: this.contactData.Third_party_Authorized_User_2__c,
                relationship: this.contactData.Third_party_Relationship_2__c,
                completedDate: this.contactData.Third_party_Consent_Completed_Date__c
            },
            {
                id: '3',
                name: this.contactData.Third_party_Authorized_User_3__c,
                relationship: this.contactData.Third_party_Relationship_3__c,
                completedDate: this.contactData.Third_party_Consent_Completed_Date__c
            }
        ].filter(p => p.name);
    }

    @wire(getContactData, { contactId: '$recordId' })
    wiredContact({ error, data }) {
        if (data) {
            this.contactData = data.contact;
            this.prescribedDrugs = data.prescribedDrugs || [];

            const drugSet = new Set();
            const pharmacySet = new Set();

            this.prescribedDrugs.forEach(drug => {
                if (drug.Drug__r?.Name) drugSet.add(drug.Drug__r.Name);
                const pharmacy = drug.Selected_Pharmacy__r?.Name || drug.Pre_Go_Live_Pharmacy__c;
                if (pharmacy) pharmacySet.add(pharmacy);
            });

            this.drugOptions = [{ label: 'New', value: 'New' }, ...Array.from(drugSet).sort().map(name => ({ label: name, value: name }))];
            this.pharmacyOptions = [{ label: 'New', value: 'New' }, ...Array.from(pharmacySet).sort().map(name => ({ label: name, value: name }))];
        } else if (error) {
            // keep console error so we can troubleshoot
            // eslint-disable-next-line no-console
            console.error('Error loading contact data', error);
        }
    }

    handleStart() { this.started = true; }
    handleCallTypeChange(e) { this.callType = e.detail.value; }
    handleCallerSelectionChange(e) { this.callerSelection = e.detail.value; }
    handleHipaaAuthChange(e) { this.hipaaAuthenticated = e.detail.value === 'true' || e.detail.value === true; }
    handleCallerListedChange(e) { this.isCallerListed = e.detail.value === 'true' || e.detail.value === true; }
    handleConsentToSpeakChange(e) { this.consentToSpeak = e.detail.value === 'true' || e.detail.value === true; }
    handleAuthorizedPartySelect(e) { this.selectedAuthorizedPartyId = e.target.value; }

    handleCheckboxChange(event) {
        const label = event.target.dataset.label;
        const field = this.hipaaFields.find(f => f.label === label);

        if (!field || (!field.value && field.value !== 'New')) {
            event.preventDefault();
            event.target.checked = false;
            this.dispatchEvent(new ShowToastEvent({
                title: 'Invalid Selection',
                message: `Cannot verify "${label}" as it is empty.`,
                variant: 'error'
            }));
            return;
        }

        if (event.target.checked) {
            this.hipaaFieldSelections.add(label);
        } else {
            this.hipaaFieldSelections.delete(label);
        }
    }

    handleDrugNameChange(e) {
        this.selectedDrugName = e.detail.value;

        if (this.selectedDrugName) {
            this.hipaaFieldSelections.add('Drug Name');

            const match = this.prescribedDrugs.find(d => d.Drug__r?.Name === this.selectedDrugName);
            if (match) {
                this.selectedPharmacyName = match.Selected_Pharmacy__r?.Name || match.Pre_Go_Live_Pharmacy__c;
                // intentionally NOT checking Pharmacy Name automatically
            } else if (this.selectedDrugName === 'New') {
                this.selectedPharmacyName = 'New';
                // intentionally NOT checking Pharmacy Name automatically
            }
        } else {
            this.selectedDrugName = null;
            this.selectedPharmacyName = null;
            this.hipaaFieldSelections.delete('Drug Name');
            this.hipaaFieldSelections.delete('Pharmacy Name');
        }
    }

    handlePharmacyChange(e) {
        this.selectedPharmacyName = e.detail.value;

        if (this.selectedPharmacyName) {
            this.hipaaFieldSelections.add('Pharmacy Name');
        } else {
            this.hipaaFieldSelections.delete('Pharmacy Name');
        }
    }

    handleVerified() {
        // prevent double-fire if user clicks quickly or hits Enter + click
        if (this.submitting) return;

        // No caller selection
        if (!this.callerSelection) {
            this.dispatchEvent(new ShowToastEvent({
                title: 'Validation Error',
                message: 'You must verify at least 3 identifiers before proceeding.',
                variant: 'error'
            }));
            return;
        }

        // Internal Transfer: if not already authenticated, require 3 identifiers
        if (
            this.callerSelection === 'InternalTransfer' &&
            (this.hipaaAuthenticated === false) &&
            this.hipaaFieldSelections.size < 3
        ) {
            this.dispatchEvent(new ShowToastEvent({
                title: 'Validation Error',
                message: 'You must verify at least 3 identifiers before proceeding.',
                variant: 'error'
            }));
            return;
        }

        // All other caller types require 3 identifiers
        if (
            this.callerSelection !== 'InternalTransfer' &&
            this.hipaaFieldSelections.size < 3
        ) {
            this.dispatchEvent(new ShowToastEvent({
                title: 'Validation Error',
                message: 'You must verify at least 3 identifiers before proceeding.',
                variant: 'error'
            }));
            return;
        }

        // All validations passed
        this.submitVerification(true, false, 'Verified');
    }

    handleFailed() {
        if (this.submitting) return;
        this.submitVerification(false, true, 'Incomplete');
    }

    handleCancel() {
        if (this.submitting) return;
        this.resetFlow();
    }

    async submitVerification(isVerified, isFailed, status) {
        if (this.submitting) return; // extra guard
        this.submitting = true;

        const selectedFields = Array.from(this.hipaaFieldSelections);
        const noConsent = this.callerSelection === '3rdParty' && !this.isCallerListed && !this.consentToSpeak;

        try {
            await createHipaaVerification({
                contactId: this.recordId,
                verified: isVerified,
                failed: isFailed,
                checkedFields: selectedFields,
                callType: this.callType,
                callerSelection: this.callerSelection,
                hipaaAuthenticated: this.hipaaAuthenticated || false,
                callerListed: this.isCallerListed || false,
                consentToSpeak: this.consentToSpeak || false,
                selectedPartyId: this.selectedAuthorizedPartyId,
                clearAllThirdParties: noConsent || !this.selectedAuthorizedPartyId,
                selectedDrugName: this.selectedDrugName || '',
                selectedPharmacyName: this.selectedPharmacyName || '',
                status: status
            });

            this.dispatchEvent(new ShowToastEvent({
                title: 'Success',
                message: `HIPAA ${status} record created`,
                variant: isVerified ? 'success' : 'error'
            }));

            this.resetFlow();
        } catch (error) {
            // eslint-disable-next-line no-console
            console.error('Error creating HIPAA verification record', error);
            this.dispatchEvent(new ShowToastEvent({
                title: 'Error',
                message: 'Unable to create HIPAA verification record. Please try again.',
                variant: 'error'
            }));
        } finally {
            // release the guard
            this.submitting = false;
        }
    }

    resetFlow() {
        this.started = false;
        this.callType = null;
        this.callerSelection = null;
        this.hipaaAuthenticated = null;
        this.isCallerListed = null;
        this.consentToSpeak = null;
        this.selectedAuthorizedPartyId = null;
        this.selectedDrugName = null;
        this.selectedPharmacyName = null;
        this.hipaaFieldSelections.clear();
    }
}