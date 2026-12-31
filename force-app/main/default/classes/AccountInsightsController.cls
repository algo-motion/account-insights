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

    /**
     * @description 指定した取引先の休眠判定を返す。
     * @param accountId 判定対象の取引先の Id。
     * @return 最終接触日、経過日数、しきい値、休眠かどうかを含む AccountDormancyDTO。
     */
    @AuraEnabled(cacheable=true)
    public static AccountDormancyDTO getDormancyStatus(Id accountId) {
        try {
            return AccountInsightsService.getDormancyStatus(accountId);
        } catch (Exception e) {
            throw new AuraHandledException(e.getMessage());
        }
    }

    /**
     * @description 指定した取引先の 360° タイムラインを返す。
     * @param accountId 対象の取引先の Id。
     * @param types 表示する種類キーの一覧（'opportunity'、'case'、'email'、'meeting'、'contract'）。
     * @return 新しい順の項目（最大 50 件）と、さらに古い項目があるかどうかを含む AccountTimelineDTO。
     */
    @AuraEnabled(cacheable=true)
    public static AccountTimelineDTO getTimeline(
        Id accountId,
        List<String> types
    ) {
        try {
            return AccountInsightsService.getTimeline(accountId, types);
        } catch (Exception e) {
            throw new AuraHandledException(e.getMessage());
        }
    }

    /**
     * @description 指定した取引先のパイプラインを返す。
     * @param accountId 対象の取引先の Id。
     * @return 合計金額、フェーズ別の内訳、期限切れ・間もなく完了予定の商談を含む AccountPipelineDTO。
     */
    @AuraEnabled(cacheable=true)
    public static AccountPipelineDTO getPipeline(Id accountId) {
        try {
            return AccountInsightsService.getPipeline(accountId);
        } catch (Exception e) {
            throw new AuraHandledException(e.getMessage());
        }
    }
}
