@IsTest
private class DateFormatUtilsTest {
    @IsTest
    static void testFormatDate() {
        DateFormatUtils.DateInputWrapper inWrap = new DateFormatUtils.DateInputWrapper();
        inWrap.inputDate = Date.newInstance(2025, 9, 1); // Sept 1, 2025

        List<DateFormatUtils.DateOutputWrapper> res =
            DateFormatUtils.formatDate(new List<DateFormatUtils.DateInputWrapper>{ inWrap });

        System.assertEquals(1, res.size());
        System.assertEquals('09/01/2025', res[0].formattedDate);
    }
}