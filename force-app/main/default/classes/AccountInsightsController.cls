/**
 * @description Controller exposing Account Insights data to Lightning components.
 */
public with sharing class AccountInsightsController {
    /**
     * @description Default constructor.
     */
    public AccountInsightsController() {
    }

    /**
     * @description Returns the health score of the given Account.
     * @param accountId Id of the Account to evaluate.
     * @return AccountInsightsDTO containing the score and its contributing factors.
     */
    @AuraEnabled(cacheable=true)
    public static AccountInsightsDTO getHealthScore(Id accountId) {
        try {
            return AccountInsightsService.getHealthScore(accountId);
        } catch (Exception e) {
            throw new AuraHandledException(e.getMessage());
        }
    }
}
