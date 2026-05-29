import { LightningElement, api, track } from 'lwc';

export default class SearchParentComponent extends LightningElement {
    @api recordId;

    @track campaignId = null;
    @track benefitId = null;

    get resolvedCampaignId() {
        return this.campaignId ?? this.recordId;
    }

    handleCampaignSelection(event) {
        this.campaignId = event.detail.campaignId;
        this.benefitId = event.detail.benefitId;
    }
}