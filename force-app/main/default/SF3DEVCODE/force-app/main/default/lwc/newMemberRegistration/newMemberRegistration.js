import { LightningElement, api, track } from 'lwc';
import { ShowToastEvent } from 'lightning/platformShowToastEvent';
import { NavigationMixin } from 'lightning/navigation';
import confirmRegCode from '@salesforce/apex/CustomSelfRegistrationController.confirmRegCode';
import updateContact from '@salesforce/apex/CustomSelfRegistrationController.updateContact';

export default class NewMemberRegistration extends NavigationMixin(LightningElement) {

    startLoading = false;
    isLoaded = false;
    
    providedRegCode = '';
    passwordValue = '';
    passwordConfirmValue = '';
    registrationContact = {};
    contRecord = {};
    passwordMessage = '';
    
    confEnabled = false;
    regCodeNotConfirmed = false;
    isRegCodeConfirmed = false;
    allowCreate = false;
    isRegistered = false;

    _country = 'United States';

    countryProvinceMap = {
        "United States": [
            {label: "Alaska", value: "Alaska"},
            {label: "Alabama", value: "Alabama"},
            {label: "Arkansas", value: "Arkansas"},
            {label: "Arizona", value: "Arizona"},
            {label: "California", value: "California"},
            {label: "Colorado", value: "Colorado"},
            {label: "Connecticut", value: "Connecticut"},
            {label: "Delaware", value: "Delaware"},
            {label: "Florida", value: "Florida"},
            {label: "Georgia", value: "Georgia"},
            {label: "Hawaii", value: "Hawaii"},
            {label: "Iowa", value: "Iowa"},
            {label: "Idaho", value: "Idaho"},
            {label: "Illinois", value: "Illinois"},
            {label: "Indiana", value: "Indiana"},
            {label: "Kansas", value: "Kansas"},
            {label: "Kentucky", value: "Kentucky"},
            {label: "Louisiana", value: "Louisiana"},
            {label: "Massachusetts", value: "Massachusetts"},
            {label: "Maryland", value: "Maryland"},
            {label: "Maine", value: "Maine"},
            {label: "Michigan", value: "Michigan"},
            {label: "Minnesota", value: "Minnesota"},
            {label: "Missouri", value: "Missouri"},
            {label: "Mississippi", value: "Mississippi"},
            {label: "Montana", value: "Montana"},
            {label: "North Carolina", value: "North Carolina"},
            {label: "North Dakota", value: "North Dakota"},
            {label: "Nebraska", value: "Nebraska"},
            {label: "New Hampshire", value: "New Hampshire"},
            {label: "New Jersey", value: "New Jersey"},
            {label: "New Mexico", value: "New Mexico"},
            {label: "Nevada", value: "Nevada"},
            {label: "New York", value: "New York"},
            {label: "Ohio", value: "Ohio"},
            {label: "Oklahoma", value: "Oklahoma"},
            {label: "Oregon", value: "Oregon"},
            {label: "Pennsylvania", value: "Pennsylvania"},
            {label: "Rhode Island", value: "Rhode Island"},
            {label: "South Carolina", value: "South Carolina"},
            {label: "South Dakota", value: "South Dakota"},
            {label: "Tennessee", value: "Tennessee"},
            {label: "Texas", value: "Texas"},
            {label: "Utah", value: "Utah"},
            {label: "Virginia", value: "Virginia"},
            {label: "Vermont", value: "Vermont"},
            {label: "Washington", value: "Washington"},
            {label: "West Virginia", value: "West Virginia"},
            {label: "Wisconsin", value: "Wisconsin"},
            {label: "Wyoming", value: "Wyoming"}
        ]
    };

    countryOptions = [
        { label: 'United States', value: 'United States' }
    ];

    
    get getProvinceOptions() {
        return this.countryProvinceMap['United States'];
    }
    get getCountryOptions() {
        return this.countryOptions;
    }
    get getCountry() {
        return this.contRecord.Country;
    }

    get getState() {
        return this.contRecord.State;
    }

    connectedCallback() {
        
    }

    doSave() {
        this.startLoading = true;
        updateContact({contObjJson : JSON.stringify(this.registrationContact)})
            .then(result => {
                this.startLoading = false;
                this.showToastMessage('Registration Completed!', 'Your registration has been successfully completed!', 'success');
                this.isRegistered = true;
            })
            .catch(error => {
                this.showToastMessage('An Error Occurred', error.body.message, 'error');
                this.startLoading = false;
                this.isRegistered = false;
            });
    }

    doCancel() {
        this.startLoading = true;
        this.registrationContact = {};
        this.contRecord = {};
        this.confEnabled = false;
        this.regCodeNotConfirmed = false;
        this.isRegCodeConfirmed = false;
        this.providedRegCode = '';
        this.isRegistered = false;
        this.startLoading = false;
        this.isLoaded = false;
    }

    enableConfirmation() {
        let regCode = this.providedRegCode;
        let firstName = this.registrationContact.FirstName;
        let lastName = this.registrationContact.LastName;

        if(regCode === null || regCode === '' || regCode === undefined ||
            firstName === null || firstName === '' || firstName === undefined ||
            lastName === null || lastName === '' || lastName === undefined) {
            this.confEnabled = false;
        } else {
            this.confEnabled = true;
        }
    }

    setRegCode(event) {
        this.providedRegCode = event.detail.value;

        this.enableConfirmation();
    }
    setFirstName(event) {
        this.registrationContact.FirstName = event.detail.value; 
        
        this.enableConfirmation();
    }
    setLastName(event) {
        this.registrationContact.LastName = event.detail.value;  

        this.enableConfirmation();
    }

    /*checkPasswords() {
        let passwordVal = this.passwordValue;
        let confirmPasswordVal = this.confirmedPasswordValue;

        if(passwordVal === '' || passwordVal === null || passwordVal === undefined ||
            confirmPasswordVal === '' || confirmPasswordVal === null || confirmPasswordVal === undefined) {
            this.allowCreate = false;
            this.passwordMessage = 'The passwords do not match.  Please check and try again.';
        } else {
            var pwRe = /^((?!.*[\s])(?=.*[A-Z])(?=.*\d).{8,50})/;
            var reResult = pwRe.exec(passwordVal);

            if(reResult === null) {
                this.allowCreate = false;
                this.passwordMessage = 'The password does not meet the security requirements. Please check and try again.';
            } else {
                this.allowCreate = true;
                this.passwordMessage = false;
            }
        }
    }

    setPassword(event) {
        this.passwordValue = event.detail.value;  

        this.checkPasswords();
    }
    setPasswordConfirm(event) {
        this.confirmedPasswordValue = event.detail.value;  

        this.checkPasswords();
    }*/

    doCodeConfirmation() {
        this.startLoading = true;
        confirmRegCode({regCode: this.providedRegCode, firstName: this.registrationContact.FirstName, lastName: this.registrationContact.LastName})
        .then(result => {
            if(result.response === 'success') {                
                this.showToastMessage('','Registration code confirmed!', 'success');
                this.contRecord = result.contactRecord;
                this.registrationContact = JSON.parse(JSON.stringify(this.contRecord));
                this.regCodeNotConfirmed = false;
                this.isRegCodeConfirmed = true;
                this.startLoading = false;
            } else {
                this.showToastMessage('','Registration code not confirmed.', 'error');
                this.contRecord = {};
                this.regCodeNotConfirmed = true;
                this.isRegCodeConfirmed = false;
                this.startLoading = false;
            }
        })
        .catch(error => {
            this.showToastMessage('An Error Occurred', error.body.message, 'error');
            this.startLoading = false;
        });
    }

    setEmail(event) {
        this.registrationContact.Email = event.detail.value;  
    }
    setPhone(event) {
        this.registrationContact.Phone = event.detail.value;  
    }
    setMobilePhone(event) {
        this.registrationContact.MobilePhone = event.detail.value;  
    }
    setAddress(event) {
        this.registrationContact.MailingStreet = event.detail.street;
        this.registrationContact.MailingCity = event.detail.city;  
        this.registrationContact.MailingState = event.detail.province;
        this.registrationContact.MailingCountry = event.detail.country;
        this.registrationContact.MailingPostalCode = event.detail.postalCode;
    }

    confirmContactFields() {
        if(this.checkNotNullEmpty(this.registrationContact.FirstName) &&
        this.checkNotNullEmpty(this.registrationContact.LastName) &&
        this.checkNotNullEmpty(this.registrationContact.Email) &&
        (this.checkNotNullEmpty(this.registrationContact.Phone)||this.checkNotNullEmpty(this.registrationContact.MobilePhone)) &&
        this.checkNotNullEmpty(this.registrationContact.MailingStreet) &&
        this.checkNotNullEmpty(this.registrationContact.MailingCity) &&
        this.checkNotNullEmpty(this.registrationContact.MailingState) &&
        this.checkNotNullEmpty(this.registrationContact.MailingCountry) &&
        this.checkNotNullEmpty(this.registrationContact.MailingPostalCode)) {
            this.doSave();
        } else {
            this.showToastMessage('Missing Fields', 'You must provide an email address, phone or mobile phone, and a complete address.', 'error');
        }
    }

    checkNotNullEmpty(passedValue) {
        if(passedValue === '' || passedValue === null || passedValue === undefined) {
            return false;
        } else {
            return true;
        }
    }

    showToastMessage(title, message, variant) {
        this.dispatchEvent(
            new ShowToastEvent({
            title: title,
            message: message,
            variant: variant,
            }),
        );
    }
}