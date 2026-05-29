public with sharing class TertiaryIdWebServiceCallout {
    @AuraEnabled
    public static String generateTertiaryId(String clientMemberId) {
        try {
            if (String.isBlank(clientMemberId)) {
                throw new AuraHandledException('Client Member ID is required.');
            }
            String tertiaryId = makeTertiaryIdCallout(clientMemberId);
            updateClientMemberTertiaryId(clientMemberId, tertiaryId);
            return tertiaryId;

        } catch (Exception e) {
            System.debug('Error in generateTertiaryId: ' + e.getMessage());
            throw new AuraHandledException('Error generating Tertiary ID: ' + e.getMessage());
        }
    }

    private static String makeTertiaryIdCallout(String clientMemberId) {
        String endpoint = 'callout:Tertiary_ID_API/api/tertiary/' + clientMemberId;

        Http http = new Http();
        HttpRequest request = new HttpRequest();
        request.setEndpoint(endpoint);
        request.setMethod('GET');
        request.setTimeout(120000);
        request.setHeader('Content-Type', 'application/json');
        request.setHeader('Accept', 'application/json');

        HttpResponse response = http.send(request);

        if (response.getStatusCode() == 200) {
            List<Object> responseBody = (List<Object>) JSON.deserializeUntyped(response.getBody());
            Map<String, Object> firstItem = (Map<String, Object>) responseBody[0];
            String tertiaryId = (String) firstItem.get('Tertiary_ID__c');

            if (String.isBlank(tertiaryId)) {
                throw new CalloutException('Tertiary ID not found in response.');
            }

            return tertiaryId;

        } else {
            throw new CalloutException('HTTP Error: ' + response.getStatusCode() + ' - ' + response.getStatus());
        }
    }

    private static void updateClientMemberTertiaryId(String clientMemberId, String tertiaryId) {
        Client_Member__c clientMember = new Client_Member__c(
                Id = clientMemberId,
                Tertiary_ID__c = tertiaryId
        );

        try {
            update clientMember;
            System.debug('Successfully updated Client Member ' + clientMemberId + ' with Tertiary ID: ' + tertiaryId);
        } catch (DMLException e) {
            throw new AuraHandledException('Failed to update Client Member: ' + e.getMessage());
        }
    }

    public class TertiaryIdResponse {
        public String tertiaryId;
        public String status;
        public String message;
    }
}