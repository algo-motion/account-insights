/**
 * @description 取引先の休眠判定（最終接触日と、しきい値を超えて接触がないかどうか）を保持するデータ転送オブジェクト。
 */
public with sharing class AccountDormancyDTO {
    /**
     * @description 休眠取引先かどうか。接触記録がない場合、または最終接触からの日数がしきい値を超える場合に true。
     */
    @AuraEnabled
    public Boolean isDormant { get; set; }
    /**
     * @description 閲覧ユーザーが参照できる接触記録（完了済み ToDo または過去の行動）が 1 件以上あるかどうか。
     */
    @AuraEnabled
    public Boolean hasContact { get; set; }
    /**
     * @description 最終接触日。接触記録がない場合は null。
     */
    @AuraEnabled
    public Date lastContactDate { get; set; }
    /**
     * @description 最終接触日から今日までの日数（0 以上）。接触記録がない場合は null。
     */
    @AuraEnabled
    public Integer daysSinceLastContact { get; set; }
    /**
     * @description 判定に使ったしきい値（日数）。
     */
    @AuraEnabled
    public Integer thresholdDays { get; set; }
}
