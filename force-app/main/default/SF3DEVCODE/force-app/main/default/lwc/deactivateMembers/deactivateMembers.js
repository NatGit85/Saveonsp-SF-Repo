import { LightningElement, track, api, wire } from 'lwc';
import { ShowToastEvent } from "lightning/platformShowToastEvent";
import { NavigationMixin } from 'lightning/navigation';
import { CloseActionScreenEvent } from 'lightning/actions';
import deactivateMember from '@salesforce/apex/DeactivateMembers.deactivateMember';
import getAccountDetails from '@salesforce/apex/DeactivateMembers.getAccountDetails';
import { refreshApex } from '@salesforce/apex';

export default class DeactiveMembers extends LightningElement {

    @api recordId;
    @track showSpinner = true;
    accName;
    @track showWarning = false;

    @wire(getAccountDetails, { accountId: '$recordId' })
    wiredClientGroups(value) {
        this.allData = value;
        const { data, error } = value;
        if (data) {
            this.accName = data[0].Name;
            this.showWarning = data[0].Client_Members__r != null && data[0].Client_Members__r.lenght>0;
            console.log('showWarning'+this.showWarning);
            this.showSpinner = false;
        } else if (error) {
            console.error('Error fetching client groups', error);
            // Handle error and display an error message if needed
        }
    }

    handleDeactivate() {
        this.showSpinner = true;
        deactivateMember({accountIds:[this.recordId]})
            .then(result => {
                this.dispatchEvent(
                    new ShowToastEvent({
                        title: 'Success',
                        message: 'Deactivated Successfully!',
                        variant: 'success'
                    })
                );
                this.showSpinner = false;
                this.closeModal();
            })
            .catch(error => {
                // TODO Error handling
                this.showSpinner = false;
                console.error('Error deleting Client Groups', error);
            });
    }

    handleCancel() {
        this.closeModal();
    }

    closeModal() {
        this.dispatchEvent(new CloseActionScreenEvent());
        eval("$A.get('e.force:refreshView').fire();");
    }
}