/**
 * @description 取引先のパイプライン（未完了の商談の合計金額、フェーズ別の内訳、期限切れ・間もなく完了予定の商談）を保持するデータ転送オブジェクト。
 */
public with sharing class AccountPipelineDTO {
    /**
     * @description 未完了の商談の金額の合計。
     */
    @AuraEnabled
    public Decimal totalAmount { get; set; }
    /**
     * @description 未完了の商談の件数。
     */
    @AuraEnabled
    public Integer openCount { get; set; }
    /**
     * @description 「間もなく完了予定」とみなす日数（今日からこの日数以内）。
     */
    @AuraEnabled
    public Integer closingSoonDays { get; set; }
    /**
     * @description フェーズ別の内訳。フェーズの順に並び、商談のあるフェーズだけを含む。
     */
    @AuraEnabled
    public List<Stage> stages { get; set; }
    /**
     * @description 期限切れの商談（完了予定日が今日より前）。完了予定日の古い順で、件数に上限がある。
     */
    @AuraEnabled
    public List<Opp> overdue { get; set; }
    /**
     * @description 期限切れの商談の総件数（overdue の件数ではない）。
     */
    @AuraEnabled
    public Integer overdueCount { get; set; }
    /**
     * @description 間もなく完了予定の商談。完了予定日の近い順で、件数に上限がある。
     */
    @AuraEnabled
    public List<Opp> closingSoon { get; set; }
    /**
     * @description 間もなく完了予定の商談の総件数（closingSoon の件数ではない）。
     */
    @AuraEnabled
    public Integer closingSoonCount { get; set; }

    /**
     * @description 未完了の商談が 0 件の状態で初期化する。
     * @param closingSoonDays 「間もなく完了予定」とみなす日数。
     */
    public AccountPipelineDTO(Integer closingSoonDays) {
        this.totalAmount = 0;
        this.openCount = 0;
        this.closingSoonDays = closingSoonDays;
        this.stages = new List<Stage>();
        this.overdue = new List<Opp>();
        this.overdueCount = 0;
        this.closingSoon = new List<Opp>();
        this.closingSoonCount = 0;
    }

    /**
     * @description フェーズ 1 つ分の内訳。
     */
    public class Stage {
        /**
         * @description フェーズの API 値（StageName）。
         */
        @AuraEnabled
        public String stageName { get; set; }
        /**
         * @description フェーズの表示ラベル。
         */
        @AuraEnabled
        public String label { get; set; }
        /**
         * @description このフェーズの商談の件数。
         */
        @AuraEnabled
        public Integer count { get; set; }
        /**
         * @description このフェーズの商談の金額の合計。
         */
        @AuraEnabled
        public Decimal amount { get; set; }
    }

    /**
     * @description 一覧に表示する商談 1 件。
     */
    public class Opp {
        /**
         * @description 商談の Id。
         */
        @AuraEnabled
        public Id recordId { get; set; }
        /**
         * @description 商談名。
         */
        @AuraEnabled
        public String name { get; set; }
        /**
         * @description 金額。未入力の場合は null。
         */
        @AuraEnabled
        public Decimal amount { get; set; }
        /**
         * @description 完了予定日。
         */
        @AuraEnabled
        public Date closeDate { get; set; }
        /**
         * @description フェーズの表示ラベル。
         */
        @AuraEnabled
        public String stageLabel { get; set; }
        /**
         * @description 期限切れの場合は超過日数、間もなく完了予定の場合は残り日数（常に 0 以上）。
         */
        @AuraEnabled
        public Integer days { get; set; }
    }
}
