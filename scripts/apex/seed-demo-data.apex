// Seed demo data: ~200 Accounts with Contacts, Opportunities, Cases, Tasks, Events.
// Demo Accounts are tagged with AccountNumber 'DEMO-xxxx' (Description is a long
// text area and cannot be filtered in SOQL).
// Run:   sf apex run --file scripts/apex/seed-demo-data.apex
// Clean: sf apex run --file scripts/apex/cleanup-demo-data.apex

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

    // Accounts: skewed tiers so insights have signal (few large, many small)
    List<Account> accounts = new List<Account>();
    List<Integer> accountTiers = new List<Integer>(); // 3 = enterprise, 2 = mid, 1 = small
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
            Description = '[DEMO] Generated by seed-demo-data.apex',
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

    // Contacts: 2-5 per Account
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

    // Opportunities: 0-6 per Account, closed in the past, open in the future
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

    // Cases: 0-4 per Account, linked to one of the Account's Contacts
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

    // Activities: ~15% of Accounts get none, to demo "neglected" accounts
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
            tasks.add(new Task(
                WhatId = acc.Id,
                WhoId = accContacts[randInt(0, accContacts.size() - 1)].Id,
                Subject = pick(taskSubjects),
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

    System.debug(LoggingLevel.ERROR, 'Demo data created: '
        + accounts.size() + ' Accounts, '
        + contacts.size() + ' Contacts, '
        + opportunities.size() + ' Opportunities, '
        + cases.size() + ' Cases, '
        + tasks.size() + ' Tasks, '
        + events.size() + ' Events');
}

Integer existing = [SELECT COUNT() FROM Account WHERE AccountNumber LIKE 'DEMO-%'];
if (existing > 0) {
    System.debug(LoggingLevel.ERROR, 'Found ' + existing
        + ' demo Accounts already. Run cleanup-demo-data.apex first. Nothing created.');
} else {
    seed(ACCOUNT_COUNT);
}
