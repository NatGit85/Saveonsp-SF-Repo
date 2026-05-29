@IsTest
private class PA_Date_CalculationsTest {
    @IsTest
    static void testIsCardNumberBlank() {
        // Create test data
        
        Contact myContact = new Contact(
          FirstName = 'Buffy',
          LastName = 'Turner',
          Gender__c = 'Male',
          Email = 'btanner@example.com',
          Birthdate = Date.newInstance(2000, 01, 01),
          Patient_Status__c = 'Eligible',
          MailingStreet = '123 Broadway',
          MailingState = 'MI',
          MailingCity = 'Detroit',
          MailingCountry = 'United States',
          MailingPostalCode = '48336',
          Cardholder_id__c = '11111-11119'
        );
        Insert myContact;  
        
        Drug__c mydrug1 = new Drug__c( Name = 'Test Drug 1' );
        Insert mydrug1;
        
        Drug__c mydrug2 = new Drug__c( Name = 'Test Drug 2' );
        Insert mydrug2;
        
        Prescribed_Drug__c drugWithCard = new Prescribed_Drug__c(
            Card_Number__c = '1234567-009',
            Contact__c = myContact.id,
            Drug__c = mydrug1.id
        );
        insert drugWithCard;

        Prescribed_Drug__c drugWithoutCard = new Prescribed_Drug__c(
            Card_Number__c = null,
            Contact__c = myContact.id,
            Drug__c = mydrug2.id
        );
        insert drugWithoutCard;

        // Wrap inputs
        PA_Date_Calculations.InputWrapper input1 = new PA_Date_Calculations.InputWrapper();
        input1.pdId = drugWithCard.Id;

        PA_Date_Calculations.InputWrapper input2 = new PA_Date_Calculations.InputWrapper();
        input2.pdId = drugWithoutCard.Id;

        List<PA_Date_Calculations.InputWrapper> inputs = new List<PA_Date_Calculations.InputWrapper>{ input1, input2 };

        // Call method
        List<PA_Date_Calculations.OutputWrapper> results = PA_Date_Calculations.isCardNumberBlank(inputs);

        System.assertEquals(2, results.size(), 'Should return two results');

        // First record has a Card_Number__c, so isBlank should be false
        System.assertEquals(false, results[0].isBlank, 'Expected isBlank = false for drugWithCard');

        // Second record has no Card_Number__c, so isBlank should be true
        System.assertEquals(true, results[1].isBlank, 'Expected isBlank = true for drugWithoutCard');
    }
}