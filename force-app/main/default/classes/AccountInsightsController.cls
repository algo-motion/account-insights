/**
 * @description Account Insights のデータを Lightning コンポーネントに公開するコントローラ。
 */
public with sharing class AccountInsightsController {
    /**
     * @description 指定した取引先のヘルススコアを返す。
     * @param accountId 評価対象の取引先の Id。
     * @return スコアとその構成要素（ファクター）を含む AccountInsightsDTO。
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
