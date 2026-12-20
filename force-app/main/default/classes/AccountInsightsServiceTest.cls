/**
 * @description AccountInsightsService と AccountInsightsController のテストクラス。
 */
@IsTest
private class AccountInsightsServiceTest {
    /**
     * @description 休眠判定に使うしきい値（AccountInsightsService.DORMANT_THRESHOLD_DAYS と同じ値）。
     */
    private static final Integer THRESHOLD_DAYS = 30;

    /**
     * @description すべてのテストで使う取引先を 1 件作成する。
     */
    @TestSetup
    static void setup() {
        insert new Account(Name = 'Dormancy Test Account');
    }

    /**
     * @description テスト用の取引先の Id を返す。
     * @return setup で作成した取引先の Id。
     */
    private static Id accountId() {
        return [SELECT Id FROM Account LIMIT 1].Id;
    }

    /**
     * @description 指定した日数前の日付で、取引先に紐づく ToDo を作成する。
     * @param daysAgo 今日から何日前の日付にするか（負の値は将来日付）。
     * @param isCompleted true なら完了済み、false なら未完了の ToDo を作成する。
     * @param subtype ToDo のサブタイプ（'Task' または 'Email'）。
     */
    private static void createTask(
        Integer daysAgo,
        Boolean isCompleted,
        String subtype
    ) {
        insert new Task(
            WhatId = accountId(),
            Subject = 'Test ' + subtype,
            ActivityDate = Date.today().addDays(-daysAgo),
            Status = isCompleted ? 'Completed' : 'Not Started',
            TaskSubtype = subtype
        );
    }

    /**
     * @description 指定した日数前の日付で、取引先に紐づく行動を作成する。
     * @param daysAgo 今日から何日前の日付にするか（負の値は将来日付）。
     */
    private static void createEvent(Integer daysAgo) {
        Datetime startAt = Datetime.newInstance(
            Date.today().addDays(-daysAgo),
            Time.newInstance(10, 0, 0, 0)
        );
        insert new Event(
            WhatId = accountId(),
            Subject = 'Test Event',
            StartDateTime = startAt,
            EndDateTime = startAt.addMinutes(60)
        );
    }

    /**
     * @description 接触記録のある取引先の判定結果をアサートする。
     * @param dto 判定結果。
     * @param expectedDays 期待する最終接触からの日数。
     * @param expectedDormant 期待する休眠判定。
     */
    private static void assertContact(
        AccountDormancyDTO dto,
        Integer expectedDays,
        Boolean expectedDormant
    ) {
        Assert.isTrue(dto.hasContact, '接触記録ありと判定されること');
        Assert.areEqual(
            Date.today().addDays(-expectedDays),
            dto.lastContactDate,
            '最終接触日'
        );
        Assert.areEqual(expectedDays, dto.daysSinceLastContact, '経過日数');
        Assert.areEqual(THRESHOLD_DAYS, dto.thresholdDays, 'しきい値');
        Assert.areEqual(expectedDormant, dto.isDormant, '休眠判定');
    }

    /**
     * @description 接触記録のない取引先の判定結果をアサートする。
     * @param dto 判定結果。
     */
    private static void assertNoContact(AccountDormancyDTO dto) {
        Assert.isFalse(dto.hasContact, '接触記録なしと判定されること');
        Assert.isNull(dto.lastContactDate, '最終接触日は null');
        Assert.isNull(dto.daysSinceLastContact, '経過日数は null');
        Assert.areEqual(THRESHOLD_DAYS, dto.thresholdDays, 'しきい値');
        Assert.isTrue(dto.isDormant, '接触記録なしは休眠と判定されること');
    }

    /**
     * @description Controller 経由で休眠判定を取得できることを確認する。
     */
    @IsTest
    static void controllerReturnsDormancyStatus() {
        createTask(10, true, 'Task');

        Test.startTest();
        AccountDormancyDTO dto = AccountInsightsController.getDormancyStatus(
            accountId()
        );
        Test.stopTest();

        assertContact(dto, 10, false);
    }

    /**
     * @description 取引先と活動を参照できないユーザーで呼び出した場合、AuraHandledException になることを確認する。
     */
    @IsTest
    static void controllerWrapsErrorsInAuraHandledException() {
        Id accId = accountId();
        User restrictedUser = new User(
            ProfileId = [
                SELECT Id
                FROM Profile
                WHERE Name = 'Minimum Access - Salesforce'
            ]
            .Id,
            LastName = 'Restricted',
            Email = 'restricted@example.com',
            Username = 'restricted.' +
                Datetime.now().getTime() +
                '@example.com',
            Alias = 'restr',
            TimeZoneSidKey = 'Asia/Tokyo',
            LocaleSidKey = 'ja_JP',
            EmailEncodingKey = 'UTF-8',
            LanguageLocaleKey = 'ja'
        );

        Boolean thrown = false;
        Test.startTest();
        System.runAs(restrictedUser) {
            try {
                AccountInsightsController.getDormancyStatus(accId);
            } catch (AuraHandledException e) {
                thrown = true;
            }
        }
        Test.stopTest();

        Assert.isTrue(thrown, 'AuraHandledException がスローされること');
    }

    /**
     * @description 10 日前に完了した ToDo がある取引先は休眠ではないことを確認する。
     */
    @IsTest
    static void recentCompletedTaskIsNotDormant() {
        createTask(10, true, 'Task');
        assertContact(
            AccountInsightsService.getDormancyStatus(accountId()),
            10,
            false
        );
    }

    /**
     * @description 最後の完了 ToDo が 45 日前の取引先は休眠と判定されることを確認する。
     */
    @IsTest
    static void oldCompletedTaskIsDormant() {
        createTask(45, true, 'Task');
        assertContact(
            AccountInsightsService.getDormancyStatus(accountId()),
            45,
            true
        );
    }

    /**
     * @description 活動として記録されたメールも接触として数えることを確認する。
     */
    @IsTest
    static void loggedEmailCountsAsContact() {
        createTask(5, true, 'Email');
        assertContact(
            AccountInsightsService.getDormancyStatus(accountId()),
            5,
            false
        );
    }

    /**
     * @description 最終接触がちょうどしきい値の日数前の場合は休眠ではないことを確認する。
     */
    @IsTest
    static void contactExactlyAtThresholdIsNotDormant() {
        createTask(THRESHOLD_DAYS, true, 'Task');
        assertContact(
            AccountInsightsService.getDormancyStatus(accountId()),
            THRESHOLD_DAYS,
            false
        );
    }

    /**
     * @description 最終接触がしきい値を 1 日超えた場合は休眠と判定されることを確認する。
     */
    @IsTest
    static void contactOneDayPastThresholdIsDormant() {
        createTask(THRESHOLD_DAYS + 1, true, 'Task');
        assertContact(
            AccountInsightsService.getDormancyStatus(accountId()),
            THRESHOLD_DAYS + 1,
            true
        );
    }

    /**
     * @description 未完了の ToDo は接触として数えないことを確認する。
     */
    @IsTest
    static void openTaskIsIgnored() {
        createTask(45, true, 'Task');
        createTask(2, false, 'Task');
        assertContact(
            AccountInsightsService.getDormancyStatus(accountId()),
            45,
            true
        );
    }

    /**
     * @description 過去の行動も接触として数えることを確認する。
     */
    @IsTest
    static void pastEventCountsAsContact() {
        createEvent(3);
        assertContact(
            AccountInsightsService.getDormancyStatus(accountId()),
            3,
            false
        );
    }

    /**
     * @description 完了 ToDo と過去の行動のうち、新しいほうの日付が最終接触日になることを確認する。
     */
    @IsTest
    static void latestOfTaskAndEventIsUsed() {
        createTask(40, true, 'Task');
        createEvent(12);
        assertContact(
            AccountInsightsService.getDormancyStatus(accountId()),
            12,
            false
        );
    }

    /**
     * @description 活動が 1 件もない取引先は接触記録なしの休眠と判定されることを確認する。
     */
    @IsTest
    static void noActivityIsDormantWithoutContact() {
        assertNoContact(AccountInsightsService.getDormancyStatus(accountId()));
    }

    /**
     * @description 将来の行動しかない取引先は接触記録なしと判定されることを確認する。
     */
    @IsTest
    static void futureEventOnlyHasNoContact() {
        createEvent(-5);
        assertNoContact(AccountInsightsService.getDormancyStatus(accountId()));
    }

    /**
     * @description Controller 経由でヘルススコアを取得し、4 つのファクターのスコアと重み、総合スコアが範囲内であることを確認する。
     */
    @IsTest
    static void healthScoreHasFourFactorsWithinRange() {
        createTask(5, true, 'Task');

        Test.startTest();
        AccountInsightsDTO dto = AccountInsightsController.getHealthScore(
            accountId()
        );
        Test.stopTest();

        Assert.areEqual(4, dto.factors.size(), 'ファクター数');
        Decimal totalWeight = 0;
        for (AccountInsightsDTO.Factor f : dto.factors) {
            Assert.isTrue(
                f.score >= 0 && f.score <= 100,
                f.key + ' のスコアが 0〜100 であること'
            );
            Assert.isNotNull(f.displayValue, f.key + ' の表示値があること');
            totalWeight += f.weight;
        }
        Assert.areEqual(100, totalWeight, '重みの合計');
        Assert.isTrue(
            dto.score >= 0 && dto.score <= 100,
            '総合スコアが 0〜100 であること'
        );
    }

    /**
     * @description 未完了の ToDo しかない取引先は接触記録なしと判定されることを確認する。
     */
    @IsTest
    static void openTaskOnlyHasNoContact() {
        createTask(3, false, 'Task');
        assertNoContact(AccountInsightsService.getDormancyStatus(accountId()));
    }
}
