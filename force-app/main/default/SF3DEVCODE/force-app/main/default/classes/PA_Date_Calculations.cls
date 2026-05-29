public with sharing class PA_Date_Calculations {
    
    public class InputWrapper {
        @InvocableVariable(required=true)
        public Id pdId;
    }

    public class OutputWrapper {
        @InvocableVariable
        public Boolean isBlank;
    }

    @InvocableMethod(label='Check if Card Number is Blank')
    public static List<OutputWrapper> isCardNumberBlank(List<InputWrapper> inputs) {
        List<OutputWrapper> results = new List<OutputWrapper>();
        
        for (InputWrapper input : inputs) {
            Prescribed_Drug__c pd = [SELECT Card_Number__c FROM Prescribed_Drug__c WHERE Id = :input.pdId LIMIT 1];
            OutputWrapper output = new OutputWrapper();
            output.isBlank = String.isBlank(pd.Card_Number__c);
            results.add(output);
        }

        return results;
    }
}