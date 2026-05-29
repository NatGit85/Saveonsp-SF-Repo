import { LightningElement, api, track } from 'lwc';
import { ShowToastEvent } from 'lightning/platformShowToastEvent';
import { NavigationMixin } from 'lightning/navigation';
import executeSoslSearch from '@salesforce/apex/TypeAheadSearchController.doSearch';

export default class TypeAheadSearch extends LightningElement {

    searchText;
    @api objectApiName;
    @api subTextField;
    @api iconName;
    @api fieldName;
    @api searchOption = 'ALL';
    @api omitIds = [];
    @api rowIndex;
    @api placeholderText;
    @track resultList = [];
    timer;

    startLoading = false;
    hasResults = false;
    @api resultSelected = false;
    @api selectedResult = {};

    searchObject (event) {
        let searchTerms = event.target.value;
        this.searchText = searchTerms;

        if(searchTerms.length >= 2) {
            this.doSearchObject();
            /*let localTimer = this.timer;
            clearTimeout(localTimer);
        
            let tempTimer = setTimeout(function(){
                this.doSearchObject();
                clearTimeout(localTimer);
                this.timer = null;
            }, 500);
        
            this.timer = localTimer;*/
        } else {
            this.hasResults = false;
            this.resultList = [];
            //$A.util.removeClass(component.find("searchResults"), "slds-is-open"); rework to remove slds-is-open via query-selector
        }
    }

    clearSearch (event) {
        //$A.util.removeClass(component.find("searchResults"), "slds-is-open"); rework to remove slds-is-open via query-selector
        let priorSearchResult = {...this.selectedResult};
        priorSearchResult.rowIndex = this.rowIndex;
        
        this.searchTerms = '';
        this.hasResults = false;
        this.resultList = [];
        this.selectedResult = {};
        this.resultSelected = false;

        const selectedResult = new CustomEvent('clearinput', {
            detail: { selectedResult: priorSearchResult },
        });

        this.dispatchEvent(selectedResult);

        // Fire the custom event
    }
    
    doSearchObject () {
        this.startLoading = true;
        executeSoslSearch({
            objectAPIName: this.objectApiName,
            subTextField: this.subTextField,
            searchCriteria: this.searchText,
            searchOption: this.searchOption,
            omitSpecificIds: this.omitIds,
        })
        .then((results) => {
            this.resultList = results;
            if(results.length>0) {
                this.hasResults = true;
            } else {
                this.hasResults = false;
            }
            //$A.util.addClass(component.find("searchResults"),"slds-is-open"); rework to add slds-is-open vai query-selector
            this.startLoading = false;
        })
        .catch((error) => {
            const errorEvent = new ShowToastEvent({
                title: 'An Error Occurred',
                message: error.body.message,
                variant: 'error'
            });
            this.dispatchEvent(errorEvent);
            this.startLoading = false;
        });
    }

    selectResult(event) {
        console.log('received: ' + JSON.stringify(event.detail.selectedResult));

        this.selectedResult = event.detail.selectedResult;
        let eventBubble = {...this.selectedResult};
        eventBubble.rowIndex = this.rowIndex;
        this.resultSelected = true;

        const selectedResult = new CustomEvent('updateinput', {
            detail: { selectedResult: eventBubble },
        });

        this.dispatchEvent(selectedResult);
    }
        
    showToastMessage(title, message, variant, type) {
        let mode = 'dismissable';
        if(type != '' && type != null && type != undefined) {
            mode = type;
        }
        this.dispatchEvent(
            new ShowToastEvent({
            title: title,
            message: message,
            variant: variant,
            mode: mode
            }),
        );
    }
}