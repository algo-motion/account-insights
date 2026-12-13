/**
 * @description Selector encapsulating SOQL queries for Account Insights.
 */
public with sharing class AccountInsightsSelector {
    /**
     * @description Returns the total Amount of won Opportunities closed in the last 365 days.
     * @param accountId Id of the Account whose Opportunities are summed.
     * @return Total won Amount, or 0 when there are no matching Opportunities.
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
     * @description Counts the open Cases of the given Account, grouped by Priority.
     * @param accountId Id of the Account whose Cases are counted.
     * @return Map of Priority to number of open Cases; empty when there are no open Cases.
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
}
