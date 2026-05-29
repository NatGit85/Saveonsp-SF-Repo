import { LightningElement, track } from 'lwc';
import { ShowToastEvent } from 'lightning/platformShowToastEvent';
import loadUser from '@salesforce/apex/CommunityUserController.loadUser';
import updateUser from '@salesforce/apex/CommunityUserController.updateUser';
import updateToggle from '@salesforce/apex/CommunityUserController.updateToggle';
import Id from '@salesforce/user/Id';

export default class CommunityProfile extends LightningElement {

    startLoading = false;
    isLoaded = false;
    userId = Id;
    userRecord = {};
    userRecordToUpdate = {};
    userChanged = false;
    phoneCallSaving = false;
    emailSaving = false;
    textSaving = false;
    languageSaving = false;
    showLanguageTextbox = false;
    languageChanged = false;
    languageTextbox = '';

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
        return this.userRecord.rec.Country;
    }

    get getState() {
        return this.userRecord.rec.State;
    }

    connectedCallback() {
        this.loadUserProfile();
    }

    loadUserProfile() {
        this.startLoading = true;
        this.userChanged = false;
        loadUser({userId : this.userId})
            .then(result => {
                this.userRecord = result;

                //Default to only allow US addresses for now
                if(this.userRecord.rec.Country == undefined || this.userRecord.rec.Country == '' || this.userRecord.rec.Country == null) {
                    this.userRecord.rec.Country = 'United States';
                }

                if(this.userRecord.englishPrimary === false) {
                    this.languageTextbox = this.userRecord.otherLanguage;
                    this.showLanguageTextbox = true;
                }

                this.userRecordToUpdate = JSON.parse(JSON.stringify(this.userRecord));
                this.startLoading = false;
                this.isLoaded = true;
            })
            .catch(error => {
                this.showToastMessage('An Error Occurred', error.body.message, 'error');
                this.startLoading = false;
            });
    }

    doSave() {
        this.startLoading = true;
        updateUser({userObjJson : JSON.stringify(this.userRecordToUpdate.rec)})
            .then(result => {
                this.startLoading = false;
                this.showToastMessage('Profile Updated!', 'Your changes have been saved.', 'success');

                this.loadUserProfile();
            })
            .catch(error => {
                this.showToastMessage('An Error Occurred', error.body.message, 'error');
                this.startLoading = false;
            });
    }

    doCancel() {
        this.startLoading = true;
        this.userRecordToUpdate = JSON.parse(JSON.stringify(this.userRecord));
        this.userChanged = false;
        this.startLoading = false;
        this.isLoaded = false;
        this.loadUserProfile();
    }

    toggleSwitch(toggleVal, toggleName) {
        if(toggleName === 'Phone') {
            this.phoneCallSaving = true;
        } else if (toggleName == 'Text') {
            this.textSaving = true;
        } else if (toggleName == 'Email') {
            this.emailSaving = true;
        } else if (toggleName == 'Language') {
            this.languageSaving = true;
        }
        updateToggle({userId : this.userId, toggleName: toggleName, value: toggleVal, languageVal: this.languageTextbox})
            .then(result => {
                if(toggleName === 'Phone') {
                    this.phoneCallSaving = false;
                } else if (toggleName == 'Text') {
                    this.textSaving = false;
                } else if (toggleName == 'Email') {
                    this.emailSaving = false;
                } else if (toggleName == 'Language') {
                    this.languageSaving = false;
                    this.languageChanged = false;
                    this.userRecord.englishPrimary = toggleVal;
                    this.userRecord.otherLanguage = this.languageTextbox;
                }
                this.showToastMessage('Preferences Updated!', 'Your preferences have been saved.', 'success');
            })
            .catch(error => {
                this.showToastMessage('An Error Occurred', error.body.message, 'error');
                this.startLoading = false;
            });
    }

    setFirstName(event) {
        this.userRecordToUpdate.rec.FirstName = event.detail.value; 
        
        this.checkForChanges();
    }
    setLastName(event) {
        this.userRecordToUpdate.rec.LastName = event.detail.value;  

        this.checkForChanges();
    }
    setEmail(event) {
        this.userRecordToUpdate.rec.Email = event.detail.value;  

        this.checkForChanges();
    }
    setPhone(event) {
        this.userRecordToUpdate.rec.Phone = event.detail.value;  

        this.checkForChanges();
    }
    setMobilePhone(event) {
        this.userRecordToUpdate.rec.MobilePhone = event.detail.value;  

        this.checkForChanges();
    }
    setAddress(event) {
        this.userRecordToUpdate.rec.Street = event.detail.street;
        this.userRecordToUpdate.rec.City = event.detail.city;  
        this.userRecordToUpdate.rec.State = event.detail.province;
        this.userRecordToUpdate.rec.Country = event.detail.country;
        this.userRecordToUpdate.rec.PostalCode = event.detail.postalCode;
        
        this.checkForChanges();
    }
    setPhoneOptIn(event) {
        let toggleValue = !event.target.checked;

        this.toggleSwitch(toggleValue, 'Phone');
    }
    setTextOptIn(event) {
        let toggleValue = !event.target.checked;

        this.toggleSwitch(toggleValue, 'Text');
    }
    setEmailOptIn(event) {
        let toggleValue = !event.target.checked;

        this.toggleSwitch(toggleValue, 'Email');
    }
    setEnglishPreferred(event) {
        let toggleValue = event.target.checked;

        if(toggleValue === false) {
            this.showLanguageTextbox = true;
        } else {
            this.showLanguageTextbox = false;
            this.languageTextbox = '';
            this.toggleSwitch(true, 'Language');            
        }
    }
    setPreferredLanguage(event) {
        let textValue = event.detail.value;

        if(textValue != this.userRecord.otherLanguage && textValue != '' && textValue != undefined && textValue != null) {
            this.languageChanged = true;
            this.languageTextbox = textValue;
        } else {
            this.languageChanged = false;
        }
    }
    doLanguageSave() {
        this.toggleSwitch(false, 'Language');
    }
    doLanguageCancel() {
        if(this.userRecord.englishPrimary === true) {
            this.showLanguageTextbox = false;
            this.template.querySelector("lightning-input[data-lang-id=langtoggle]").checked = true;
        } else {
            this.showLanguageTextbox = false;
            this.languageTextbox = this.userRecord.otherLanguage;
            this.languageChanged = false;
            this.template.querySelector("lightning-input[data-lang-id=langval]").value = this.languageTextbox;
            this.showLanguageTextbox = true;
        }
    }

    checkForChanges() {
        let hasChanges = false;
        
        for(var fieldName in this.userRecordToUpdate) {
            if(fieldName === 'rec') {
                for(var userField in this.userRecordToUpdate.rec) {
                    if(this.userRecord.rec[userField] != this.userRecordToUpdate.rec[userField]) {
                        hasChanges = true;
                    }    
                }
            } else {
                if(this.userRecord[fieldName] != this.userRecordToUpdate[fieldName]) {
                    hasChanges = true;
                }
            }
        }

        this.userChanged = hasChanges;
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