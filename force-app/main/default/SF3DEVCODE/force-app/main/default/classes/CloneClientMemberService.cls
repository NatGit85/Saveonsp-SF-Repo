/*===============================================================================
 * CloneClientMemberService
 *===============================================================================
 * Purpose:
 *   Invocable Apex service called by the Clone Client Member Screen Flow.
 *   End-dates an existing Client Member and creates a new one in a single
 *   Apex transaction, eliminating the DML ordering problem that caused the
 *   trigger's overlap validation to fire incorrectly when the Flow performed
 *   two separate DML operations.
 *
 *   Because the update and insert occur in the same Apex transaction, the
 *   ClientMemberTriggerHandler sees the already-end-dated old CM when
 *   validating the new CM insert — no trigger bypass is needed. The trigger
 *   acts as the integrity safety net exactly as designed.
 *
 * SFT-XXXX - Clone Client Member Screen Flow fix:
 *   - Replaced Flow Update Records + Create Records DML with a single
 *     @InvocableMethod to guarantee update-before-insert ordering
 *   - Sets Active__c on both old and new CM based on whether today falls
 *     within each record's Start_Date__c / End_Date__c range; daily batch
 *     job (ClientMemberActivationBatch) maintains Active__c going forward
 *   - End_Date__c on new CM defaults to Default_Client_Member_End_Date
 *     custom label (12/31/2039) when not supplied by the Flow
 *   - No trigger bypass required — single Apex transaction guarantees the
 *     updated old CM is visible to the trigger when the new CM is inserted
 *
 * Dependencies:
 *   - ClientMemberTriggerHandler  (overlap and active validation on insert)
 *   - Custom Label: Default_Client_Member_End_Date
 *   - Screen Flow: Clone Client Member
 *===============================================================================
 */
public with sharing class CloneClientMemberService {

    public class CloneRequest {
        @InvocableVariable(label='Existing CM Id' required=true)
        public Id existingCMId;

        @InvocableVariable(label='New Start Date' required=true)
        public Date newStartDate;

        @InvocableVariable(label='New End Date' required=false)
        public Date newEndDate;

        @InvocableVariable(label='New Client Id' required=true)
        public Id newClientId;

        @InvocableVariable(label='New Benefit Id' required=true)
        public Id newBenefitId;

        @InvocableVariable(label='Contact Source' required=false)
        public String contactSource;

        @InvocableVariable(label='Tertiary ID' required=false)
        public String tertiaryId;

        @InvocableVariable(label='Cardholder ID' required=false)
        public String cardholderId;
    }

    public class CloneResult {
        @InvocableVariable(label='New CM Id')
        public Id newCMId;

        @InvocableVariable(label='Error Message')
        public String errorMessage;

        @InvocableVariable(label='Is Success')
        public Boolean isSuccess;
    }

    @InvocableMethod(label='Clone Client Member' description='End-dates existing CM and creates new CM in a single transaction. Active__c is set based on whether today falls within each CM start/end date range.')
    public static List<CloneResult> cloneClientMember(List<CloneRequest> requests) {
        List<CloneResult> results = new List<CloneResult>();

        for (CloneRequest req : requests) {
            CloneResult result = new CloneResult();
            try {
                result = processClone(req);
            } catch (Exception e) {
                result.isSuccess    = false;
                result.errorMessage = e.getMessage();
            }
            results.add(result);
        }
        return results;
    }

    private static CloneResult processClone(CloneRequest req) {
        CloneResult result = new CloneResult();
        Date today = Date.today();

        // 1. Query the existing CM — only fields needed to end-date it
        Client_Member__c existingCM = [
            SELECT Id,
                   Member__c,
                   Start_Date__c,
                   End_Date__c,
                   Active__c
            FROM Client_Member__c
            WHERE Id = :req.existingCMId
        ];

        // 2. End-date the existing CM to one day before the new CM start date.
        //    Set Active__c based on whether today still falls within the
        //    revised date range. The daily batch job will maintain this going
        //    forward, but we set it correctly here so the record is accurate
        //    immediately without waiting for the next batch run.
        existingCM.End_Date__c = req.newStartDate.addDays(-1);
        existingCM.Active__c   = (today >= existingCM.Start_Date__c &&
                                   today <= existingCM.End_Date__c);

        // 3. Build the new CM with all fields supplied by the Flow.
        //    End_Date__c defaults to the Default_Client_Member_End_Date custom
        //    label value (12/31/2039) when not provided by the Flow.
        //    Active__c reflects whether today falls within the new CM's range.
        Client_Member__c newCM = new Client_Member__c();
        newCM.Member__c         = existingCM.Member__c;
        newCM.Client__c         = req.newClientId;
        newCM.Start_Date__c     = req.newStartDate;
        newCM.End_Date__c       = (req.newEndDate != null)
                                    ? req.newEndDate
                                    : Date.valueOf(Label.Default_Client_Member_End_Date);
        newCM.Benefit__c        = req.newBenefitId;
        newCM.Contact_Source__c = req.contactSource;
        newCM.Tertiary_ID__c    = req.tertiaryId;
        newCM.Cardholder_ID__c  = req.cardholderId;
        newCM.Active__c         = (today >= req.newStartDate &&
                                   today <= newCM.End_Date__c);

        // 4. Update the old CM first, then insert the new CM.
        //    Both operations occur in the same Apex transaction so the trigger's
        //    overlap and active validation queries will see the already-updated
        //    old CM when the new CM insert fires — no bypass needed.
        update existingCM;
        insert newCM;

        result.isSuccess = true;
        result.newCMId   = newCM.Id;
        return result;
    }
}