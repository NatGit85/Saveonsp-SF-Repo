import { LightningElement, track, api } from 'lwc';
import { ShowToastEvent } from "lightning/platformShowToastEvent";
import getTotalMemberCount from '@salesforce/apex/MoveClientMemberController.getTotalMemberCount';
import getAllMember from '@salesforce/apex/MoveClientMemberController.getAllMembers';
import moveMembersToNewClient from '@salesforce/apex/MoveClientMemberController.moveMembersToNewClient';
import { NavigationMixin } from 'lightning/navigation';
import { CloseActionScreenEvent } from 'lightning/actions';
import getBenefit from '@salesforce/apex/MoveClientMemberController.getBenefit';
import BATCH_SIZE_LABEL from '@salesforce/label/c.MoveClientMember_BatchSize';

export default class MoveClientMember extends NavigationMixin(LightningElement) {
    @api recordId;
    isFirstScreen = true;
    clientId;
    benefitId;
    @track benefitOptions = [];
    startDate;
    contactSource;
    showSpinner = false;
    isDisabledSubmitButton = false;
    @track allMemberList = [];
    headerText = 'Move Client Members - Select Target Client';
    columns = [
        { label: 'Name', fieldName: 'name' },
        { label: 'Patient Status', fieldName: 'pStatus' },
    ];
    selectedCountText = '';
    leaveContactSource = '';
    totalMemberCount = 0;
    currentOffset = 0;
    batchSize = parseInt(BATCH_SIZE_LABEL) || 1000;  // Use custom label value, default to 1000 if invalid
    isProcessingBatches = false;
    batchProgressText = '';
    @track showNextBatchButton = false;
    @track nextBatchButtonLabel = '';

    leaveContactSourceOptions = [
        { label: 'Yes', value: 'Yes' },
        { label: 'No', value: 'No'},
    ]

    get disableBenefit(){
        return !this.clientId;
    }

    get showContactSource(){
        return this.leaveContactSource == 'No';
    }
    closeQuickAction() {
            this.dispatchEvent(new CloseActionScreenEvent());
            eval("$A.get('e.force:refreshView').fire();");
        
    } 
    handleSuccess(event) {
        console.log('in success');
       
    }
    onNextandSubmit(event){
        this.handleSubmit(event);
    }
    handleSubmit(event) {
        event.preventDefault();
        this.showSpinner=true;
        this.template.querySelectorAll('lightning-input-field').forEach(element => {
            if(element.fieldName == 'Client__c'){
                this.clientId =element.value;
            } else if(element.fieldName == 'Start_Date__c'){
                this.startDate = element.value;
            } else if(element.fieldName == 'Contact_Source__c'){
                this.contactSource = element.value;
            }
        });
        if(this.clientId && this.startDate && this.benefitId && (!this.showContactSource || (this.showContactSource && this.contactSource))){
            // First get total count — pass the selected target clientId to let server exclude members
            getTotalMemberCount({ clientId: this.recordId, targetClientId: this.clientId})
            .then(totalCount => {
                this.totalMemberCount = totalCount;
                if(totalCount == 0){
                    this.showSpinner = false;
                    this.isDisabledSubmitButton = true;
                    this.showToast('Error', 'There are no active members available to move.', 'error');
                    return;
                }
                
                // Load first batch of members (server will exclude members already active on target client)
                return getAllMember({ clientId: this.recordId, targetClientId: this.clientId, offsetVal: 0, limitVal: this.batchSize});
            })
            .then(result => {
                if(result){
                    this.showSpinner=false;
                    this.allMemberList = [];
                    this.allMemberList = result;
                    this.allMemberList.forEach(element => {
                        element.name = element.Member__r.Name;
                        element.pStatus = element.Member__r.Patient_Status__c;
                    });
                    this.isDisabledSubmitButton = false;
                    
                    // Update selection text with total count info
                    getTotalMemberCount({ clientId: this.recordId, targetClientId: this.clientId})
            .then(totalCount => {
                this.totalMemberCount = totalCount;
            });
                    if(this.totalMemberCount > this.batchSize){
                        this.selectedCountText = `0 selected (showing first ${this.batchSize} of ${this.totalMemberCount} total members)`;
                    } else {
                        this.selectedCountText = `0 selected of ${this.totalMemberCount} total members`;
                    }
                    this.headerText = 'Move Client Members - Select Members';
                    this.isFirstScreen = false;
                }
            })
            .catch(error => {
                this.showSpinner = false;
                this.isDisabledSubmitButton = true;
                this.headerText = 'Move Client Members - Select Members'
                this.isFirstScreen = false;
                console.log('---ERROR--- ', JSON.stringify(error));
                let errorMessage;
                    if (error) {
                        if (Array.isArray(error.body)) {
                            errorMessage = error.body.map(e => e.message).join(", ");
                        } else if (typeof error.body.message === "string") {
                            errorMessage = error.body.message;
                        }
                    }
                    if (errorMessage) {
                        console.log(errorMessage);
                        this.showToast('Error', errorMessage, 'error');
                    }
            });
        }else{
            this.showToast('Error', 'Please fill all required fields.', 'error');
            this.showSpinner = false;
        }
    
    }

    async onSubmitMember(event){
        this.showSpinner=true;
        var selectedRecords =  this.template.querySelector("lightning-datatable").getSelectedRows();
        const selectedCount = selectedRecords.length || 0;
        
        if(selectedCount > this.batchSize){
            this.showSpinner = false;
            this.showToast('Error', `You have selected more than the maximum allowed ${this.batchSize} members. Please reduce your selection to ${this.batchSize} or fewer and try again.`, 'error');
            return;
        }
        
        if(selectedRecords.length == 0){
            this.showSpinner = false;
            this.showToast('Error', 'Please select atleast one row', 'error');
            return;
        }

        // Process the selected records
        await this.moveSelectedMembers(selectedRecords);
    }

    async moveSelectedMembers(records){
        try {
            await moveMembersToNewClient({ 
                newClientId: this.clientId,
                benefitId : this.benefitId,
                contactSource : this.contactSource,
                startDate : this.startDate,
                selectedCM : records
            });
            
            this.showSpinner = false;
            const movedCount = records.length || 0;
            
            // Update offset for next batch
            this.currentOffset += movedCount;
            
            // Calculate remaining members
            const remainingCount = this.totalMemberCount - this.currentOffset;
            
            if(remainingCount > 0){
                // There are more members to move - show success and ask if they want to continue
                const nextBatchSize = Math.min(remainingCount, this.batchSize);
                this.showToast('Success', 
                    `Successfully moved ${movedCount} members. ${remainingCount} members remaining. Click "Load Next Batch" to continue.`, 
                    'success');
                
                // Show the "Load Next Batch" button
                this.showNextBatchButton = true;
                this.nextBatchButtonLabel = `Load Next ${nextBatchSize} Members`;
            } else {
                // All members have been moved
                this.showToast('Success', 
                    `Successfully moved ${movedCount} members. All members have been moved.`, 
                    'success');
                // Delay closing to ensure toast is displayed
                setTimeout(() => {
                    this.closeQuickAction();
                }, 2000);
            }
            
        } catch(error) {
            this.showSpinner = false;
            console.log('---ERROR--- ', JSON.stringify(error));
            let errorMessage;
            if (error) {
                if (Array.isArray(error.body)) {
                    errorMessage = error.body.map(e => e.message).join(", ");
                } else if (typeof error.body.message === "string") {
                    errorMessage = error.body.message;
                }
            }
            if (errorMessage) {
                console.log(errorMessage);
                this.showToast('Error', errorMessage, 'error');
            }
        }
    }

    async loadNextBatch(){
        debugger;
        this.showNextBatchButton = false;
        
        try {
            // Refresh total count from server to ensure we have the current source-of-truth
            const refreshedTotal = await getTotalMemberCount({ clientId: this.recordId, targetClientId: this.clientId });
            this.totalMemberCount = refreshedTotal || 0;
            // Calculate how many members to fetch based on refreshed total
            //const remainingCount = this.totalMemberCount - this.currentOffset;
            const remainingCount = this.totalMemberCount - this.currentOffset;
            console.log('remainingCount'+this.remainingCount);
            console.log('refreshedTotal'+this.refreshedTotal);
            console.log('totalMemberCount'+this.totalMemberCount);
            if(remainingCount == 0){
                this.showSpinner = false;
                this.showToast('Info', 'No more members to move.', 'info');
                this.closeQuickAction();
                return;
            }
            
            const fetchLimit = Math.min(remainingCount, this.batchSize);
            // Fetch next batch of members — include target clientId so server can exclude already-active members on target
            //alert('Recordid '+this.recordId + ' clientid '+this.clientId + ' currentoffset '+this.currentOffset +'fetchLimit '+fetchLimit);
            const nextBatchMembers = await getAllMember({ 
                clientId: this.recordId,
                targetClientId: this.clientId, 
                offsetVal: this.currentOffset, 
                limitVal: fetchLimit
            });
             
            if(nextBatchMembers && nextBatchMembers.length > 0){
                this.allMemberList = [];
                this.allMemberList = nextBatchMembers;
                this.allMemberList.forEach(element => {
                    element.name = element.Member__r.Name;
                    element.pStatus = element.Member__r.Patient_Status__c;
                });
                
                // Update selection text using refreshed totals
                const totalMoved = this.currentOffset;
                const stillRemaining = this.totalMemberCount - totalMoved;
                this.selectedCountText = `0 selected (${totalMoved} already moved, showing next ${nextBatchMembers.length} of ${stillRemaining} remaining members)`;
                
                this.showSpinner = false;
            } else {
                this.showSpinner = false;
                this.showToast('Info', 'No more members to move.', 'info');
                this.closeQuickAction();
            }
            
        } catch(error) {
            this.showSpinner = false;
            console.log('---ERROR--- ', JSON.stringify(error));
            let errorMessage;
            if (error) {
                if (Array.isArray(error.body)) {
                    errorMessage = error.body.map(e => e.message).join(", ");
                } else if (typeof error.body.message === "string") {
                    errorMessage = error.body.message;
                }
            }
            if (errorMessage) {
                console.log(errorMessage);
                this.showToast('Error', errorMessage, 'error');
            }
        }
    }

    showToast(toastTitle, toastMsg, toastVarient) {
        const event = new ShowToastEvent({
            title: toastTitle,
            message: toastMsg,
            variant: toastVarient
        });
        this.dispatchEvent(event);
    }
    
    handleChange(event){
        console.log('here');
        let val = event.detail.value;
        val = val+'';
        if(!val){
            this.benefitId = '';
            this.clientId = '';
            this.benefitOptions = [];
        }
        if(val != this.clientId && val != null && val != undefined && val !=''){
            this.showSpinner = true;
            this.benefitOptions = [];
            this.clientId = val;
            console.log('ths'+val);
            getBenefit({clientId:this.clientId+''})
            .then(result => {
                console.log('result'+JSON.stringify(result));
                if(result){
                    let temp = [];
                    result.forEach(element => {
                        let option = {
                            label:element.Name,
                            value:element.Id
                        };
                        temp.push(option);
                    });
                    this.benefitOptions = temp;
                    console.log('benefitOptions'+JSON.stringify(this.benefitOptions));
                    this.showSpinner = false;
                }
            })
            .catch(error => {
                console.log('error'+JSON.stringify(error));
                this.showSpinner = false;
            });
        }
    }

    handleBenefit(event){
        this.benefitId = event.detail.value;
    }

    // Track selection changes and update count text with batch size/1000 cap
    handleRowSelection(event){
        const selected = event.detail.selectedRows || [];
        const count = selected.length || 0;
        if(count > this.batchSize){
            this.selectedCountText = `${this.batchSize} selected (display limit reached)`;
        }else{
              const remainingCount = this.totalMemberCount - this.currentOffset;
            this.selectedCountText = `${count} selected of ${remainingCount} total members`;
        }
    }

    handleLeaveContactSource(event){
        this.leaveContactSource = event.detail.value;
    }
}