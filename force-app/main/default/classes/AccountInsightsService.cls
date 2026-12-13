/**
 * @description Service containing the business logic for calculating Account health scores.
 */
public with sharing class AccountInsightsService {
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
        return dto;
    }
}
