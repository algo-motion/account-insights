/**
 * @description 360° タイムライン（AccountInsightsService.getTimeline と AccountInsightsController.getTimeline）のテスト。
 * 日付はすべて Date.today() からの相対値で作成する。
 */
@IsTest
private class AccountInsightsTimelineTest {
    /**
     * @description 全種類のキー。
     */
    private static final List<String> ALL_TYPES = new List<String>{
        'opportunity',
        'case',
        'email',
        'meeting',
        'contract'
    };

    /**
     * @description テスト用の取引先を作成する。
     */
    @TestSetup
    static void setup() {
        insert new Account(Name = 'Timeline Test Account');
    }

    /**
     * @description テスト用の取引先の Id を返す。
     * @return 取引先の Id。
     */
    private static Id accountId() {
        return [SELECT Id FROM Account LIMIT 1].Id;
    }

    /**
     * @description 指定した完了予定日の商談を作成する（insert しない）。
     * @param daysAgo 今日から何日前を完了予定日にするか（負の値は未来）。
     * @param name 商談名。
     * @return 作成した商談。
     */
    private static Opportunity newOpportunity(Integer daysAgo, String name) {
        return new Opportunity(
            AccountId = accountId(),
            Name = name,
            StageName = 'Closed Won',
            CloseDate = Date.today().addDays(-daysAgo)
        );
    }

    /**
     * @description 指定した日時に作成されたことにしたケースを作成する。
     * @param daysAgo 今日から何日前を作成日にするか。
     * @param hour 作成時刻（時、ユーザーのタイムゾーン）。
     * @param subject 件名。
     * @return 作成したケース。
     */
    private static Case createCase(
        Integer daysAgo,
        Integer hour,
        String subject
    ) {
        Case c = new Case(AccountId = accountId(), Subject = subject);
        insert c;
        Test.setCreatedDate(
            c.Id,
            Datetime.newInstance(
                Date.today().addDays(-daysAgo),
                Time.newInstance(hour, 0, 0, 0)
            )
        );
        return c;
    }

    /**
     * @description 指定した日付の ToDo を作成する（insert しない）。
     * @param daysAgo 今日から何日前を日付にするか。
     * @param subtype ToDo のサブタイプ（'Email' または 'Task'）。
     * @param subject 件名。
     * @return 作成した ToDo。
     */
    private static Task newTask(
        Integer daysAgo,
        String subtype,
        String subject
    ) {
        return new Task(
            WhatId = accountId(),
            Subject = subject,
            TaskSubtype = subtype,
            Status = 'Completed',
            ActivityDate = Date.today().addDays(-daysAgo)
        );
    }

    /**
     * @description 指定した日時に開始する行動を作成する（insert しない）。
     * @param daysAgo 今日から何日前を開始日にするか（負の値は未来）。
     * @param hour 開始時刻（時、ユーザーのタイムゾーン）。
     * @param subject 件名。
     * @return 作成した行動。
     */
    private static Event newEvent(
        Integer daysAgo,
        Integer hour,
        String subject
    ) {
        Datetime startAt = Datetime.newInstance(
            Date.today().addDays(-daysAgo),
            Time.newInstance(hour, 0, 0, 0)
        );
        return new Event(
            WhatId = accountId(),
            Subject = subject,
            StartDateTime = startAt,
            EndDateTime = startAt.addMinutes(60)
        );
    }

    /**
     * @description 指定した開始日の契約を作成する（insert しない）。
     * @param daysAgo 今日から何日前を開始日にするか（負の値は未来）。
     * @return 作成した契約。
     */
    private static Contract newContract(Integer daysAgo) {
        return new Contract(
            AccountId = accountId(),
            Status = 'Draft',
            StartDate = Date.today().addDays(-daysAgo),
            ContractTerm = 12
        );
    }

    /**
     * @description 項目の種類キーを順に並べた一覧を返す。
     * @param dto タイムライン。
     * @return 種類キーの一覧。
     */
    private static List<String> typesOf(AccountTimelineDTO dto) {
        List<String> result = new List<String>();
        for (AccountTimelineDTO.Item item : dto.items) {
            result.add(item.type);
        }
        return result;
    }

    @IsTest
    static void returnsEachTypeWithRepresentativeDate() {
        Opportunity opp = newOpportunity(10, 'Big Deal');
        insert opp;
        Case c = createCase(5, 9, 'Login issue');
        Task email = newTask(3, 'Email', 'Proposal sent');
        insert email;
        Event meeting = newEvent(2, 10, 'QBR');
        insert meeting;
        Contract contract = newContract(20);
        insert contract;

        Test.startTest();
        AccountTimelineDTO dto = AccountInsightsService.getTimeline(
            accountId(),
            ALL_TYPES
        );
        Test.stopTest();

        Assert.areEqual(5, dto.items.size(), '5 種類すべてが表示されること');
        Assert.isFalse(dto.hasMore, '上限を超えていないこと');
        Assert.areEqual(
            new List<String>{
                'meeting',
                'email',
                'case',
                'opportunity',
                'contract'
            },
            typesOf(dto),
            '表示日付の新しい順に並ぶこと'
        );

        AccountTimelineDTO.Item meetingItem = dto.items[0];
        Assert.areEqual(meeting.Id, meetingItem.recordId, '会議の Id');
        Assert.areEqual('QBR', meetingItem.title, '会議の件名');
        Assert.areEqual(
            Date.today().addDays(-2),
            meetingItem.itemDate,
            '会議は開始日'
        );
        Assert.isNotNull(meetingItem.itemDateTime, '会議は時刻を持つ');
        Assert.isNull(meetingItem.status, '会議は状態を持たない');

        AccountTimelineDTO.Item emailItem = dto.items[1];
        Assert.areEqual(email.Id, emailItem.recordId, 'メールの Id');
        Assert.areEqual('Proposal sent', emailItem.title, 'メールの件名');
        Assert.areEqual(
            Date.today().addDays(-3),
            emailItem.itemDate,
            'メールは日付'
        );
        Assert.isNull(emailItem.itemDateTime, 'メールは時刻を持たない');
        Assert.isNull(emailItem.status, 'メールは状態を持たない');

        AccountTimelineDTO.Item caseItem = dto.items[2];
        Assert.areEqual(c.Id, caseItem.recordId, 'ケースの Id');
        Assert.areEqual('Login issue', caseItem.title, 'ケースの件名');
        Assert.areEqual(
            Date.today().addDays(-5),
            caseItem.itemDate,
            'ケースは作成日'
        );
        Assert.isNotNull(caseItem.itemDateTime, 'ケースは時刻を持つ');
        Assert.isNotNull(caseItem.status, 'ケースは状態を持つ');

        AccountTimelineDTO.Item oppItem = dto.items[3];
        Assert.areEqual(opp.Id, oppItem.recordId, '商談の Id');
        Assert.areEqual('Big Deal', oppItem.title, '商談名');
        Assert.areEqual(
            Date.today().addDays(-10),
            oppItem.itemDate,
            '商談は完了予定日'
        );
        Assert.isNotNull(oppItem.status, '商談はフェーズを持つ');

        AccountTimelineDTO.Item contractItem = dto.items[4];
        Assert.areEqual(contract.Id, contractItem.recordId, '契約の Id');
        Assert.isTrue(
            contractItem.title.startsWith('契約 '),
            '契約は契約番号で表示する'
        );
        Assert.areEqual(
            Date.today().addDays(-20),
            contractItem.itemDate,
            '契約は開始日'
        );
        Assert.isNotNull(contractItem.status, '契約は状態を持つ');
    }

    @IsTest
    static void includes365DaysAgoAndExcludes366DaysAgo() {
        insert new List<Opportunity>{
            newOpportunity(365, 'Within period'),
            newOpportunity(366, 'Out of period')
        };

        AccountTimelineDTO dto = AccountInsightsService.getTimeline(
            accountId(),
            ALL_TYPES
        );

        Assert.areEqual(1, dto.items.size(), '365 日前だけが表示されること');
        Assert.areEqual('Within period', dto.items[0].title, '365 日前の商談');
    }

    @IsTest
    static void excludesFutureItems() {
        insert newOpportunity(-10, 'Future deal');
        insert newEvent(-3, 10, 'Upcoming meeting');
        insert newContract(-5);

        AccountTimelineDTO dto = AccountInsightsService.getTimeline(
            accountId(),
            ALL_TYPES
        );

        Assert.areEqual(
            0,
            dto.items.size(),
            '今日より後の項目は表示されないこと'
        );
        Assert.isFalse(dto.hasMore, '上限を超えていないこと');
    }

    @IsTest
    static void excludesNonEmailTasks() {
        insert new List<Task>{
            newTask(1, 'Task', 'Call'),
            newTask(1, 'Email', 'Follow-up email')
        };

        AccountTimelineDTO dto = AccountInsightsService.getTimeline(
            accountId(),
            ALL_TYPES
        );

        Assert.areEqual(1, dto.items.size(), 'メールだけが表示されること');
        Assert.areEqual('email', dto.items[0].type, 'メールの種類');
        Assert.areEqual('Follow-up email', dto.items[0].title, 'メールの件名');
    }

    @IsTest
    static void ordersSameDateItemsDeterministically() {
        // 同じ日付: 時刻ありは時刻の降順で先に、時刻なしは種類の順、最後に件名の昇順
        insert new List<Opportunity>{
            newOpportunity(1, 'B deal'),
            newOpportunity(1, 'A deal')
        };
        createCase(1, 9, 'Morning case');
        insert newTask(1, 'Email', 'Same day email');
        insert newEvent(1, 15, 'Afternoon meeting');
        insert newContract(1);
        insert newTask(2, 'Email', 'Older email');

        AccountTimelineDTO dto = AccountInsightsService.getTimeline(
            accountId(),
            ALL_TYPES
        );

        List<String> titles = new List<String>();
        for (AccountTimelineDTO.Item item : dto.items) {
            // 契約の件名は自動採番の契約番号のため、種類キーで比較する
            titles.add(item.type == 'contract' ? 'contract' : item.title);
        }
        Assert.areEqual(
            new List<String>{
                'Afternoon meeting',
                'Morning case',
                'A deal',
                'B deal',
                'Same day email',
                'contract',
                'Older email'
            },
            titles,
            '基本設計書の並び順になること'
        );
    }

    @IsTest
    static void limitsTo50ItemsAndFlagsMore() {
        List<Task> emails = new List<Task>();
        for (Integer i = 0; i < 51; i++) {
            emails.add(newTask(i, 'Email', 'Email ' + i));
        }
        insert emails;

        AccountTimelineDTO dto = AccountInsightsService.getTimeline(
            accountId(),
            ALL_TYPES
        );

        Assert.areEqual(50, dto.items.size(), '最新 50 件だけが表示されること');
        Assert.isTrue(dto.hasMore, 'さらに古い項目があること');
        Assert.areEqual('Email 0', dto.items[0].title, '最新の項目が先頭');
        Assert.areEqual('Email 49', dto.items[49].title, '51 件目は含まない');
    }

    @IsTest
    static void exactly50ItemsDoesNotFlagMore() {
        List<Task> emails = new List<Task>();
        for (Integer i = 0; i < 50; i++) {
            emails.add(newTask(i, 'Email', 'Email ' + i));
        }
        insert emails;

        AccountTimelineDTO dto = AccountInsightsService.getTimeline(
            accountId(),
            ALL_TYPES
        );

        Assert.areEqual(50, dto.items.size(), '50 件すべてが表示されること');
        Assert.isFalse(dto.hasMore, 'ちょうど 50 件では案内を表示しない');
    }

    @IsTest
    static void filtersBySelectedTypes() {
        insert newOpportunity(1, 'Deal');
        createCase(2, 9, 'Case');
        insert newTask(3, 'Email', 'Email');

        AccountTimelineDTO dto = AccountInsightsService.getTimeline(
            accountId(),
            new List<String>{ 'case', 'email' }
        );

        Assert.areEqual(
            new List<String>{ 'case', 'email' },
            typesOf(dto),
            '選択した種類だけが表示されること'
        );
    }

    @IsTest
    static void emptyTypesReturnsNoItems() {
        insert newOpportunity(1, 'Deal');

        AccountTimelineDTO dto = AccountInsightsService.getTimeline(
            accountId(),
            new List<String>()
        );

        Assert.areEqual(0, dto.items.size(), '種類が未選択なら 0 件');
        Assert.isFalse(dto.hasMore, '上限を超えていないこと');
    }

    @IsTest
    static void titlesUseFallbackAndContractNumber() {
        insert newTask(1, 'Email', null);
        Contract contract = newContract(2);
        insert contract;
        String contractNumber = [
            SELECT ContractNumber
            FROM Contract
            WHERE Id = :contract.Id
        ]
        .ContractNumber;

        AccountTimelineDTO dto = AccountInsightsService.getTimeline(
            accountId(),
            ALL_TYPES
        );

        Assert.areEqual('（件名なし）', dto.items[0].title, '件名が空のメール');
        Assert.areEqual(
            '契約 ' + contractNumber,
            dto.items[1].title,
            '契約は契約番号で表示する'
        );
    }

    @IsTest
    static void controllerReturnsTimeline() {
        insert newOpportunity(1, 'Deal');

        Test.startTest();
        AccountTimelineDTO dto = AccountInsightsController.getTimeline(
            accountId(),
            ALL_TYPES
        );
        Test.stopTest();

        Assert.areEqual(1, dto.items.size(), 'Controller から取得できること');
    }

    @IsTest
    static void controllerWrapsUnknownTypeInAuraHandledException() {
        Boolean thrown = false;
        Test.startTest();
        try {
            AccountInsightsController.getTimeline(
                accountId(),
                new List<String>{ 'unknown' }
            );
        } catch (AuraHandledException e) {
            thrown = true;
        }
        Test.stopTest();

        Assert.isTrue(
            thrown,
            '未知の種類キーは AuraHandledException になること'
        );
    }

    @IsTest
    static void restrictedUserSeesOnlyAccessibleTypesWithoutError() {
        Id accId = accountId();
        insert newOpportunity(1, 'Deal');
        User restrictedUser = new User(
            ProfileId = [
                SELECT Id
                FROM Profile
                WHERE Name = 'Minimum Access - Salesforce'
            ]
            .Id,
            LastName = 'Restricted',
            Email = 'restricted@example.com',
            Username = 'restricted.timeline.' +
                Datetime.now().getTime() +
                '@example.com',
            Alias = 'restr',
            TimeZoneSidKey = 'Asia/Tokyo',
            LocaleSidKey = 'ja_JP',
            EmailEncodingKey = 'UTF-8',
            LanguageLocaleKey = 'ja'
        );
        insert restrictedUser;

        AccountTimelineDTO dto;
        Test.startTest();
        System.runAs(restrictedUser) {
            dto = AccountInsightsService.getTimeline(accId, ALL_TYPES);
        }
        Test.stopTest();

        Assert.isNotNull(dto, '参照できない種類があってもエラーにならないこと');
        Assert.areEqual(
            0,
            dto.items.size(),
            '参照できない商談は表示されないこと'
        );
    }
}
