/**
 * @description Account Insights の SOQL クエリをまとめたセレクタ。
 */
public with sharing class AccountInsightsSelector {
    /**
     * @description 過去 365 日間に完了した成立商談の金額（Amount）合計を返す。
     * @param accountId 商談を合計する取引先の Id。
     * @return 成立金額の合計。該当する商談がない場合は 0。
     */
    public static Decimal getAmountPerYear(Id accountId) {
        AggregateResult ar = [
            SELECT SUM(Amount) total
            FROM Opportunity
            WHERE
                CloseDate = LAST_N_DAYS:365
                AND IsWon = TRUE
                AND AccountId = :accountId
            WITH USER_MODE
        ];
        return ar.get('total') == null ? 0 : (Decimal) ar.get('total');
    }
    /**
     * @description 指定した取引先の未完了ケースを優先度（Priority）ごとに数える。
     * @param accountId ケースを数える取引先の Id。
     * @return 優先度から未完了ケース数へのマップ。未完了ケースがない場合は空。
     */
    public static Map<String, Decimal> getOpenCaseCountsByPriority(
        Id accountId
    ) {
        Map<String, Decimal> result = new Map<String, Decimal>();
        for (AggregateResult ar : [
            SELECT Priority, COUNT(Id) total
            FROM Case
            WHERE AccountId = :accountId AND IsClosed = FALSE
            WITH USER_MODE
            GROUP BY Priority
        ]) {
            result.put((String) ar.get('Priority'), (Decimal) ar.get('total'));
        }
        return result;
    }
    /**
     * @description 指定した取引先の最新の ToDo または行動の日付を返す。
     * @param accountId 確認対象の取引先の Id。
     * @return Account.LastActivityDate。活動がない場合は null。
     */
    public static Date getLastActivityDate(Id accountId) {
        return [
            SELECT LastActivityDate
            FROM Account
            WHERE Id = :accountId
            WITH USER_MODE
        ]
        .LastActivityDate;
    }

    /**
     * @description 指定した取引先で過去 365 日間に完了した商談を、成立（won）と不成立（lost）に分けて数える。
     * @param accountId 商談を数える取引先の Id。
     * @return キー 'won' と 'lost' を持つマップ（完了した商談がない場合は両方 0）。
     */
    public static Map<String, Decimal> getClosedOpportunityCounts(
        Id accountId
    ) {
        Map<String, Decimal> result = new Map<String, Decimal>{
            'won' => 0,
            'lost' => 0
        };
        for (AggregateResult ar : [
            SELECT IsWon, COUNT(Id) total
            FROM Opportunity
            WHERE
                AccountId = :accountId
                AND IsClosed = TRUE
                AND CloseDate = LAST_N_DAYS:365
            WITH USER_MODE
            GROUP BY IsWon
        ]) {
            result.put(
                (Boolean) ar.get('IsWon') ? 'won' : 'lost',
                (Decimal) ar.get('total')
            );
        }
        return result;
    }

    /**
     * @description 指定した取引先について、閲覧ユーザーが参照できる最新の接触日を活動の種類ごとに返す。
     * 完了済みで日付のある ToDo（記録されたメールを含む）と、今日以前の行動が対象。将来の予定は含めない。
     * @param accountId 確認対象の取引先の Id。
     * @return キー 'task'（最新の完了済み ToDo の日付）と 'event'（最新の過去の行動の日付）を持つマップ。
     * 該当する活動がない種類のキーは含めない（どちらもない場合は空のマップ）。
     */
    public static Map<String, Date> getLatestActivityDates(Id accountId) {
        Map<String, Date> result = new Map<String, Date>();
        List<Task> tasks = [
            SELECT ActivityDate
            FROM Task
            WHERE
                AccountId = :accountId
                AND IsClosed = TRUE
                AND ActivityDate != NULL
                AND ActivityDate <= TODAY
            WITH USER_MODE
            ORDER BY ActivityDate DESC
            LIMIT 1
        ];
        if (!tasks.isEmpty()) {
            result.put('task', tasks[0].ActivityDate);
        }
        List<Event> events = [
            SELECT ActivityDate
            FROM Event
            WHERE AccountId = :accountId AND ActivityDate <= TODAY
            WITH USER_MODE
            ORDER BY ActivityDate DESC
            LIMIT 1
        ];
        if (!events.isEmpty()) {
            result.put('event', events[0].ActivityDate);
        }
        return result;
    }
}
