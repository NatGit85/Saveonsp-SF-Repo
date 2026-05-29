global class DeactivateMembersClientMembersBatch implements Database.Batchable<sObject> {
    global Database.QueryLocator start(Database.BatchableContext bc) {
        String query = 'SELECT Active__c, Client__c, Client__r.Client_Termination_Date__c, Client__r.Run_Deactivate_Members_Batch__c, Member__c, Start_Date__c, End_Date__c' +
                ' FROM Client_Member__c WHERE Client__r.Run_Deactivate_Members_Batch__c = TRUE AND Member__r.Prescribed_Drugs_Enrolled__c = 0 AND Active__c = TRUE';

        return Database.getQueryLocator(query);
    }

    global void execute(Database.BatchableContext bc, List<Client_Member__c> clientMembersList) {
        List<Client_Member__c> cmsList = new List<Client_Member__c>();
        Set<Id> clientIds = new Set<Id>();

        System.debug('clientMembersList value: ' + clientMembersList);

        for(Client_Member__c cm: clientMembersList){
            // Only update Active Client Members.
            if(cm.Active__c) {
                cm.Active__c = false;
                cm.End_Date__c = cm.Client__r.Client_Termination_Date__c;

                // If the Start Date is before the End Date, set the Start Date to the End Date. This gets around the Validation Rule that prevents Users from manually doing this.
                if (cm.Start_Date__c > cm.End_Date__c) {
                    cm.Start_Date__c = cm.End_Date__c;
                }

                cmsList.add(cm);
            }
        }

        System.debug('cmsList value: ' + cmsList);

        update cmsList;
    }

    global void finish(Database.BatchableContext bc) {
        // Run the DeactivateMembersContactsBatch batch and update the related Contacts.
        DeactivateMembersContactsBatch dmcBatch = new DeactivateMembersContactsBatch();

        Integer batchSizeInt = Integer.valueOf(Label.Deactivate_Members_Batch_Size);

        Database.executeBatch(dmcBatch, batchSizeInt);
    }
}