/**
 * @description パイプライン（AccountInsightsController.getPipeline と AccountInsightsService.getPipeline）のテストクラス。
 */
@IsTest
private class AccountInsightsPipelineTest {
    /**
     * @description 「間もなく完了予定」とみなす日数（AccountInsightsService.CLOSING_SOON_DAYS と同じ値）。
     */
    private static final Integer CLOSING_SOON_DAYS = 30;
    /**
     * @description 各一覧の最大件数（AccountInsightsService.PIPELINE_MAX_OPPS と同じ値）。
     */
    private static final Integer MAX_OPPS = 5;

    /**
     * @description すべてのテストで使う取引先を作成する。
     */
    @TestSetup
    static void setup() {
        insert new Account(Name = 'Pipeline Test Account');
    }

    /**
     * @description テスト用の取引先の Id を返す。
     * @return setup で作成した取引先の Id。
     */
    private static Id accountId() {
        return [SELECT Id FROM Account LIMIT 1].Id;
    }

    /**
     * @description 未完了のフェーズを選択リストの順に返す。組織のフェーズの設定に依存しないようにするために使う。
     * @return 未完了のフェーズの選択リスト値。
     */
    private static List<Schema.PicklistEntry> openStages() {
        Set<String> openNames = new Set<String>();
        for (OpportunityStage stage : [
            SELECT ApiName
            FROM OpportunityStage
            WHERE IsActive = TRUE AND IsClosed = FALSE
        ]) {
            openNames.add(stage.ApiName);
        }
        List<Schema.PicklistEntry> result = new List<Schema.PicklistEntry>();
        for (
            Schema.PicklistEntry entry : Opportunity.StageName.getDescribe()
                .getPicklistValues()
        ) {
            if (openNames.contains(entry.getValue())) {
                result.add(entry);
            }
        }
        return result;
    }

    /**
     * @description 完了予定日を今日からの日数で指定して、取引先の商談を作成する（未登録）。
     * @param accId 取引先の Id。
     * @param stageName フェーズ。
     * @param daysFromToday 今日から完了予定日までの日数（負の値は過去日付）。
     * @param amount 金額（null 可）。
     * @return 作成した商談。
     */
    private static Opportunity newOpp(
        Id accId,
        String stageName,
        Integer daysFromToday,
        Decimal amount
    ) {
        return new Opportunity(
            AccountId = accId,
            Name = 'Opp ' + daysFromToday,
            StageName = stageName,
            CloseDate = Date.today().addDays(daysFromToday),
            Amount = amount
        );
    }

    /**
     * @description 商談がない取引先では、Controller 経由で 0 件のパイプラインを取得できることを確認する。
     */
    @IsTest
    static void noOpportunitiesReturnsEmptyPipeline() {
        Test.startTest();
        AccountPipelineDTO dto = AccountInsightsController.getPipeline(
            accountId()
        );
        Test.stopTest();

        Assert.areEqual(0, dto.totalAmount, '合計金額');
        Assert.areEqual(0, dto.openCount, '件数');
        Assert.areEqual(CLOSING_SOON_DAYS, dto.closingSoonDays, '日数');
        Assert.isTrue(dto.stages.isEmpty(), 'フェーズ別の内訳が空であること');
        Assert.isTrue(dto.overdue.isEmpty(), '期限切れが空であること');
        Assert.areEqual(0, dto.overdueCount, '期限切れの総件数');
        Assert.isTrue(
            dto.closingSoon.isEmpty(),
            '間もなく完了予定が空であること'
        );
        Assert.areEqual(0, dto.closingSoonCount, '間もなく完了予定の総件数');
    }

    /**
     * @description 金額が未入力の商談は 0 として合計し、件数には含めることと、完了済みの商談を除外することを確認する。
     */
    @IsTest
    static void totalsTreatNullAmountAsZeroAndExcludeClosed() {
        Id accId = accountId();
        String stageName = openStages()[0].getValue();
        String closedStage = [
            SELECT ApiName
            FROM OpportunityStage
            WHERE IsActive = TRUE AND IsClosed = TRUE
            LIMIT 1
        ]
        .ApiName;
        insert new List<Opportunity>{
            newOpp(accId, stageName, 60, 100),
            newOpp(accId, stageName, 61, null),
            newOpp(accId, closedStage, -1, 999)
        };

        AccountPipelineDTO dto = AccountInsightsService.getPipeline(accId);

        Assert.areEqual(100, dto.totalAmount, '合計金額');
        Assert.areEqual(2, dto.openCount, '件数');
        Assert.areEqual(1, dto.stages.size(), 'フェーズ数');
        Assert.areEqual(100, dto.stages[0].amount, 'フェーズの金額');
        Assert.areEqual(2, dto.stages[0].count, 'フェーズの件数');
        Assert.areEqual(0, dto.overdueCount, '完了済みは期限切れに含めない');
    }

    /**
     * @description フェーズ別の内訳が、完了予定日の順ではなく選択リストの順に、表示ラベル付きで並ぶことを確認する。
     */
    @IsTest
    static void stagesFollowPicklistOrder() {
        Id accId = accountId();
        List<Schema.PicklistEntry> stages = openStages();
        Schema.PicklistEntry first = stages[0];
        Schema.PicklistEntry last = stages[stages.size() - 1];
        Assert.areNotEqual(
            first.getValue(),
            last.getValue(),
            '前提: 未完了のフェーズが 2 つ以上あること'
        );
        // 後ろのフェーズの完了予定日を先にして、取得順とフェーズの順を逆にする
        insert new List<Opportunity>{
            newOpp(accId, last.getValue(), 1, 10),
            newOpp(accId, first.getValue(), 2, 20)
        };

        AccountPipelineDTO dto = AccountInsightsService.getPipeline(accId);

        Assert.areEqual(2, dto.stages.size(), '商談のあるフェーズだけを含む');
        Assert.areEqual(first.getValue(), dto.stages[0].stageName, '先頭');
        Assert.areEqual(first.getLabel(), dto.stages[0].label, 'ラベル');
        Assert.areEqual(last.getValue(), dto.stages[1].stageName, '末尾');
        Assert.areEqual(
            last.getLabel(),
            dto.closingSoon[0].stageLabel,
            '一覧のフェーズのラベル'
        );
    }

    /**
     * @description 完了予定日の境界（昨日、今日、ちょうど 30 日後、31 日後）で正しく分類し、日数が 0 以上になることを確認する。
     */
    @IsTest
    static void closeDateBoundariesAreClassified() {
        Id accId = accountId();
        String stageName = openStages()[0].getValue();
        insert new List<Opportunity>{
            newOpp(accId, stageName, -1, 1),
            newOpp(accId, stageName, 0, 1),
            newOpp(accId, stageName, CLOSING_SOON_DAYS, 1),
            newOpp(accId, stageName, CLOSING_SOON_DAYS + 1, 1)
        };

        AccountPipelineDTO dto = AccountInsightsService.getPipeline(accId);

        Assert.areEqual(4, dto.openCount, '件数');
        Assert.areEqual(1, dto.overdueCount, '期限切れの総件数');
        Assert.areEqual(1, dto.overdue[0].days, '超過日数');
        Assert.areEqual(2, dto.closingSoonCount, '間もなく完了予定の総件数');
        Assert.areEqual(0, dto.closingSoon[0].days, '今日の残り日数');
        Assert.areEqual(
            CLOSING_SOON_DAYS,
            dto.closingSoon[1].days,
            '30 日後の残り日数'
        );
    }

    /**
     * @description 各一覧は完了予定日の早い順に上限まで返し、総件数は上限を超えて数えることを確認する。
     */
    @IsTest
    static void listsAreLimitedAndSortedByCloseDate() {
        Id accId = accountId();
        String stageName = openStages()[0].getValue();
        Integer total = MAX_OPPS + 1;
        List<Opportunity> opps = new List<Opportunity>();
        for (Integer i = 1; i <= total; i++) {
            opps.add(newOpp(accId, stageName, -i, 1));
            opps.add(newOpp(accId, stageName, i, 1));
        }
        insert opps;

        AccountPipelineDTO dto = AccountInsightsService.getPipeline(accId);

        Assert.areEqual(total, dto.overdueCount, '期限切れの総件数');
        Assert.areEqual(MAX_OPPS, dto.overdue.size(), '期限切れの表示件数');
        Assert.areEqual(total, dto.overdue[0].days, '最も古い商談が先頭');
        Assert.areEqual(total, dto.closingSoonCount, '間もなくの総件数');
        Assert.areEqual(MAX_OPPS, dto.closingSoon.size(), '間もなくの表示件数');
        Assert.areEqual(1, dto.closingSoon[0].days, '最も近い商談が先頭');
    }

    /**
     * @description 商談を参照できないユーザーで呼び出した場合、AuraHandledException になることを確認する。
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
            Username = 'restricted.pipeline.' +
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
                AccountInsightsController.getPipeline(accId);
            } catch (AuraHandledException e) {
                thrown = true;
            }
        }
        Test.stopTest();

        Assert.isTrue(thrown, 'AuraHandledException がスローされること');
    }
}
