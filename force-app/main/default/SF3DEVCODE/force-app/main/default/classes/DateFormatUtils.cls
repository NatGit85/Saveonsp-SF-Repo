public with sharing class DateFormatUtils {
//***********************************************************
// Usage: used by the PA Date Calculator flow to format date field to strings with format mm/dd/yyyy
// Author: Jim McGrath
// Date: 9/1/2025
// Revisions: 
//
//************************************************************
    public class DateInputWrapper {
        @InvocableVariable(required=true)
        public Date inputDate;
    }

    public class DateOutputWrapper {
        @InvocableVariable
        public String formattedDate;
    }

    @InvocableMethod(label='Format Date as MM/dd/yyyy')
    public static List<DateOutputWrapper> formatDate(List<DateInputWrapper> inputs) {
        List<DateOutputWrapper> results = new List<DateOutputWrapper>();

        for (DateInputWrapper input : inputs) {
            DateOutputWrapper out = new DateOutputWrapper();

            if (input != null && input.inputDate != null) {
                // Convert Date -> DateTime at midnight, then format
                DateTime dt = DateTime.newInstance(input.inputDate, Time.newInstance(0,0,0,0));
                out.formattedDate = dt.format('MM/dd/yyyy'); // e.g., 09/01/2025
            } else {
                out.formattedDate = '';
            }

            results.add(out);
        }
        return results;
    }
}