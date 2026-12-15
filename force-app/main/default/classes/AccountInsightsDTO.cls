/**
 * @description Data transfer object holding an Account health score and its factors.
 */
public with sharing class AccountInsightsDTO {
    /**
     * @description Overall health score.
     */
    @AuraEnabled
    public Decimal score { get; set; }
    /**
     * @description Time at which the score was calculated.
     */
    @AuraEnabled
    public Datetime calculatedAt { get; set; }
    /**
     * @description Factors contributing to the score.
     */
    @AuraEnabled
    public List<Factor> factors { get; set; }
    /**
     * @description Creates an empty DTO with score 0 and the current timestamp.
     */
    public AccountInsightsDTO() {
        this.score = 0;
        this.calculatedAt = Datetime.now();
        this.factors = new List<Factor>();
    }

    /**
     * @description Adds a factor to the score breakdown.
     * @param key Unique key of the factor.
     * @param label Human-readable label of the factor.
     * @param score Score of the factor.
     * @param weight Weight of the factor in the overall score.
     * @param displayValue Value shown to the user for the factor.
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
     * @description Adds the weighted score of every factor to the overall score
     * (sum of weight / 100 × factor score). Call once after all factors are added.
     */
    public void calcScore() {
        for (Factor f : this.factors) {
            this.score += f.weight / 100 * f.score;
        }
    }

    /**
     * @description A single factor contributing to the health score.
     */
    public class Factor {
        /**
         * @description Unique key of the factor.
         */
        @AuraEnabled
        public String key { get; set; }
        /**
         * @description Human-readable label of the factor.
         */
        @AuraEnabled
        public String label { get; set; }
        /**
         * @description Score of the factor.
         */
        @AuraEnabled
        public Decimal score { get; set; }
        /**
         * @description Weight of the factor in the overall score.
         */
        @AuraEnabled
        public Decimal weight { get; set; }
        /**
         * @description Value shown to the user for the factor.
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
