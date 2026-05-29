/**
 * Created by rickm on 11/11/2025.
 */

@IsTest
private class BlockedLoginEventConditionTest {
    @isTest
    static void testEvaluateWithBlockedCountry() {
        LoginEvent testEvent = new LoginEvent(
                UserId = UserInfo.getUserId(),
                Username = UserInfo.getUserName(),
                Country = 'TestCountry',
                SourceIp = '192.168.1.1',
                EventDate = System.now()
        );

        Test.startTest();

        BlockedLoginEventCondition condition = new BlockedLoginEventCondition();

        Boolean result = condition.evaluate((SObject)testEvent);
        Boolean result1 = condition.evaluate((SObject)null);

        Test.stopTest();
    }
}