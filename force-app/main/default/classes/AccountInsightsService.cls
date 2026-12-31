/**
 * @description 取引先ヘルススコアを算出するビジネスロジックを持つサービス。
 */
public with sharing class AccountInsightsService {
    /**
     * @description 売上スコアが最大の 100 になる年間成立売上額。
     */
    private static final Decimal REVENUE_TARGET = 100000;
    /**
     * @description 未完了ケース 1 件ごとに未完了ケーススコアから差し引く点数。
     */
    private static final Decimal OPEN_CASE_PENALTY = 10;
    /**
     * @description 活動のない日 1 日ごとに最終活動スコアから差し引く点数。
     */
    private static final Decimal DAYS_INACTIVE_PENALTY = 2;
    /**
     * @description 取引先を休眠とみなすまでの日数。最終接触からの日数がこの値を超えると休眠と判定する（ちょうどこの日数は休眠ではない）。
     */
    private static final Integer DORMANT_THRESHOLD_DAYS = 30;
    /**
     * @description 360° タイムラインの表示期間（日数）。今日と、今日からこの日数前までを表示する（ちょうどこの日数前を含む）。
     */
    private static final Integer TIMELINE_PERIOD_DAYS = 365;
    /**
     * @description 360° タイムラインに表示する最大件数。これを超える項目がある場合は hasMore を true にする。
     */
    private static final Integer TIMELINE_MAX_ITEMS = 50;
    /**
     * @description 360° タイムラインの種類キーと、その元になるオブジェクト。
     * リストの順序は、同じ日付で時刻を持たない項目を並べる順序でもある。
     */
    private static final List<String> TIMELINE_TYPE_ORDER = new List<String>{
        'opportunity',
        'case',
        'email',
        'meeting',
        'contract'
    };
    /**
     * @description 種類キーから、その種類の元になるオブジェクトへのマップ。参照権限の確認に使う。
     */
    private static final Map<String, Schema.SObjectType> TIMELINE_TYPE_OBJECTS = new Map<String, Schema.SObjectType>{
        'opportunity' => Opportunity.SObjectType,
        'case' => Case.SObjectType,
        'email' => Task.SObjectType,
        'meeting' => Event.SObjectType,
        'contract' => Contract.SObjectType
    };
    /**
     * @description 種類キーから、その種類のクエリが読み取る項目（取得項目と絞り込み条件の項目）へのマップ。
     * 閲覧ユーザーがいずれかを参照できない種類は、クエリせずに除外する（WITH USER_MODE の例外で全体がエラーになるのを防ぐ）。
     */
    private static final Map<String, List<Schema.SObjectField>> TIMELINE_TYPE_FIELDS = new Map<String, List<Schema.SObjectField>>{
        'opportunity' => new List<Schema.SObjectField>{
            Opportunity.AccountId,
            Opportunity.Name,
            Opportunity.StageName,
            Opportunity.CloseDate
        },
        'case' => new List<Schema.SObjectField>{
            Case.AccountId,
            Case.Subject,
            Case.Status,
            Case.CreatedDate
        },
        'email' => new List<Schema.SObjectField>{
            Task.AccountId,
            Task.Subject,
            Task.TaskSubtype,
            Task.ActivityDate
        },
        'meeting' => new List<Schema.SObjectField>{
            Event.AccountId,
            Event.Subject,
            Event.IsChild,
            Event.ActivityDate,
            Event.StartDateTime
        },
        'contract' => new List<Schema.SObjectField>{
            Contract.AccountId,
            Contract.ContractNumber,
            Contract.Status,
            Contract.StartDate
        }
    };
    /**
     * @description パイプラインで「間もなく完了予定」とみなす日数。完了予定日が今日からこの日数以内の商談が対象（今日とちょうどこの日数後を含む）。
     */
    private static final Integer CLOSING_SOON_DAYS = 30;
    /**
     * @description パイプラインの期限切れ・間もなく完了予定の各一覧に表示する最大件数。総件数は別に返す。
     */
    private static final Integer PIPELINE_MAX_OPPS = 5;
    /**
     * @description 件名が空の項目に表示する文言。
     */
    private static final String NO_TITLE = '（件名なし）';

    /**
     * @description 指定した取引先の 360° タイムラインを返す。
     * 選択された種類のうち閲覧ユーザーが参照できるものについて、表示期間内（今日以前）の項目を新しい順に最大 TIMELINE_MAX_ITEMS 件返す。
     * @param accountId 対象の取引先の Id。
     * @param types 表示する種類キーの一覧。null または空の場合は 0 件を返す。
     * @return 項目の一覧と、上限を超える項目があるかどうかを含む AccountTimelineDTO。
     * @throws IllegalArgumentException 不明な種類キーが含まれる場合。
     */
    public static AccountTimelineDTO getTimeline(
        Id accountId,
        List<String> types
    ) {
        AccountTimelineDTO dto = new AccountTimelineDTO();
        Set<String> selected = selectAccessibleTimelineTypes(types);
        if (selected.isEmpty()) {
            return dto;
        }

        Date periodStart = Date.today().addDays(-TIMELINE_PERIOD_DAYS);
        Integer limitRows = TIMELINE_MAX_ITEMS + 1;
        List<AccountTimelineDTO.Item> items = new List<AccountTimelineDTO.Item>();
        if (selected.contains('opportunity')) {
            for (
                Opportunity opp : AccountInsightsSelector.getOpportunitiesForTimeline(
                    accountId,
                    periodStart,
                    limitRows
                )
            ) {
                items.add(
                    newTimelineItem(
                        'opportunity',
                        opp.Id,
                        opp.Name,
                        opp.StageName,
                        opp.CloseDate,
                        null
                    )
                );
            }
        }
        if (selected.contains('case')) {
            for (
                Case c : AccountInsightsSelector.getCasesForTimeline(
                    accountId,
                    Datetime.newInstance(
                        periodStart,
                        Time.newInstance(0, 0, 0, 0)
                    ),
                    limitRows
                )
            ) {
                items.add(
                    newTimelineItem(
                        'case',
                        c.Id,
                        c.Subject,
                        c.Status,
                        c.CreatedDate.date(),
                        c.CreatedDate
                    )
                );
            }
        }
        if (selected.contains('email')) {
            for (
                Task email : AccountInsightsSelector.getEmailsForTimeline(
                    accountId,
                    periodStart,
                    limitRows
                )
            ) {
                items.add(
                    newTimelineItem(
                        'email',
                        email.Id,
                        email.Subject,
                        null,
                        email.ActivityDate,
                        null
                    )
                );
            }
        }
        if (selected.contains('meeting')) {
            for (
                Event meeting : AccountInsightsSelector.getMeetingsForTimeline(
                    accountId,
                    periodStart,
                    limitRows
                )
            ) {
                items.add(
                    newTimelineItem(
                        'meeting',
                        meeting.Id,
                        meeting.Subject,
                        null,
                        meeting.ActivityDate,
                        meeting.StartDateTime
                    )
                );
            }
        }
        if (selected.contains('contract')) {
            for (
                Contract contract : AccountInsightsSelector.getContractsForTimeline(
                    accountId,
                    periodStart,
                    limitRows
                )
            ) {
                items.add(
                    newTimelineItem(
                        'contract',
                        contract.Id,
                        '契約 ' + contract.ContractNumber,
                        contract.Status,
                        contract.StartDate,
                        null
                    )
                );
            }
        }

        items.sort(new TimelineItemComparator());
        dto.hasMore = items.size() > TIMELINE_MAX_ITEMS;
        for (
            Integer i = 0; i < Math.min(items.size(), TIMELINE_MAX_ITEMS); i++
        ) {
            dto.items.add(items[i]);
        }
        return dto;
    }

    /**
     * @description 種類キーを検証し、閲覧ユーザーがオブジェクトと必要な項目をすべて参照できる種類だけを返す。
     * @param types 種類キーの一覧（null 可）。
     * @return 参照できる種類キーの集合。
     * @throws IllegalArgumentException 不明な種類キーが含まれる場合。
     */
    private static Set<String> selectAccessibleTimelineTypes(
        List<String> types
    ) {
        Set<String> result = new Set<String>();
        if (types == null) {
            return result;
        }
        for (String type : types) {
            if (!TIMELINE_TYPE_OBJECTS.containsKey(type)) {
                throw new IllegalArgumentException('不明な種類キー: ' + type);
            }
            if (isTimelineTypeAccessible(type)) {
                result.add(type);
            }
        }
        return result;
    }

    /**
     * @description 閲覧ユーザーが、指定した種類のオブジェクトと、クエリが読み取る項目をすべて参照できるかどうかを返す。
     * @param type 種類キー（検証済み）。
     * @return すべて参照できる場合は true。
     */
    private static Boolean isTimelineTypeAccessible(String type) {
        if (!TIMELINE_TYPE_OBJECTS.get(type).getDescribe().isAccessible()) {
            return false;
        }
        for (Schema.SObjectField field : TIMELINE_TYPE_FIELDS.get(type)) {
            if (!field.getDescribe().isAccessible()) {
                return false;
            }
        }
        return true;
    }

    /**
     * @description タイムラインの項目を作成する。件名が空の場合は「（件名なし）」にする。
     * @param type 種類キー。
     * @param recordId 元のレコードの Id。
     * @param title 件名・名前。
     * @param status 状態の表示ラベル（なければ null）。
     * @param itemDate 表示日付。
     * @param itemDateTime 日時（時刻を持たない種類は null）。
     * @return 作成した項目。
     */
    private static AccountTimelineDTO.Item newTimelineItem(
        String type,
        Id recordId,
        String title,
        String status,
        Date itemDate,
        Datetime itemDateTime
    ) {
        AccountTimelineDTO.Item item = new AccountTimelineDTO.Item();
        item.type = type;
        item.recordId = recordId;
        item.title = String.isBlank(title) ? NO_TITLE : title;
        item.status = status;
        item.itemDate = itemDate;
        item.itemDateTime = itemDateTime;
        return item;
    }

    /**
     * @description タイムラインの項目の並び順を決める比較器。
     * 表示日付の降順 → 同じ日付では時刻を持つ項目を時刻の降順で先に → 種類の順 → 件名の昇順。
     */
    private class TimelineItemComparator implements Comparator<AccountTimelineDTO.Item> {
        /**
         * @description 2 つの項目を比較する。
         * @param a 比較する項目。
         * @param b 比較する項目。
         * @return a を先に並べる場合は負の値、b を先に並べる場合は正の値、同順の場合は 0。
         */
        public Integer compare(
            AccountTimelineDTO.Item a,
            AccountTimelineDTO.Item b
        ) {
            if (a.itemDate != b.itemDate) {
                return a.itemDate > b.itemDate ? -1 : 1;
            }
            Boolean aHasTime = a.itemDateTime != null;
            Boolean bHasTime = b.itemDateTime != null;
            if (aHasTime != bHasTime) {
                return aHasTime ? -1 : 1;
            }
            if (aHasTime && a.itemDateTime != b.itemDateTime) {
                return a.itemDateTime > b.itemDateTime ? -1 : 1;
            }
            Integer typeOrder =
                TIMELINE_TYPE_ORDER.indexOf(a.type) -
                TIMELINE_TYPE_ORDER.indexOf(b.type);
            if (typeOrder != 0) {
                return typeOrder;
            }
            return a.title.compareTo(b.title);
        }
    }

    /**
     * @description 指定した取引先が休眠取引先かどうかを判定する。
     * 閲覧ユーザーが参照できる完了済み ToDo と過去の行動のうち、最も新しい日付を最終接触日とする。
     * @param accountId 判定対象の取引先の Id。
     * @return 最終接触日、経過日数、しきい値、休眠かどうかを含む AccountDormancyDTO。
     */
    public static AccountDormancyDTO getDormancyStatus(Id accountId) {
        Date lastContactDate;
        for (
            Date activityDate : AccountInsightsSelector.getLatestActivityDates(
                    accountId
                )
                .values()
        ) {
            if (lastContactDate == null || activityDate > lastContactDate) {
                lastContactDate = activityDate;
            }
        }

        AccountDormancyDTO dto = new AccountDormancyDTO();
        dto.thresholdDays = DORMANT_THRESHOLD_DAYS;
        dto.hasContact = lastContactDate != null;
        dto.lastContactDate = lastContactDate;
        dto.daysSinceLastContact = dto.hasContact
            ? lastContactDate.daysBetween(Date.today())
            : null;
        dto.isDormant =
            !dto.hasContact ||
            dto.daysSinceLastContact > DORMANT_THRESHOLD_DAYS;
        return dto;
    }

    /**
     * @description 指定した取引先のヘルススコアを算出する。
     * @param accountId 評価対象の取引先の Id。
     * @return スコアとその構成要素（ファクター）を含む AccountInsightsDTO。
     */
    public static AccountInsightsDTO getHealthScore(Id accountId) {
        AccountInsightsDTO dto = new AccountInsightsDTO();
        // 売上
        Decimal revenue12m = AccountInsightsSelector.getAmountPerYear(
            accountId
        );
        addFactor(
            dto,
            new Map<String, Decimal>{ 'revenue' => revenue12m },
            'revenue'
        );
        // 未完了ケース
        Map<String, Decimal> openCaseCounts = AccountInsightsSelector.getOpenCaseCountsByPriority(
            accountId
        );
        addFactor(dto, openCaseCounts, 'openCases');
        // 最終活動
        Date lastActivityDate = AccountInsightsSelector.getLastActivityDate(
            accountId
        );
        Map<String, Decimal> lastActivityDays = new Map<String, Decimal>{
            'lastActivity' => lastActivityDate == null
                ? null
                : lastActivityDate.daysBetween(Date.today())
        };
        addFactor(dto, lastActivityDays, 'lastActivity');
        // 成約率
        addFactor(
            dto,
            AccountInsightsSelector.getClosedOpportunityCounts(accountId),
            'winRate'
        );
        // スコアを再計算
        dto.calcScore();
        return dto;
    }

    /**
     * @description 指定した取引先のパイプラインを返す。
     * 未完了の商談の合計金額と件数、フェーズ別の内訳を集計し、完了予定日が今日より前の商談を期限切れ、今日から CLOSING_SOON_DAYS 日以内の商談を間もなく完了予定に分類する。
     * 期限切れ・間もなく完了予定の一覧は、それぞれ完了予定日の早い順に最大 PIPELINE_MAX_OPPS 件を返す。
     * @param accountId 対象の取引先の Id。
     * @return 合計金額、フェーズ別の内訳、期限切れ・間もなく完了予定の商談を含む AccountPipelineDTO。
     */
    public static AccountPipelineDTO getPipeline(Id accountId) {
        AccountPipelineDTO dto = new AccountPipelineDTO(CLOSING_SOON_DAYS);
        Date today = Date.today();
        Date closingSoonEnd = today.addDays(CLOSING_SOON_DAYS);
        // フェーズの選択リストの順に、件数 0 の内訳を用意しておく
        Map<String, AccountPipelineDTO.Stage> stagesByName = newPipelineStages();

        // Selector が完了予定日の昇順で返すため、一覧には先頭から上限まで追加すればよい
        for (
            Opportunity opp : AccountInsightsSelector.getOpportunitiesForPipeline(
                accountId
            )
        ) {
            // 金額が未入力の商談は 0 として合計する（件数には含める）
            Decimal amount = opp.Amount == null ? 0 : opp.Amount;
            dto.totalAmount += amount;
            dto.openCount += 1;

            // 選択リストにない（無効化された）フェーズは、値をそのままラベルにして末尾に加える
            if (!stagesByName.containsKey(opp.StageName)) {
                stagesByName.put(
                    opp.StageName,
                    newPipelineStage(opp.StageName, opp.StageName)
                );
            }
            AccountPipelineDTO.Stage stage = stagesByName.get(opp.StageName);
            stage.count += 1;
            stage.amount += amount;

            // 完了予定日で分類する。今日が完了予定日の商談は期限切れではなく「間もなく完了予定」に含め、
            // closingSoonEnd より先の商談はどちらの一覧にも入れない（合計とフェーズ別の内訳にだけ含める）
            if (opp.CloseDate < today) {
                dto.overdueCount += 1;
                if (dto.overdue.size() < PIPELINE_MAX_OPPS) {
                    dto.overdue.add(newPipelineOpp(opp, stage.label, today));
                }
            } else if (opp.CloseDate <= closingSoonEnd) {
                dto.closingSoonCount += 1;
                if (dto.closingSoon.size() < PIPELINE_MAX_OPPS) {
                    dto.closingSoon.add(
                        newPipelineOpp(opp, stage.label, today)
                    );
                }
            }
        }

        // 商談のあるフェーズだけを返す
        for (AccountPipelineDTO.Stage stage : stagesByName.values()) {
            if (stage.count > 0) {
                dto.stages.add(stage);
            }
        }
        return dto;
    }

    /**
     * @description 商談のフェーズの選択リストから、件数と金額が 0 の内訳を選択リストの順に作成する。
     * @return フェーズの API 値から内訳へのマップ（キーは選択リストの順）。
     */
    private static Map<String, AccountPipelineDTO.Stage> newPipelineStages() {
        Map<String, AccountPipelineDTO.Stage> result = new Map<String, AccountPipelineDTO.Stage>();
        for (
            Schema.PicklistEntry entry : Opportunity.StageName.getDescribe()
                .getPicklistValues()
        ) {
            result.put(
                entry.getValue(),
                newPipelineStage(entry.getValue(), entry.getLabel())
            );
        }
        return result;
    }

    /**
     * @description 件数と金額が 0 のフェーズの内訳を作成する。
     * @param stageName フェーズの API 値。
     * @param label フェーズの表示ラベル。
     * @return 作成した内訳。
     */
    private static AccountPipelineDTO.Stage newPipelineStage(
        String stageName,
        String label
    ) {
        AccountPipelineDTO.Stage stage = new AccountPipelineDTO.Stage();
        stage.stageName = stageName;
        stage.label = label;
        stage.count = 0;
        stage.amount = 0;
        return stage;
    }

    /**
     * @description パイプラインの一覧に表示する商談を作成する。
     * @param opp 元の商談。
     * @param stageLabel フェーズの表示ラベル。
     * @param today 日数の計算の基準日。
     * @return 作成した商談。days は基準日と完了予定日の差（常に 0 以上）。
     */
    private static AccountPipelineDTO.Opp newPipelineOpp(
        Opportunity opp,
        String stageLabel,
        Date today
    ) {
        AccountPipelineDTO.Opp item = new AccountPipelineDTO.Opp();
        item.recordId = opp.Id;
        item.name = opp.Name;
        item.amount = opp.Amount;
        item.closeDate = opp.CloseDate;
        item.stageLabel = stageLabel;
        // 期限切れなら超過日数、それ以外なら残り日数になるよう、符号を外す
        item.days = Math.abs(today.daysBetween(opp.CloseDate));
        return item;
    }

    /**
     * @description 入力値から 1 つのファクターのスコアを算出し、DTO に追加する。
     * @param dto ファクターを追加する DTO。
     * @param values ファクターの入力値（例: 'revenue' => 金額、または 優先度 => 未完了ケース数）。
     * @param key 追加するファクターのキー（'revenue'、'openCases'、'lastActivity'、'winRate' のいずれか）。
     */
    private static void addFactor(
        AccountInsightsDTO dto,
        Map<String, Decimal> values,
        String key
    ) {
        switch on key {
            when 'revenue' {
                String displayValue =
                    '$' +
                    values.get('revenue').format() +
                    ' / 年';
                Decimal score = Math.min(
                    100,
                    values.get('revenue') / REVENUE_TARGET * 100
                );
                dto.addFactor(
                    key, // key
                    '売上', // label
                    score, // score
                    20, // weight
                    displayValue // displayValue
                );
            }
            when 'openCases' {
                Decimal openCaseNum = 0;
                Decimal highCaseNum = 0;
                for (Decimal val : values.values()) {
                    openCaseNum += val;
                }
                Decimal score = Math.max(
                    0,
                    100 - OPEN_CASE_PENALTY * openCaseNum
                );
                highCaseNum = values.containsKey('High')
                    ? values.get('High')
                    : 0;
                dto.addFactor(
                    key, // key
                    '未完了ケース', // label
                    score, // score
                    30, // weight
                    openCaseNum +
                        '件（高: ' +
                        highCaseNum +
                        '件）' // displayValue
                );
            }
            when 'lastActivity' {
                Decimal lastActivityDays = (Decimal) values.get('lastActivity');
                Decimal score = (lastActivityDays == null ||
                    lastActivityDays < 0)
                    ? 0
                    : Math.max(
                          0,
                          100 - DAYS_INACTIVE_PENALTY * lastActivityDays
                      );
                dto.addFactor(
                    key, // key
                    '最終活動', // label
                    score, // score
                    20, // weight
                    lastActivityDays == null
                        ? '活動なし'
                        : lastActivityDays + '日前' // displayValue
                );
            }
            when 'winRate' {
                Decimal won = values.get('won');
                Decimal closed = won + values.get('lost');
                Decimal score = closed == 0
                    ? 50
                    : (won / closed * 100).setScale(0);
                String displayValue = closed == 0
                    ? '完了した商談なし'
                    : closed + '件中 ' + won + '件成立';
                dto.addFactor(
                    key, // key
                    '成約率', // label
                    score, // score
                    30, // weight
                    displayValue // displayValue
                );
            }
            when else {
                throw new IllegalArgumentException(
                    '不明なファクターキー: ' + key
                );
            }
        }
    }
}
