// デモデータを投入する: 約 200 件の取引先と、取引先責任者・商談・ケース・ToDo・行動・契約。
// デモ取引先には AccountNumber 'DEMO-xxxx' を付ける（Description はロングテキストエリアで
// SOQL の検索条件に使えないため）。
// 実行:   sf apex run --file scripts/apex/seed-demo-data.apex
// 削除:   sf apex run --file scripts/apex/cleanup-demo-data.apex

Integer ACCOUNT_COUNT = 200;

Integer randInt(Integer min, Integer max) {
    return min + (Integer) Math.floor(Math.random() * (max - min + 1));
}

String pick(List<String> values) {
    return values[randInt(0, values.size() - 1)];
}

Date randDate(Integer offsetMin, Integer offsetMax) {
    return Date.today().addDays(randInt(offsetMin, offsetMax));
}

String slug(String value) {
    return value.toLowerCase().replaceAll('[^a-z0-9]', '');
}

void seed(Integer accountCount) {
    List<String> namePrefixes = new List<String>{
        'Saigon', 'Hanoi', 'Mekong', 'Lotus', 'Dragon', 'Pacific', 'Golden', 'Red River',
        'Phoenix', 'Bamboo', 'Highland', 'Coastal', 'Sunrise', 'Blue Ocean', 'Evergreen',
        'Silver', 'Northstar', 'Delta', 'Indochina', 'Apex'
    };
    List<String> nameCores = new List<String>{
        'Tech', 'Logistics', 'Foods', 'Pharma', 'Energy', 'Retail', 'Finance', 'Media',
        'Textiles', 'Construction', 'Software', 'Telecom', 'Agri', 'Motors', 'Healthcare'
    };
    List<String> nameSuffixes = new List<String>{
        'Solutions', 'Group', 'Corp', 'JSC', 'Holdings', 'Partners', 'Co., Ltd', 'Industries'
    };
    Map<String, String> industryByCore = new Map<String, String>{
        'Tech' => 'Technology', 'Logistics' => 'Transportation', 'Foods' => 'Food & Beverage',
        'Pharma' => 'Biotechnology', 'Energy' => 'Energy', 'Retail' => 'Retail',
        'Finance' => 'Banking', 'Media' => 'Media', 'Textiles' => 'Apparel',
        'Construction' => 'Construction', 'Software' => 'Technology',
        'Telecom' => 'Telecommunications', 'Agri' => 'Agriculture',
        'Motors' => 'Manufacturing', 'Healthcare' => 'Healthcare'
    };
    List<String> accountTypes = new List<String>{
        'Customer - Direct', 'Customer - Direct', 'Customer - Channel', 'Prospect', 'Prospect',
        'Channel Partner / Reseller', 'Installation Partner', 'Technology Partner'
    };
    List<String> ratings = new List<String>{ 'Hot', 'Warm', 'Warm', 'Cold' };
    List<List<String>> locations = new List<List<String>>{
        new List<String>{ 'Ho Chi Minh City', 'Vietnam' },
        new List<String>{ 'Ho Chi Minh City', 'Vietnam' },
        new List<String>{ 'Hanoi', 'Vietnam' },
        new List<String>{ 'Hanoi', 'Vietnam' },
        new List<String>{ 'Da Nang', 'Vietnam' },
        new List<String>{ 'Hai Phong', 'Vietnam' },
        new List<String>{ 'Can Tho', 'Vietnam' },
        new List<String>{ 'Singapore', 'Singapore' },
        new List<String>{ 'Bangkok', 'Thailand' },
        new List<String>{ 'Tokyo', 'Japan' }
    };
    List<String> firstNames = new List<String>{
        'Anh', 'Binh', 'Chi', 'Dung', 'Giang', 'Ha', 'Hai', 'Hoa', 'Hung', 'Huong', 'Khanh',
        'Lan', 'Linh', 'Long', 'Mai', 'Minh', 'Nam', 'Ngoc', 'Phuong', 'Quan', 'Son', 'Thao',
        'Trang', 'Tuan', 'Viet', 'Yen', 'David', 'Emily', 'Kenji', 'Sarah', 'Michael', 'Wei'
    };
    List<String> lastNames = new List<String>{
        'Nguyen', 'Tran', 'Le', 'Pham', 'Hoang', 'Huynh', 'Phan', 'Vu', 'Vo', 'Dang', 'Bui',
        'Do', 'Ho', 'Ngo', 'Duong', 'Ly', 'Smith', 'Tanaka', 'Lim', 'Chen'
    };
    List<String> titles = new List<String>{
        'CEO', 'CFO', 'CTO', 'COO', 'VP Sales', 'VP Operations', 'IT Manager', 'Procurement Manager',
        'Marketing Director', 'Finance Manager', 'Project Manager', 'Business Analyst'
    };
    List<String> openStages = new List<String>{
        'Prospecting', 'Qualification', 'Needs Analysis', 'Value Proposition',
        'Id. Decision Makers', 'Perception Analysis', 'Proposal/Price Quote', 'Negotiation/Review'
    };
    List<String> leadSources = new List<String>{
        'Web', 'Phone Inquiry', 'Partner Referral', 'Purchased List', 'Other'
    };
    List<String> oppTypes = new List<String>{
        'New Customer', 'Existing Customer - Upgrade', 'Existing Customer - Replacement',
        'Existing Customer - Downgrade'
    };
    List<String> oppProducts = new List<String>{
        'CRM Rollout', 'Annual Renewal', 'Data Migration', 'Support Package', 'Analytics Add-on',
        'Hardware Refresh', 'Training Program', 'Cloud Expansion'
    };
    List<String> caseStatuses = new List<String>{
        'New', 'Working', 'Working', 'Escalated', 'Closed', 'Closed', 'Closed'
    };
    List<String> casePriorities = new List<String>{ 'High', 'Medium', 'Medium', 'Low' };
    List<String> caseOrigins = new List<String>{ 'Phone', 'Email', 'Web' };
    List<String> caseSubjects = new List<String>{
        'Cannot log in to portal', 'Invoice amount incorrect', 'Request for product demo',
        'Integration error with ERP', 'Slow performance on reports', 'Need additional user licenses',
        'Data export failing', 'Question about contract terms', 'Feature request: mobile app',
        'Shipment delayed'
    };
    List<String> taskSubjects = new List<String>{
        'Call', 'Send Quote', 'Send Letter', 'Email', 'Follow up on proposal',
        'Check in after onboarding', 'Schedule QBR'
    };
    List<String> eventSubjects = new List<String>{
        'Meeting', 'Product Demo', 'Quarterly Business Review', 'Contract Negotiation', 'Site Visit'
    };

    Database.DMLOptions dmlOptions = new Database.DMLOptions();
    dmlOptions.DuplicateRuleHeader.allowSave = true;

    // 取引先: インサイトに差が出るよう規模の分布を偏らせる（大企業は少なく、小企業は多く）
    List<Account> accounts = new List<Account>();
    List<Integer> accountTiers = new List<Integer>(); // 3 = 大企業、2 = 中堅、1 = 小企業
    Set<String> usedNames = new Set<String>();
    for (Integer i = 0; i < accountCount; i++) {
        String core;
        String name;
        do {
            core = pick(nameCores);
            name = pick(namePrefixes) + ' ' + core + ' ' + pick(nameSuffixes);
        } while (usedNames.contains(name));
        usedNames.add(name);

        Double roll = Math.random();
        Integer tier = roll < 0.1 ? 3 : (roll < 0.4 ? 2 : 1);
        Decimal revenue;
        Integer employees;
        if (tier == 3) {
            revenue = randInt(500, 5000) * 1000000L;
            employees = randInt(2000, 20000);
        } else if (tier == 2) {
            revenue = randInt(50, 499) * 1000000L;
            employees = randInt(200, 1999);
        } else {
            revenue = randInt(1, 49) * 1000000L;
            employees = randInt(10, 199);
        }
        List<String> location = locations[randInt(0, locations.size() - 1)];

        accounts.add(new Account(
            Name = name,
            AccountNumber = 'DEMO-' + String.valueOf(i + 1).leftPad(4, '0'),
            Description = '[DEMO] seed-demo-data.apex で生成',
            Industry = industryByCore.get(core),
            Type = pick(accountTypes),
            Rating = tier == 3 ? 'Hot' : pick(ratings),
            AnnualRevenue = revenue,
            NumberOfEmployees = employees,
            BillingCity = location[0],
            BillingCountry = location[1],
            Phone = '+84 ' + randInt(20, 99) + ' ' + randInt(1000, 9999) + ' ' + randInt(1000, 9999),
            Website = 'https://www.' + slug(name) + '.example.com'
        ));
        accountTiers.add(tier);
    }
    Database.insert(accounts, dmlOptions);

    // 取引先責任者: 取引先ごとに 2〜5 件
    List<Contact> contacts = new List<Contact>();
    for (Integer i = 0; i < accounts.size(); i++) {
        Account acc = accounts[i];
        Integer count = randInt(2, 5);
        for (Integer c = 0; c < count; c++) {
            String firstName = pick(firstNames);
            String lastName = pick(lastNames);
            contacts.add(new Contact(
                AccountId = acc.Id,
                FirstName = firstName,
                LastName = lastName,
                Title = c == 0 && accountTiers[i] == 3 ? 'CEO' : pick(titles),
                Email = slug(firstName) + '.' + slug(lastName) + c + '@' + slug(acc.Name) + '.example.com',
                Phone = '+84 9' + randInt(10, 99) + ' ' + randInt(100, 999) + ' ' + randInt(100, 999),
                LeadSource = pick(leadSources)
            ));
        }
    }
    Database.insert(contacts, dmlOptions);

    Map<Id, List<Contact>> contactsByAccount = new Map<Id, List<Contact>>();
    for (Contact con : contacts) {
        if (!contactsByAccount.containsKey(con.AccountId)) {
            contactsByAccount.put(con.AccountId, new List<Contact>());
        }
        contactsByAccount.get(con.AccountId).add(con);
    }

    // 商談: 取引先ごとに 0〜6 件。完了済みは過去日付、未完了は未来日付
    List<Opportunity> opportunities = new List<Opportunity>();
    for (Integer i = 0; i < accounts.size(); i++) {
        Account acc = accounts[i];
        Integer tier = accountTiers[i];
        Integer count = randInt(0, tier == 1 ? 3 : 6);
        for (Integer o = 0; o < count; o++) {
            Double roll = Math.random();
            String stage;
            Date closeDate;
            if (roll < 0.3) {
                stage = 'Closed Won';
                closeDate = randDate(-365, -1);
            } else if (roll < 0.45) {
                stage = 'Closed Lost';
                closeDate = randDate(-365, -1);
            } else {
                stage = pick(openStages);
                closeDate = randDate(1, 180);
            }
            Integer baseAmount = tier == 3 ? randInt(100, 2000) : (tier == 2 ? randInt(20, 300) : randInt(2, 50));
            opportunities.add(new Opportunity(
                AccountId = acc.Id,
                Name = acc.Name + ' - ' + pick(oppProducts),
                StageName = stage,
                CloseDate = closeDate,
                Amount = baseAmount * 1000,
                LeadSource = pick(leadSources),
                Type = pick(oppTypes)
            ));
        }
    }
    Database.insert(opportunities, dmlOptions);

    // ケース: 取引先ごとに 0〜4 件。その取引先の取引先責任者のいずれかに紐づける
    List<Case> cases = new List<Case>();
    for (Account acc : accounts) {
        List<Contact> accContacts = contactsByAccount.get(acc.Id);
        Integer count = randInt(0, 4);
        for (Integer c = 0; c < count; c++) {
            cases.add(new Case(
                AccountId = acc.Id,
                ContactId = accContacts[randInt(0, accContacts.size() - 1)].Id,
                Subject = pick(caseSubjects),
                Status = pick(caseStatuses),
                Priority = pick(casePriorities),
                Origin = pick(caseOrigins)
            ));
        }
    }
    Database.insert(cases, dmlOptions);

    // 活動: 「放置された」取引先のデモ用に、約 15% の取引先には活動を作成しない
    List<Task> tasks = new List<Task>();
    List<Event> events = new List<Event>();
    for (Account acc : accounts) {
        if (Math.random() < 0.15) {
            continue;
        }
        List<Contact> accContacts = contactsByAccount.get(acc.Id);
        Integer taskCount = randInt(1, 8);
        for (Integer t = 0; t < taskCount; t++) {
            Date activityDate = randDate(-90, 30);
            String subject = pick(taskSubjects);
            tasks.add(new Task(
                WhatId = acc.Id,
                WhoId = accContacts[randInt(0, accContacts.size() - 1)].Id,
                Subject = subject,
                // 件名が「Email」の ToDo は記録されたメールとして作成する（360° タイムラインの「メール」）
                TaskSubtype = subject == 'Email' ? 'Email' : 'Task',
                ActivityDate = activityDate,
                Status = activityDate < Date.today()
                    ? (Math.random() < 0.8 ? 'Completed' : 'Not Started')
                    : (Math.random() < 0.5 ? 'In Progress' : 'Not Started'),
                Priority = Math.random() < 0.2 ? 'High' : 'Normal'
            ));
        }
        Integer eventCount = randInt(0, 2);
        for (Integer e = 0; e < eventCount; e++) {
            Datetime startAt = Datetime.newInstance(randDate(-60, 60), Time.newInstance(randInt(8, 16), 0, 0, 0));
            events.add(new Event(
                WhatId = acc.Id,
                WhoId = accContacts[randInt(0, accContacts.size() - 1)].Id,
                Subject = pick(eventSubjects),
                StartDateTime = startAt,
                EndDateTime = startAt.addMinutes(60)
            ));
        }
    }
    Database.insert(tasks, dmlOptions);
    Database.insert(events, dmlOptions);

    // 契約: 約半数の取引先に 1 件（ドラフト、契約期間 12 か月）。開始日は過去 400 日〜未来 60 日に散らし、
    // 360° タイムラインの表示期間（過去 365 日）と将来の項目を表示しないことを確認できるようにする
    List<Contract> contracts = new List<Contract>();
    for (Account acc : accounts) {
        if (Math.random() < 0.5) {
            contracts.add(new Contract(
                AccountId = acc.Id,
                Status = 'Draft',
                StartDate = randDate(-400, 60),
                ContractTerm = 12
            ));
        }
    }
    Database.insert(contracts, dmlOptions);

    System.debug(LoggingLevel.ERROR, 'デモデータを作成しました: '
        + accounts.size() + ' 件の取引先、'
        + contacts.size() + ' 件の取引先責任者、'
        + opportunities.size() + ' 件の商談、'
        + cases.size() + ' 件のケース、'
        + tasks.size() + ' 件の ToDo、'
        + events.size() + ' 件の行動、'
        + contracts.size() + ' 件の契約');
}

Integer existing = [SELECT COUNT() FROM Account WHERE AccountNumber LIKE 'DEMO-%'];
if (existing > 0) {
    System.debug(LoggingLevel.ERROR, 'デモ取引先がすでに ' + existing
        + ' 件存在します。先に cleanup-demo-data.apex を実行してください。何も作成していません。');
} else {
    seed(ACCOUNT_COUNT);
}
