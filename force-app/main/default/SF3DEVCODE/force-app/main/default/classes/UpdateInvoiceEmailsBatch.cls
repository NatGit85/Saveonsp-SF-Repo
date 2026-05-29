/*
Name: UpdateInvoiceEmailsBatch

Purpose:  Builds a comma separated list of email addresses on accounts where the contacts have ACR roles of either "Billing POC" or "Invoice POC" and
          are active.  The email list is stored in Account.Invoice_Emails__c and is used in the Netsuite integration.  Netsuite will send invoices
          to the email addresses contained in the list.
      
      To run the batch job manually from the dev console, enter the following in the anonymous window:
      
          Id batchJobId = Database.executeBatch(new UpdateInvoiceEmailsBatch(), 200);
          
      To schedule the job to run hourly, enter the following into the cron expression field: 0 0 * * * ?    
      
Introduced: January release 2025 via SFT-3692

Modifications:
       SFT-nnnn:           
      

*/

global class UpdateInvoiceEmailsBatch implements Database.Batchable<SObject>, Database.Stateful, Schedulable {
    
    // Static variable to collect emails across all batches
    private Map<Id, Set<String>> globalAccountEmailMap = new Map<Id, Set<String>>();

    // Query to fetch AccountContactRelation records
    global Database.QueryLocator start(Database.BatchableContext bc) {
        return Database.getQueryLocator([
            SELECT AccountId, ContactId, Contact.Email 
            FROM AccountContactRelation 
            WHERE Roles INCLUDES ('Billing POC', 'Invoice POC') 
            AND IsActive = true
            AND Contact.Email != null
            ORDER BY AccountId
        ]);
    }

    // Process the records in batches
    global void execute(Database.BatchableContext bc, List<AccountContactRelation> scope) {
        for (AccountContactRelation acr : scope) {
            if (!globalAccountEmailMap.containsKey(acr.AccountId)) {
                globalAccountEmailMap.put(acr.AccountId, new Set<String>());
            }
            globalAccountEmailMap.get(acr.AccountId).add(acr.Contact.Email);
        }
    }

    // Finish method: Perform the actual update here
    global void finish(Database.BatchableContext bc) {
        List<Account> accountsToUpdate = new List<Account>();

        for (Id accountId : globalAccountEmailMap.keySet()) {
            Account acc = new Account(
                Id = accountId,
                Invoice_Emails__c = String.join(new List<String>(globalAccountEmailMap.get(accountId)), ',')
            );
            accountsToUpdate.add(acc);
        }

        // Perform the update
        if (!accountsToUpdate.isEmpty()) {
            update accountsToUpdate;
        }

        System.debug('Batch process completed. Accounts updated: ' + accountsToUpdate.size());
    }

    // Schedulable method to schedule the batch
    global void execute(SchedulableContext sc) {
        Database.executeBatch(new UpdateInvoiceEmailsBatch(), 200);
    }
}