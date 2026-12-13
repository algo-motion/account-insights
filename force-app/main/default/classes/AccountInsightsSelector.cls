/**
 * @description Selector encapsulating SOQL queries for Account Insights.
 */
public with sharing class AccountInsightsSelector {
    /**
     * @description Default constructor.
     */
    public AccountInsightsSelector() {
    }

    public static Decimal getAmountPerYear(Id accountId) {
        AggregateResult ar = [
            SELECT SUM(Amount) total
            FROM Opportunity
            WHERE
                CloseDate >= LAST_N_YEARS:1
                AND IsWon = TRUE
                AND AccountId = :accountId
        ];
        return (Decimal) ar.get('total');
    }
}
