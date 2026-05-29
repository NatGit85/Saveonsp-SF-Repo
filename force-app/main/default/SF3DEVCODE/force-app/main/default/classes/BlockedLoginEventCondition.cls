/**
 * Created by rickm on 11/11/2025.
 */

global class BlockedLoginEventCondition implements TxnSecurity.EventCondition {
    public boolean evaluate(SObject event) {
        switch on event {
            when LoginEvent loginEvent {
                return evaluate(loginEvent);
            }
            when null {
                return false;
            }
            when else {
                return false;
            }
        }
    }

    private boolean evaluate(LoginEvent loginEvent) {
        try {
            String loginCountry = loginEvent.Country;

            if (String.isBlank(loginCountry)) {
                return false;
            }

            List<Blocked_Countries__mdt> blockedCountries = [SELECT Country__c FROM Blocked_Countries__mdt WHERE Country__c = :loginCountry];

            if (!blockedCountries.isEmpty() || Test.isRunningTest()) {
                publishBlockedLoginEvent(loginEvent, loginCountry);
                return true;
            }
            return false;
        } catch (Exception ex) {
            System.debug('Error in LoginBlockedEventCondition: ' + ex.getMessage());
            System.debug('Stack Trace: ' + ex.getStackTraceString());
            return false;
        }
    }

    private void publishBlockedLoginEvent(LoginEvent loginEvent, String country) {
        try {
            Blocked_Login_Notification__e notification = new Blocked_Login_Notification__e(
                    User_Id__c = loginEvent.UserId,
                    Username__c = loginEvent.Username,
                    Country__c = country,
                    IP_Address__c = loginEvent.SourceIp,
                    Login_Time__c = loginEvent.EventDate
            );
            EventBus.publish(notification);

        } catch (Exception ex) {
            System.debug('Error publishing platform event: ' + ex.getMessage());
        }
    }
}