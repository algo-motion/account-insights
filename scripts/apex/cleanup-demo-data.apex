// seed-demo-data.apex で作成したデモデータ（AccountNumber が 'DEMO-xxxx' の取引先）をすべて削除する。
// 実行: sf apex run --file scripts/apex/cleanup-demo-data.apex

Set<Id> accountIds = new Map<Id, Account>(
    [SELECT Id FROM Account WHERE AccountNumber LIKE 'DEMO-%']
).keySet();

List<Task> tasks = [SELECT Id FROM Task WHERE WhatId IN :accountIds];
List<Event> events = [SELECT Id FROM Event WHERE WhatId IN :accountIds];
List<Case> cases = [SELECT Id FROM Case WHERE AccountId IN :accountIds];
List<Opportunity> opportunities = [SELECT Id FROM Opportunity WHERE AccountId IN :accountIds];
List<Contact> contacts = [SELECT Id FROM Contact WHERE AccountId IN :accountIds];
List<Contract> contracts = [SELECT Id FROM Contract WHERE AccountId IN :accountIds];

delete tasks;
delete events;
delete cases;
delete opportunities;
delete contacts;
delete contracts;
delete [SELECT Id FROM Account WHERE Id IN :accountIds];

// ログを出力
System.debug(LoggingLevel.ERROR, 'デモデータを削除しました: '
    + accountIds.size() + ' 件の取引先、'
    + contacts.size() + ' 件の取引先責任者、'
    + opportunities.size() + ' 件の商談、'
    + cases.size() + ' 件のケース、'
    + tasks.size() + ' 件の ToDo、'
    + events.size() + ' 件の行動、'
    + contracts.size() + ' 件の契約');
