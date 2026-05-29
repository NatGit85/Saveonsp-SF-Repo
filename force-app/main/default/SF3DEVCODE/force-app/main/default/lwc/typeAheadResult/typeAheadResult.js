import { LightningElement, api } from 'lwc';

export default class TypeAheadResult extends LightningElement {
    
    @api recordId;
    @api recordName;
    @api recordSubText;
    @api iconName;
    
    searchResultSelected () {
        console.log('clicked!');
        let searchResult = {
            recordName: this.recordName,
            recordId: this.recordId,
            recordSubText: this.recordSubText
        };

        const selectedResult = new CustomEvent('resultselected', {
            detail: { selectedResult: searchResult },
        });

        // Fire the custom event
        this.dispatchEvent(selectedResult);
    }
}