/**
 * @description 取引先のヘルススコアとそのファクターを保持するデータ転送オブジェクト。
 */
public with sharing class AccountInsightsDTO {
    /**
     * @description 総合ヘルススコア。
     */
    @AuraEnabled
    public Decimal score { get; set; }
    /**
     * @description スコアを算出した日時。
     */
    @AuraEnabled
    public Datetime calculatedAt { get; set; }
    /**
     * @description スコアを構成するファクター。
     */
    @AuraEnabled
    public List<Factor> factors { get; set; }
    /**
     * @description スコア 0、現在日時で空の DTO を生成する。
     */
    public AccountInsightsDTO() {
        this.score = 0;
        this.calculatedAt = Datetime.now();
        this.factors = new List<Factor>();
    }

    /**
     * @description スコアの内訳にファクターを追加する。
     * @param key ファクターの一意キー。
     * @param label ファクターの表示ラベル。
     * @param score ファクターのスコア。
     * @param weight 総合スコアにおけるファクターの重み。
     * @param displayValue ユーザーに表示するファクターの値。
     */
    public void addFactor(
        String key,
        String label,
        Decimal score,
        Decimal weight,
        String displayValue
    ) {
        factors.add(new Factor(key, label, score, weight, displayValue));
    }

    /**
     * @description 各ファクターの重み付きスコアを総合スコアに加算する
     * （weight / 100 × ファクタースコア の合計）。すべてのファクターを追加した後に一度だけ呼び出す。
     */
    public void calcScore() {
        for (Factor f : this.factors) {
            this.score += f.weight / 100 * f.score;
        }
    }

    /**
     * @description ヘルススコアを構成する単一のファクター。
     */
    public class Factor {
        /**
         * @description ファクターの一意キー。
         */
        @AuraEnabled
        public String key { get; set; }
        /**
         * @description ファクターの表示ラベル。
         */
        @AuraEnabled
        public String label { get; set; }
        /**
         * @description ファクターのスコア。
         */
        @AuraEnabled
        public Decimal score { get; set; }
        /**
         * @description 総合スコアにおけるファクターの重み。
         */
        @AuraEnabled
        public Decimal weight { get; set; }
        /**
         * @description ユーザーに表示するファクターの値。
         */
        @AuraEnabled
        public String displayValue { get; set; }

        Factor(
            String key,
            String label,
            Decimal score,
            Decimal weight,
            String displayValue
        ) {
            this.key = key;
            this.label = label;
            this.score = score;
            this.weight = weight;
            this.displayValue = displayValue;
        }
    }
}
