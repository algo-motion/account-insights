/**
 * @description Service containing the business logic for calculating Account health scores.
 */
public with sharing class AccountInsightsService {
    /**
     * @description Number of days without activity after which an Account is cold.
     */
    public static final Integer COLD_THRESHOLD_DAYS = 30;

    /**
     * @description Default constructor.
     */
    public AccountInsightsService() {
    }

    /**
     * @description Calculates the health score of the given Account.
     * @param accountId Id of the Account to evaluate.
     * @return AccountInsightsDTO containing the score and its contributing factors.
     */
    public static AccountInsightsDTO getHealthScore(Id accountId) {
        AccountInsightsDTO dto = new AccountInsightsDTO();
        dto.score = 80;
        // Revenue
        Decimal amountPerYear = AccountInsightsSelector.getAmountPerYear(
            accountId
        );
        String displayValue =
            '$' +
            (amountPerYear == null ? '0' : amountPerYear.format()) +
            ' / Year';
        dto.addFactor(
            'revenue', // key
            'Revenue', // label
            80, // score
            20, // weight
            displayValue // displayValue
        );
        // Cold account alert
        Date lastActivityDate = AccountInsightsSelector.getLastActivityDate(
            accountId
        );
        dto.coldThresholdDays = COLD_THRESHOLD_DAYS;
        dto.lastActivityDate = lastActivityDate;
        if (lastActivityDate == null) {
            dto.daysSinceLastActivity = null;
            dto.isCold = true;
        } else {
            dto.daysSinceLastActivity = lastActivityDate.daysBetween(
                Date.today()
            );
            dto.isCold = dto.daysSinceLastActivity > COLD_THRESHOLD_DAYS;
        }
        return dto;
    }
}
