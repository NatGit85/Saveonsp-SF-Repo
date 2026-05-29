public class SOSP_EmailTemplatePreviewController {

    public class PreviewRequest {
        @InvocableVariable(label='Template Id' required=true)
        public Id templateId;

        @InvocableVariable(label='Contact Id' required=true)
        public Id contactId;

        @InvocableVariable(label='What Id (optional)')
        public Id whatId;
    }

    public class PreviewResult {
        @InvocableVariable(label='Rendered Subject')
        public String renderedSubject;

        @InvocableVariable(label='Rendered Body (HTML)')
        public String renderedBody;

        @InvocableVariable(label='Rendered Body (Plain Text)')
        public String renderedBodyPlainText;

        @InvocableVariable(label='To Address')
        public String toAddress;

        @InvocableVariable(label='Success')
        public Boolean success;

        @InvocableVariable(label='Error Message')
        public String errorMessage;
    }

    @InvocableMethod(label='Preview Email Template' 
                     description='Renders an email template with merge fields for preview in a Screen Flow')
    public static List<PreviewResult> previewEmailTemplate(List<PreviewRequest> requests) {

        List<PreviewResult> results = new List<PreviewResult>();

        for (PreviewRequest req : requests) {
            PreviewResult result = new PreviewResult();

            try {
                // Fetch the contact's email address for the To field
                Contact con = [
                    SELECT Id, Email, Name 
                    FROM Contact 
                    WHERE Id = :req.contactId 
                    LIMIT 1
                ];

                // Render the template with merge fields resolved
                Messaging.SingleEmailMessage renderedMessage = 
                    Messaging.renderStoredEmailTemplate(
                        req.templateId,     // templateId
                        req.contactId,      // targetObjectId (resolves Contact merge fields)
                        req.whatId          // whatId (null is fine if not needed)
                    );

                result.renderedSubject       = renderedMessage.getSubject();
                result.renderedBody          = renderedMessage.getHtmlBody();
                result.renderedBodyPlainText = renderedMessage.getPlainTextBody();
                result.toAddress             = con.Email;
                result.success               = true;

            } catch (Exception e) {
                result.success       = false;
                result.errorMessage  = e.getMessage();
            }

            results.add(result);
        }

        return results;
    }
}