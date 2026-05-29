import { LightningElement, api, wire, track } from 'lwc';
import { getRecord, getFieldValue, updateRecord } from 'lightning/uiRecordApi';
import { refreshApex } from '@salesforce/apex';
import { ShowToastEvent } from 'lightning/platformShowToastEvent';
import sendContactEmail from '@salesforce/apex/ContactSendEmailService.sendContactEmail';
import getEmailPreview from '@salesforce/apex/ContactSendEmailService.getEmailPreview';
import getEmailTypeOptions from '@salesforce/apex/ContactSendEmailService.getEmailTypeOptions';

/* Contact fields */
import CONTACT_ID from '@salesforce/schema/Contact.Id';
import CONTACT_EMAIL from '@salesforce/schema/Contact.Email';
import CONTACT_NAME from '@salesforce/schema/Contact.Name';

const FIELDS = [CONTACT_EMAIL, CONTACT_NAME];

export default class ContactSendEmail extends LightningElement {
    @api recordId;

    @track loaded = false;
    @track hasAccess = true;
    @track emailType = '';
    @track emailTypeOptions = [];

    // Preview modal state
    @track isPreviewOpen = false;
    @track previewSubject = '';
    @track previewBodyHtml = '';
    @track previewSenderAddress = '';

    // Inline email validation error shown inside preview modal
    @track emailInlineError = '';


    // store wire result for refreshApex
    _wiredContactResult;

    _contactEmail;
    _contactName;

    @wire(getRecord, { recordId: '$recordId', fields: FIELDS })
    wiredContact(result) {
        this._wiredContactResult = result;
        const { data, error } = result || {};
        if (data) {
            this._contactEmail = getFieldValue(data, CONTACT_EMAIL) || null;
            this._contactName = getFieldValue(data, CONTACT_NAME) || null;
            this.loaded = true;
        } else if (error) {
            this.loaded = true;
            this.showToast('Error loading Contact', this.extractError(error), 'error');
        }
    }

    @wire(getEmailTypeOptions)
    wiredEmailTypeOptions({ data, error }) {
        if (data) {
            this.emailTypeOptions = data.map(o => ({ label: o.label, value: o.value }));
            // Default to first available option if none currently selected
            if (!this.emailType && this.emailTypeOptions.length > 0) {
                this.emailType = this.emailTypeOptions[0].value;
            }
        } else if (error) {
            this.showToast('Error loading email types', this.extractError(error), 'error');
        }
    }

    get hasValidEmail() {
        return !!this._contactEmail && this.validateEmail(this._contactEmail);
    }

    // Helper to validate and set inline error within the preview modal
    validateOrSetInlineError() {
        const email = (this._contactEmail || '').trim();
        if (!email) {
            this.emailInlineError = 'Email is required before sending.';
            return false;
        }
        if (!this.validateEmail(email)) {
            this.emailInlineError = 'Enter a valid email address before sending.';
            return false;
        }
        this.emailInlineError = '';
        return true;
    }

    // Two-way binding helpers for inline confirm/view/edit email row
    handleConfirmEmailChange(event) {
        const val = (event && event.detail && event.detail.value) || '';
        this._contactEmail = val ? val.trim() : '';
        // Re-validate inside preview if it is open
        if (this.isPreviewOpen) {
            this.validateOrSetInlineError();
        }
    }

    // Save inside preview popup; persist to Contact.Email and keep user on the same preview
    async handleInlineEmailSave() {
        // Validate and show inline error if needed
        if (!this.validateOrSetInlineError()) {
            return;
        }

        // Build Contact record for update via UI API
        const fields = {};
        fields[CONTACT_ID.fieldApiName] = this.recordId;
        fields[CONTACT_EMAIL.fieldApiName] = (this._contactEmail || '').trim();

        try {
            await updateRecord({ fields });
            // Refresh wire so outside UI reflects the saved email
            await refreshApex(this._wiredContactResult);
            this.emailInlineError = '';
            this.showToast('Success', 'Email saved to Contact.', 'success');
        } catch (e) {
            this.showToast('Save Failed', this.extractError(e), 'error');
        }
    }

    // Keep for the inline row on the main card (outside preview)
    async handleConfirmEmailSave() {
        // Deprecated missing email modal removed. No-op retained for API compatibility.
        return;
    }

    // Deprecated: client-side bypass of missing email. We now require Contact.Email for preview/send UX.
    get allowProceedWithoutContactEmail() {
        return false;
    }

    get isSendDisabled() {
        // Do not require Contact.Email on the client. Apex will route to Default_To__c first.
        return !this.loaded || !this.hasAccess || !this.emailType;
    }

    handleTypeChange(event) {
        this.emailType = event.detail.value;

       
        // Missing email modal removed; preview flow enforces inline validation instead.
        // No action needed here.
        if (!this.hasValidEmail) {
            // Intentionally no-op: inline validation occurs inside preview.
        }
    }

    async handleSend() {
       
        return this.handleSendFromPreview();
    }

    async handlePreview() {
        if (this.isSendDisabled) return;

        // Always open preview first, then enforce email confirmation/edit within the same popup.
        this.loaded = false;
        try {
            const preview = await getEmailPreview({
                contactId: this.recordId,
                emailType: this.emailType
            });
            this.previewSubject = preview?.subject || '';
            this.previewBodyHtml = preview?.bodyHtml || '';
            this.previewSenderAddress = preview?.senderAddress || '';
            this.isPreviewOpen = true;

            // Set inline validation state based on current email
            // Empty or invalid -> show error message within preview to prompt correction
            this.validateOrSetInlineError();
        } catch (err) {
            this.showToast('Preview Failed', this.extractError(err), 'error');
        } finally {
            this.loaded = true;
        }
    }

    async handleSendFromPreview() {
        // Enforce inline validation within preview popup; do not leave this modal
        if (!this.validateOrSetInlineError()) {
            return;
        }

        if (this.isSendDisabled) return;

        // First, persist the edited/new email to Contact via UI API
        const fields = {};
        fields[CONTACT_ID.fieldApiName] = this.recordId;
        fields[CONTACT_EMAIL.fieldApiName] = (this._contactEmail || '').trim();

        this.loaded = false;
        try {
            // Save email on Contact before sending
            await updateRecord({ fields });
            // Refresh wire so outside UI reflects the saved email
            await refreshApex(this._wiredContactResult);

            // Now send the email
            const request = {
                contactId: this.recordId,
                toAddress: (this._contactEmail || '').trim(),
                emailType: this.emailType,
                contactName: this._contactName || ''
            };

            const result = await sendContactEmail({ requestJson: JSON.stringify(request) });

            if (result && result.success) {
                this.showToast('Email Sent', 'The email was sent successfully.', 'success');
                this.closePreview();
                this.closeAction();
            } else {
                const msg = result?.message || 'Unknown error sending email.';
                this.showToast('Send Failed', msg, 'error');
            }
        } catch (err) {
            // If save failed, surface save error; if send failed, show send error
            this.showToast('Operation Failed', this.extractError(err), 'error');
        } finally {
            this.loaded = true;
        }
    }

    closePreview() {
        this.isPreviewOpen = false;
        this.previewSubject = '';
        this.previewBodyHtml = '';
        this.previewSenderAddress = '';
    }


    handleCancel() {
        this.closeAction();
    }

    closeAction() {
        this.dispatchEvent(new CustomEvent('close'));
    }

    validateEmail(address) {
        const re = /^[^\s@]+@[^\s@]+\.[^\s@]+$/;
        return re.test(address);
    }

    extractError(error) {
        if (!error) return 'Unknown error';
        if (Array.isArray(error.body)) return error.body.map(e => e.message).join(', ');
        return error.body?.message || error.message || JSON.stringify(error);
    }

    showToast(title, message, variant) {
        this.dispatchEvent(new ShowToastEvent({ title, message, variant }));
    }
}