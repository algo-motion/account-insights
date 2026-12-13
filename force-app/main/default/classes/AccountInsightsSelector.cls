/**
 * @description Selector encapsulating SOQL queries for Account Insights.
 */
public with sharing class AccountInsightsSelector {
    /**
     * @description Default constructor.
     */
    public AccountInsightsSelector() {
    }

    /**
     * @description Returns the total Amount of won Opportunities closed in the last 365 days.
     * @param accountId Id of the Account whose Opportunities are summed.
     * @return Total won Amount, or null when there are no matching Opportunities.
     */
    public static Decimal getAmountPerYear(Id accountId) {
        AggregateResult ar = [
            SELECT SUM(Amount) total
            FROM Opportunity
            WHERE
                CloseDate = LAST_N_DAYS:365
                AND IsWon = TRUE
                AND AccountId = :accountId
        ];
        return (Decimal) ar.get('total');
    }
}
