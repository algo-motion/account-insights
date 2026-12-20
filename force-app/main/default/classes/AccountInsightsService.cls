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
