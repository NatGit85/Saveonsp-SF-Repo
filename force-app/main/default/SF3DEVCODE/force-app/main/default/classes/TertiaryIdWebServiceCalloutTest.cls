@IsTest
public class TertiaryIdWebServiceCalloutTest {

    @TestSetup
    static void setupTestData() {
        Id memberRtId = Schema.SObjectType.Account
            .getRecordTypeInfosByName()
            .get('Member Account')
            .getRecordTypeId();
            
        Id clientRtId = Schema.SObjectType.Account
            .getRecordTypeInfosByName()
            .get('Client Account')
            .getRecordTypeId();    
    
        Account memberAcct = new Account(
                Name = 'Test Member Account',
                RecordtypeId = memberRtId
                );
        insert memberAcct;
         
        Account clientAcct = new Account(
                Name = 'Test Client Account',
                RecordtypeId = clientRtId,
                Business_Type__c = 'Labor',
                Carrier__c = '1234' 
                ); 
        insert clientAcct;
              
        Contact memberContact = new Contact(
                AccountId = memberAcct.id,
                FirstName = 'Jack',
                LastName = 'Spratt',
                email = 'jspratt@example.com',
                gender__c = 'Male',
                mailingCountry = 'United States',
                Birthdate = Date.newInstance(2000, 01, 01),
                mailingPostalCode = '34567'       
                );      
        insert memberContact;
        
        Benefit__c myBenefit = new Benefit__c(
                Name = 'Test',
                Client_Account__c = clientAcct.id,
                Service_Offering__c = 'Adapt',
                Service_Offering_Start_Date__c = Date.newInstance(2025, 01, 01),
                Service_Offering_End_Date__c = Date.newInstance(2039, 12, 31)
                );
                
        insert myBenefit;
                
        Client_Member__c testClientMember = new Client_Member__c(
                Client__c = clientAcct.Id,
                member__c = memberContact.id,
                Benefit__c = myBenefit.id,
                Start_Date__c = Date.newInstance(2025, 01, 01),
                End_Date__c = Date.newInstance(2039, 12, 31),
                Contact_Source__c = 'New'
        );
        insert testClientMember;
    }

    @IsTest
    static void testGenerateTertiaryIdSuccess() {
        Client_Member__c testClientMember = [SELECT Id, Tertiary_ID__c FROM Client_Member__c LIMIT 1];
        Test.setMock(HttpCalloutMock.class, new TertiaryIdCalloutMockSuccess());

        Test.startTest();
        String result = TertiaryIdWebServiceCallout.generateTertiaryId(testClientMember.Id);
        Test.stopTest();
    }

    @IsTest
    static void testGenerateTertiaryIdHttpError() {
        Client_Member__c testClientMember = [SELECT Id, Tertiary_ID__c FROM Client_Member__c LIMIT 1];
        Test.setMock(HttpCalloutMock.class, new TertiaryIdCalloutMockError());

        Test.startTest();
        try {
            TertiaryIdWebServiceCallout.generateTertiaryId(testClientMember.Id);
        } catch (AuraHandledException e) {
        }
        Test.stopTest();
    }

    @IsTest
    static void testGenerateTertiaryIdBlankClientMemberId() {
        Test.startTest();
        try {
            TertiaryIdWebServiceCallout.generateTertiaryId('');
        } catch (AuraHandledException e) {
        }
        Test.stopTest();
    }

    @IsTest
    static void testGenerateTertiaryIdInvalidResponse() {
        Client_Member__c testClientMember = [SELECT Id, Tertiary_ID__c FROM Client_Member__c LIMIT 1];
        Test.setMock(HttpCalloutMock.class, new TertiaryIdCalloutMockInvalid());

        Test.startTest();
        try {
            TertiaryIdWebServiceCallout.generateTertiaryId(testClientMember.Id);
        } catch (AuraHandledException e) {
        }
        Test.stopTest();
    }

    public class TertiaryIdCalloutMockSuccess implements HttpCalloutMock {
        public HttpResponse respond(HttpRequest request) {
            HttpResponse response = new HttpResponse();
            response.setStatusCode(200);
            response.setStatus('OK');

            List<Map<String, Object>> responseBody = new List<Map<String, Object>>();
            Map<String, Object> firstItem = new Map<String, Object>();
            firstItem.put('Tertiary_ID__c', 'TEST-TERTIARY-12345');
            responseBody.add(firstItem);

            response.setBody(JSON.serialize(responseBody));
            response.setHeader('Content-Type', 'application/json');

            return response;
        }
    }

    public class TertiaryIdCalloutMockError implements HttpCalloutMock {
        public HttpResponse respond(HttpRequest request) {
            HttpResponse response = new HttpResponse();
            response.setStatusCode(401);
            response.setStatus('Unauthorized');
            response.setBody('{"error": "Unauthorized"}');
            response.setHeader('Content-Type', 'application/json');

            return response;
        }
    }

    public class TertiaryIdCalloutMockInvalid implements HttpCalloutMock {
        public HttpResponse respond(HttpRequest request) {
            HttpResponse response = new HttpResponse();
            response.setStatusCode(200);
            response.setStatus('OK');

            List<Map<String, Object>> responseBody = new List<Map<String, Object>>();
            Map<String, Object> firstItem = new Map<String, Object>();
            firstItem.put('status', 'success');
            responseBody.add(firstItem);

            response.setBody(JSON.serialize(responseBody));
            response.setHeader('Content-Type', 'application/json');

            return response;
        }
    }
}