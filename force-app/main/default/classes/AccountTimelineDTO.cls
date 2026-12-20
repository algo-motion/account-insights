/**
 * @description 360° タイムライン（取引先の商談・ケース・メール・会議・契約を新しい順に並べた一覧）を保持するデータ転送オブジェクト。
 */
public with sharing class AccountTimelineDTO {
    /**
     * @description 表示する項目。新しい順に並び、最大件数は AccountInsightsService の上限まで。0 件の場合は空リスト。
     */
    @AuraEnabled
    public List<Item> items { get; set; }
    /**
     * @description 表示期間内に、上限を超える古い項目がある場合に true。
     */
    @AuraEnabled
    public Boolean hasMore { get; set; }

    /**
     * @description 項目が 0 件で、上限を超える項目もない状態で初期化する。
     */
    public AccountTimelineDTO() {
        this.items = new List<Item>();
        this.hasMore = false;
    }

    /**
     * @description タイムラインの 1 項目（元のレコード 1 件に対応する）。
     */
    public class Item {
        /**
         * @description 種類キー: 'opportunity'、'case'、'email'、'meeting'、'contract' のいずれか。
         */
        @AuraEnabled
        public String type { get; set; }
        /**
         * @description 元のレコードの Id。
         */
        @AuraEnabled
        public Id recordId { get; set; }
        /**
         * @description 件名・名前。空の場合は「（件名なし）」。
         */
        @AuraEnabled
        public String title { get; set; }
        /**
         * @description 状態の表示ラベル（商談のフェーズ、ケース・契約の状況）。メールと会議は null。
         */
        @AuraEnabled
        public String status { get; set; }
        /**
         * @description 表示日付（種類ごとの代表日）。
         */
        @AuraEnabled
        public Date itemDate { get; set; }
        /**
         * @description 時刻を持つ種類（ケース、会議）の日時。それ以外は null。
         */
        @AuraEnabled
        public Datetime itemDateTime { get; set; }
    }
}
