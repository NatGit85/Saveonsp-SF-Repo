import { LightningElement, wire, track } from 'lwc';
import getObjectMappings from '@salesforce/apex/FileProcessor.getObjectMappings';
import getCSVTemplates from '@salesforce/apex/FileProcessor.getCSVTemplates';
import processFile from '@salesforce/apex/FileProcessor.processFile';
import getCSVTemplateColumns from '@salesforce/apex/FileProcessor.getCSVTemplateColumns'; // 
import { ShowToastEvent } from 'lightning/platformShowToastEvent';

export default class DataLoader extends LightningElement {
    @track objectOptions = [];
    @track mappingOptions = [];
    @track columnMappings = [];
    @track uploadedFiles = [];
    selectedObject = '';
    selectedMapping = '';
    uploadedFileContent = null;
    uploadedFileName = '';
    expectedFields = {};
    errorMessage = '';
    errorFileContent = '';
    isMappingDisabled = true;
    isUploadDisabled = true;
    isProcessing = false;
    showMappingSummary = false;

    
    @track isDownloadTemplateEnabled = false;
    csvColumns = [];
    
    /**
     * Fetch available object mappings.
     */
    @wire(getObjectMappings)
    wiredObjects({ data, error }) {
        if (data) {
            this.objectOptions = data
                .map(obj => ({
                    label: obj.Object_Name__c,
                    value: obj.SObject_Name__c
                }))
                .sort((a, b) => a.label?.localeCompare(b.label, undefined, { sensitivity: 'base' }));
        } else if (error) {
            this.showToast('Error', 'Failed to fetch object mappings.', 'error');
            console.error('🚨 Error fetching object mappings:', error);
        }
    }

    /**
     * Handles object selection change and fetches CSV templates.
     */
    handleObjectChange(event) {
        this.selectedObject = event.detail.value;
        this.mappingOptions = [];
        this.isMappingDisabled = true;
        this.selectedMapping = '';

        
        this.isDownloadTemplateEnabled = false;
       
        getCSVTemplates({ sObjectName: this.selectedObject })
            .then(data => {
                this.mappingOptions = data.map(template => ({
                    label: template.Template_Name__c, value: template.DeveloperName
                }));
                this.isMappingDisabled = false;
            })
            .catch(error => {
                this.showToast('Error', 'Failed to fetch mapping templates.', 'error');
                console.error('🚨 Error fetching CSV templates:', error);
            });
    }

    /**
     * Handles mapping template selection and retrieves field mappings.
     */
    handleMappingChange(event) {
        this.selectedMapping = event.detail.value;
        this.isUploadDisabled = false;

        
        this.isDownloadTemplateEnabled = !!this.selectedMapping;
       

        getCSVTemplates({ sObjectName: this.selectedObject })
            .then(data => {
                const selectedTemplate = data.find(template => template.DeveloperName === this.selectedMapping);
                
                if (selectedTemplate && selectedTemplate.Field_Mappings__c) {
                    try {
                        console.log('📌 Raw Field Mapping JSON (Before Parsing):', selectedTemplate.Field_Mappings__c);

                        let cleanedJSON = selectedTemplate.Field_Mappings__c.trim();
                        if (cleanedJSON.startsWith('"') && cleanedJSON.endsWith('"')) {
                            cleanedJSON = cleanedJSON.slice(1, -1);
                        }

                        this.expectedFields = JSON.parse(cleanedJSON);
                        console.log('✅ Parsed Field Mappings:', this.expectedFields);
                    } catch (error) {
                        console.error('🚨 ERROR: Invalid field mapping format.', error);
                        this.showToast('Error', 'Invalid field mapping format. Check Debug Logs.', 'error');
                        this.expectedFields = {};
                    }
                }
            })
            .catch(error => {
                this.showToast('Error', 'Failed to fetch expected mappings.', 'error');
                console.error('🚨 Error fetching expected mappings:', error);
            });
    }

            
        handleDownloadTemplate() {
            if (!this.selectedMapping) {
                this.showToast('Error', 'Please select a Mapping to download template.', 'error');
                return;
            }

            getCSVTemplateColumns({ mappingName: this.selectedMapping })
                .then(result => {
                    if (result && result.length > 0) {
                        this.csvColumns = result;

                        // Defensive: Ensure content is not empty
                        let csvContent = this.csvColumns.join(',') + '\n';
                        if (!csvContent.trim()) {
                            this.showToast('Error', 'Template CSV is empty.', 'error');
                            return;
                        }

                        // Construct CSV Blob
                        const csvBlob = new Blob([csvContent], { type: 'application/octet-stream' }); // <-- MIME Fix

                        // Fallback-safe download using anchor tag
                        const link = document.createElement('a');
                        link.href = URL.createObjectURL(csvBlob);
                        link.setAttribute('download', `${this.selectedMapping}_Template.csv`);
                        document.body.appendChild(link);

                        // Trigger download
                        link.click();

                        // Cleanup
                        document.body.removeChild(link);
                    } else {
                        this.showToast('Error', 'No columns found for the selected mapping.', 'error');
                    }
                })
                .catch(error => {
                    console.error('Download Template Error:', JSON.stringify(error));
                    this.showToast('Error', 'Failed to generate template.', 'error');
                });
        }
    downloadCSVTemplate() {
        let csvContent = this.csvColumns.join(',') + '\n';
        const blob = new Blob([csvContent], { type: 'text/csv;charset=utf-8;' });
        const link = document.createElement('a');
        link.href = URL.createObjectURL(blob);
        link.download = `${this.selectedMapping}_Template.csv`;
        link.click();
    }
    

    /**
     * Handles file upload and reads content.
     */
    handleFileChange(event) {
        const file = event.target.files[0];

        if (!file) {
            this.showToast('Error', 'No file selected.', 'error');
            return;
        }

        this.uploadedFileName = file.name;
        const reader = new FileReader();
        reader.onload = () => {
            this.uploadedFileContent = reader.result;
            this.uploadedFiles.push(this.uploadedFileName);
            this.processCSV(reader.result);
        };
        reader.onerror = () => {
            this.showToast('Error', 'Error reading file.', 'error');
            this.uploadedFileContent = null;
        };
        reader.readAsText(file);
    }

    /**
     * Processes the uploaded CSV file and maps columns to expected fields.
     */
    processCSV(fileData) {
        const csvRows = fileData.split(/\r?\n/);
        const csvHeaders = csvRows[0] ? csvRows[0].split(',') : [];

        if (!csvHeaders.length) {
            this.showToast('Error', 'Invalid CSV file. No headers found.', 'error');
            return;
        }

        console.log('📌 Extracted CSV Headers:', csvHeaders);

        // Map CSV columns to expected Salesforce fields
        this.columnMappings = csvHeaders.map(header => ({
            csvColumn: header.trim(),
            mappedField: this.expectedFields[header.trim()] || 'Not Mapped'
        }));

        this.showMappingSummary = true;
        console.log('📌 Column Mappings:', this.columnMappings);
    }

    /**
     * Handles Upload confirmation and sends data to Apex.
     */
    async handleUpload() {
        if (!this.uploadedFileContent) {
            this.showToast('Error', 'Please upload a CSV file before confirming.', 'error');
            return;
        }

        this.isProcessing = true;

        try {
            const payload = {
                fileData: this.uploadedFileContent,
                objectName: this.selectedObject,
                mappingTemplate: this.selectedMapping,
                fileName: this.uploadedFileName
            };

            console.log('📌 Uploading CSV with payload:', payload);

            const result = await processFile({ request: JSON.stringify(payload) });

            if (result.error) {
                // Suppress detailed backend status; show neutral failure message
                this.showToast('Upload', 'File submission failed. Please contact the Salesforce team.', 'error');
            } else {
                // Confirm submission; status email will be sent upon completion
                 this.showToast('Submitted', 'CSV file processed successfully.', 'success'); // This needs to be 'success' for green
                this.resetForm();
            }
        } catch (error) {
            console.error('🚨 File processing error:', error);
            this.showToast('Error', 'File processing failed.', 'error');
        } finally {
            this.isProcessing = false;
        }
    }

    /**
     * Downloads the error file if available.
     */
    handleDownloadErrorFile() {
        if (this.errorFileContent) {
            const blob = new Blob([this.errorFileContent], { type: 'text/csv' });
            const link = document.createElement('a');
            link.href = URL.createObjectURL(blob);
            link.download = 'Error_File.csv';
            document.body.appendChild(link);
            link.click();
            document.body.removeChild(link);
        }
    }

    /**
     * Resets the form to its initial state.
     */
    resetForm() {
        this.selectedObject = '';
        this.selectedMapping = '';
        this.uploadedFileName = '';
        this.uploadedFiles = [];
        this.columnMappings = [];
        this.expectedFields = {};
        this.isMappingDisabled = true;
        this.isUploadDisabled = true;
        this.showMappingSummary = false;
        this.errorMessage = '';
        this.errorFileContent = '';
        
        this.isDownloadTemplateEnabled = false;
        
    }

    /**
     * Displays a success toast message.
     */
    // Success toast replaced by neutral submission message inside handleUpload to suppress status exposure
    showSuccessToast() {
        this.dispatchEvent(new ShowToastEvent({
            title: 'Submitted',
            message: 'File submitted for processing.',
            variant: 'info'
        }));
    }

    /**
     * Displays a toast message.
     */
    showToast(title, message, variant) {
        this.dispatchEvent(new ShowToastEvent({ title, message, variant }));
    }
}