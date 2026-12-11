// Delete all demo data created by seed-demo-data.apex (Accounts tagged AccountNumber 'DEMO-xxxx').
// Run: sf apex run --file scripts/apex/cleanup-demo-data.apex

Set<Id> accountIds = new Map<Id, Account>(
    [SELECT Id FROM Account WHERE AccountNumber LIKE 'DEMO-%']
).keySet();

List<Task> tasks = [SELECT Id FROM Task WHERE WhatId IN :accountIds];
List<Event> events = [SELECT Id FROM Event WHERE WhatId IN :accountIds];
List<Case> cases = [SELECT Id FROM Case WHERE AccountId IN :accountIds];
List<Opportunity> opportunities = [SELECT Id FROM Opportunity WHERE AccountId IN :accountIds];
List<Contact> contacts = [SELECT Id FROM Contact WHERE AccountId IN :accountIds];

delete tasks;
delete events;
delete cases;
delete opportunities;
delete contacts;
delete [SELECT Id FROM Account WHERE Id IN :accountIds];

// Print log
System.debug(LoggingLevel.ERROR, 'Demo data deleted: '
    + accountIds.size() + ' Accounts, '
    + contacts.size() + ' Contacts, '
    + opportunities.size() + ' Opportunities, '
    + cases.size() + ' Cases, '
    + tasks.size() + ' Tasks, '
    + events.size() + ' Events');
