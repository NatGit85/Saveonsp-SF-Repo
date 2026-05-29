import { LightningElement, track, api, wire } from 'lwc';
import { ShowToastEvent } from "lightning/platformShowToastEvent";
import { NavigationMixin } from 'lightning/navigation';
import { CloseActionScreenEvent } from 'lightning/actions';
import { refreshApex } from '@salesforce/apex';
import { getPicklistValues, getObjectInfo} from 'lightning/uiObjectInfoApi';
import PATIENT_STATUS from '@salesforce/schema/Contact.Patient_Status__c';
import CONTACT_OBJECT from '@salesforce/schema/Contact';
import CONTACT_SOURCE from '@salesforce/schema/Contact.Contact_Source__c';
import CAMPAIGN_STATUS from '@salesforce/schema/Contact.Call_Campaign_Status__c';
import getCount from '@salesforce/apex/AddMemberEventMembersController.getCount';
import addMembers from '@salesforce/apex/AddMemberEventMembersController.addMembers';

export default class AddMemberEventMembers extends LightningElement {

    @api recordId;

    @track recordTypeId;
    @track count = 0;
    @track contactIdSet;
    @track showSpinner = false;

    @track isSearchClicked = false;

    @track contactFailedList = [];

    @wire(getObjectInfo, { objectApiName: CONTACT_OBJECT })
    wiredObjectInfo({error, data}) {
    if (error) {
        console.log('error'+error);
    } else if (data) {
        const rtis = data.recordTypeInfos;
        this.recordTypeId = Object.keys(rtis).find(rti => rtis[rti].name === 'Member');
    }
    };

    @wire(getPicklistValues, {
    recordTypeId: "$recordTypeId",
    fieldApiName: PATIENT_STATUS
    })
    statusOptions;

    @wire(getPicklistValues, {
    recordTypeId: "$recordTypeId",
    fieldApiName: CONTACT_SOURCE
    })
    sourceOptions;

    @wire(getPicklistValues, {
    recordTypeId: "$recordTypeId",
    fieldApiName: CAMPAIGN_STATUS
    })
    campaignStatusOptions;


    @track pageData = {
        contactSource:"",
        patientStatus:"",
        goLiveDate:null,
        drugDate:null
    }

    @track callCampaignData = {
        callCampaignId:"",
        callCampaignStatus:""
    }

    handleChange(event){
        this.pageData[event.currentTarget.dataset.which] = event.detail.value;
    }

    handleSearch(){
        this.showSpinner = true;
        this.isSearchClicked = true;
        this.contactFailedList = [];
        getCount({inputString:JSON.stringify(this.pageData),recordId:this.recordId})
            .then(result => {
                console.log('result'+result);
                this.contactIdSet = JSON.parse(result);
                this.count = this.contactIdSet.length;
                this.showSpinner = false;
            })
            .catch(error => {
                this.showSpinner = false;
                console.log('error'+JSON.stringify(error));
                // TODO Error handling
            });
    }

    handleCallCampaignChange(event){
        this.callCampaignData.callCampaignStatus = event.detail.value;
    }

    handleAddMembers(){
        this.callCampaignData.callCampaignId = this.template.querySelector("[data-id='callCampaignField']").value;
        this.showSpinner = true;
        console.log('data'+JSON.stringify(this.callCampaignData));
        if((this.callCampaignData.callCampaignId && this.callCampaignData.callCampaignStatus)
           || (!this.callCampaignData.callCampaignId && !this.callCampaignData.callCampaignStatus)){
            this.contactFailedList = [];
            addMembers({recordId:this.recordId,inputString:JSON.stringify(this.callCampaignData),
                        contactIdSetString:JSON.stringify(this.contactIdSet)})
                .then(result => {
                    if(result != null){
                        this.dispatchEvent(
                            new ShowToastEvent({
                                title: 'Success',
                                message: 'Members created successfully!',
                                variant: 'success'
                            })
                        ); 
                        this.contactFailedList = JSON.parse(result);
                        this.showSpinner = false;
                    }else{
                        this.dispatchEvent(
                            new ShowToastEvent({
                                title: 'Success',
                                message: 'Members created successfully!',
                                variant: 'success'
                            })
                        ); 
                        this.resetData();
                        this.isSearchClicked = false;
                        this.showSpinner = false;
                    }
                })
                .catch(error => {
                    this.showSpinner = false;
                    console.log('error'+JSON.stringify(error));
                    // TODO Error handling
                });
        }else{
            this.dispatchEvent(
                new ShowToastEvent({
                    title: 'Error',
                    message: 'Please fill both the fields!',
                    variant: 'error'
                })
            );
            this.showSpinner = false; 
        }
    }

    handleCancel(){
        this.resetData();
    }

    resetData(){
        this.pageData = {
            contactSource:"",
            patientStatus:"",
            goLiveDate:null,
            drugDate:null
        };
        this.count = 0;
        this.isSearchClicked = false;
        this.callCampaignData = {
            callCampaignId:"",
            callCampaignStatus:""
        };
        this.contactFailedList = [];
    }
    // handleCancel() {
    //     this.closeModal();
    // }

    // closeModal() {
    //     this.dispatchEvent(new CloseActionScreenEvent());
    //     eval("$A.get('e.force:refreshView').fire();");
    // }
}