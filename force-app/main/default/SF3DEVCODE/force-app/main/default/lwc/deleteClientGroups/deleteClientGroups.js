import { LightningElement, track, api, wire } from 'lwc';
import { ShowToastEvent } from "lightning/platformShowToastEvent";
import { NavigationMixin } from 'lightning/navigation';
import { CloseActionScreenEvent } from 'lightning/actions';
import getClientGroupMembers from '@salesforce/apex/DeleteClientGroupsController.getClientGroupMembers';
import deleteClientGroups from '@salesforce/apex/DeleteClientGroupsController.deleteClientGroups';
import { refreshApex } from '@salesforce/apex';

export default class DeleteClientGroups extends LightningElement {

    @api recordId;
    @track clientGroups = [];
    @track columns = [];
    @track selectedRows = [];
    @track showSpinner = true;
    allData;

    @wire(getClientGroupMembers, { accountId: '$recordId' })
    wiredClientGroups(value) {
        this.allData = value; 
        const { data, error } = value;
        if (data) {
            this.clientGroups = data;
            this.columns = [
                { label: 'Name', fieldName: 'Name', type: 'text' },
                { label: 'Type', fieldName: 'Type__c', type: 'text' },
                { label: 'Benefit Service Offering', fieldName: 'Benefit_Service_Offering__c', type: 'text' }
            
            ];
            this.showSpinner = false;
        } else if (error) {
            console.error('Error fetching client groups', error);
            // Handle error and display an error message if needed
        }
    }

    handleDelete() {
        this.showSpinner = true;
        var el = this.template.querySelector('lightning-datatable');
        console.log(el);
        var selected = [];
        el.getSelectedRows().forEach(element => {
            selected.push(element.Id);
        }); 
        if(selected != null && selected.length > 0){
            console.log('selected'+JSON.stringify(selected));
            deleteClientGroups({ selectedClientGroupIds: selected })
                .then(() => {
                    refreshApex(this.allData);
                    this.showSpinner = false;
                    this.dispatchEvent(
                        new ShowToastEvent({
                            title: 'Success',
                            message: 'These Client Groups have been successfully deleted',
                            variant: 'success'
                        })
                    );
                    this.closeModal();
                })
                .catch(error => {
                    this.showSpinner = false;
                    console.error('Error deleting Client Groups', error);
                });
        }else{
            this.showSpinner = false;
            this.dispatchEvent(
                new ShowToastEvent({
                    title: 'Error',
                    message: 'Please select atleast one client group!',
                    variant: 'error'
                })
            );
        }
    }

    handleCancel() {
        this.closeModal();
    }

    closeModal() {
        this.dispatchEvent(new CloseActionScreenEvent());
        eval("$A.get('e.force:refreshView').fire();");
    }
}