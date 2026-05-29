import { LightningElement, track } from 'lwc';
import searchCampaigns from '@salesforce/apex/CampaignBenefitController.searchCampaigns';
import getBenefitName from '@salesforce/apex/CampaignBenefitController.getBenefitName';

export default class SearchMemberBenefit extends LightningElement {
    @track searchKey = '';
    @track campaigns = [];
    @track selectedCampaign = {};
    @track showDropdown = false;
    @track benefitName = '';

    // Handles campaign lookup input
    handleSearchChange(event) {
        this.searchKey = event.target.value;
        if (this.searchKey.length > 2) {
            this.fetchCampaigns();
        } else {
            this.showDropdown = false;
        }
    }
    async fetchCampaigns() {
        try {
            const result = await searchCampaigns({ searchTerm: this.searchKey });
            console.log('Raw Campaign Data:', result); // Debugging Line
    
            if (Array.isArray(result) && result.length > 0) {
                this.campaigns = result.map(campaign => ({
                    Id: campaign.Id,
                    Name: campaign.Name,
                    Status: campaign.Status || 'N/A',
                    Type: campaign.TypeFormula__c ? campaign.TypeFormula__c : 'N/A',  // Type handling
                    SubType: campaign.Sub_Type__c || 'N/A',
                    EffectiveDate: campaign.Effective_Date__c ? this.formatDate(campaign.Effective_Date__c) : 'N/A',
                    BenefitName: campaign.Benefit__r ? campaign.Benefit__r.Name : 'N/A',
                    BenefitId: campaign.Benefit__c
                }));
                console.log('Processed Campaigns:', this.campaigns); // Debugging Line
                this.showDropdown = true;
            } else {
                this.campaigns = [];
                this.showDropdown = false;
            }
        } catch (error) {
            console.error('Error fetching campaigns:', error);
            this.campaigns = [];
            this.showDropdown = false;
        }
    }    

    // Handles campaign selection
    handleCampaignSelect(event) {
        const campaignId = event.currentTarget.dataset.id;
        this.selectedCampaign = this.campaigns.find(c => c.Id === campaignId);
        this.showDropdown = false; // Close the dropdown
    
        // Fetch the Benefit Name using Benefit__c field
        if (this.selectedCampaign.BenefitId) {
            this.fetchBenefitName(this.selectedCampaign.BenefitId);
        } else {
            this.benefitName = 'No Benefit Assigned';
        }
    
        // Dispatch event with all required campaign details
        this.dispatchEvent(new CustomEvent('campaignselected', {
            detail: {
                campaignId: this.selectedCampaign.Id,
                clientId: this.selectedCampaign.Client__c || null,
                benefitId: this.selectedCampaign.BenefitId || null
            }
        }));
    }

    async fetchBenefitName(benefitId) {
        try {
            const result = await getBenefitName({ benefitId: benefitId });
            this.benefitName = result ? result : 'No Benefit Found';
        } catch (error) {
            console.error('Error fetching benefit name:', error);
            this.benefitName = 'Error Fetching Benefit';
        }
    }

    // Helper function to format date in MM-DD-YYYY format
        formatDate(dateString) {
        if (!dateString) return 'N/A';
        const dateObj = new Date(dateString);
        if (isNaN(dateObj)) return 'Invalid Date'; // Handle invalid date strings
        const month = (dateObj.getUTCMonth() + 1).toString().padStart(2, '0'); // Ensure 2 digits
        const day = dateObj.getUTCDate().toString().padStart(2, '0'); // Ensure 2 digits
        const year = dateObj.getUTCFullYear();
        return `${month}-${day}-${year}`;
    }
}