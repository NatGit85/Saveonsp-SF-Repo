import { LightningElement, api, track } from 'lwc';
import { ShowToastEvent } from 'lightning/platformShowToastEvent';
import { CloseActionScreenEvent } from 'lightning/actions';
import generateTertiaryId from '@salesforce/apex/TertiaryIdWebServiceCallout.generateTertiaryId';

export default class generateNewClientTertiary extends LightningElement {
    @api recordId;
    @track isLoading = false;

    handleCloseModal() {
        this.dispatchEvent(new CloseActionScreenEvent());
    }

    async handleConfirmGenerate() {
        this.isLoading = true;
        try {
            const newTertiaryId = await generateTertiaryId({ clientMemberId: this.recordId });
            this.showSuccessToast('Success!', 'New Tertiary ID generated: ${newTertiaryId}.');
            this.dispatchEvent(new CloseActionScreenEvent());
            window.location.reload();
        } catch (error) {
            console.error('Error generating tertiary ID:', error);
            this.showErrorToast('Error', error.body?.message || 'Failed to generate new Tertiary ID.');
        } finally {
            this.isLoading = false;
        }
    }

    showSuccessToast(title, message) {
        const evt = new ShowToastEvent({
            title: title,
            message: message,
            variant: 'success'
        });
        this.dispatchEvent(evt);
    }

    showErrorToast(title, message) {
        const evt = new ShowToastEvent({
            title: title,
            message: message,
            variant: 'error'
        });
        this.dispatchEvent(evt);
    }
}