trigger BlockedLoginNotificationTrigger on Blocked_Login_Notification__e (after insert) {
    List<Messaging.SingleEmailMessage> emails = new List<Messaging.SingleEmailMessage>();
    String owdEmailAddress = System.Label.Organization_Wide_Email_Address;

    OrgWideEmailAddress[] owdAddresses = [SELECT Id, Address 
                                          FROM OrgWideEmailAddress 
                                          WHERE Address =:owdEmailAddress];

    for (Blocked_Login_Notification__e event : Trigger.new) {
        Messaging.SingleEmailMessage email = new Messaging.SingleEmailMessage();

        if (!owdAddresses.isEmpty()) {
            email.setOrgWideEmailAddressId(owdAddresses[0].Id);
        }

        String adminEmail = System.Label.Admin_Email;
        List<String> emailAddresses = adminEmail.split(';');

        for (Integer i = 0; i < emailAddresses.size(); i++) {
            emailAddresses[i] = emailAddresses[i].trim();
        }

        email.setToAddresses(emailAddresses);
        email.setSubject('ALERT: Blocked Login Attempt from ' + event.Country__c);
        
        String emailBody = 'A login attempt was blocked:\n\n' +
                          'Username: ' + event.Username__c + '\n' +
                          'User ID: ' + event.User_Id__c + '\n' +
                          'Country: ' + event.Country__c + '\n' +
                          'IP Address: ' + event.IP_Address__c + '\n' +
                          'Time: ' + event.Login_Time__c + '\n\n' +
                          'This login was blocked due to country restrictions.';
        
        email.setPlainTextBody(emailBody);
        email.setSaveAsActivity(false);
        emails.add(email);
    }
    
    if (!emails.isEmpty()) {
        try {
            Messaging.SendEmailResult[] results = Messaging.sendEmail(emails);
            for (Messaging.SendEmailResult result : results) {
                if (result.isSuccess()) {
                    System.debug('Email sent successfully');
                } else {
                    System.debug('Email failed: ' + result.getErrors());
                }
            }
        } catch (Exception ex) {
            System.debug('ERROR sending email: ' + ex.getMessage());
        }
    }
}