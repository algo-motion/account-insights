import { api, LightningElement, wire } from "lwc";
import getHealthScore from "@salesforce/apex/AccountInsightsController.getHealthScore";
import getDormancyStatus from "@salesforce/apex/AccountInsightsController.getDormancyStatus";

const HEALTHY_THRESHOLD = 70;
const AT_RISK_THRESHOLD = 40;

/**
 * wire のエラーから表示用のメッセージを取り出す。
 * Apex のエラーは body.message に、JS のエラーは message にメッセージを持つ。
 * @param {object} error wire のエラー
 * @returns {string} 表示用のメッセージ
 */
function toErrorMessage(error) {
    return (
        error?.body?.message ?? error?.message ?? "不明なエラーが発生しました。"
    );
}

export default class AccountInsights extends LightningElement {
    @api recordId;

    @wire(getHealthScore, { accountId: "$recordId" })
    health;

    @wire(getDormancyStatus, { accountId: "$recordId" })
    dormancy;

    handleRetry() {
        // TODO: 再試行を実装する
    }

    get isLoading() {
        return !this.health?.data && !this.health?.error;
    }

    get hasError() {
        return !!this.health?.error;
    }

    get isEmpty() {
        return !!this.health?.data && this.health.data.factors.length === 0;
    }

    get hasData() {
        return !!this.health?.data && this.health.data.factors.length > 0;
    }

    get errorMessage() {
        return toErrorMessage(this.health?.error);
    }

    get hasDormancyError() {
        return !!this.dormancy?.error;
    }

    get dormancyErrorMessage() {
        return toErrorMessage(this.dormancy?.error);
    }

    get isDormantWithContact() {
        return (
            !!this.dormancy?.data?.isDormant && this.dormancy.data.hasContact
        );
    }

    get isDormantWithoutContact() {
        return (
            !!this.dormancy?.data?.isDormant && !this.dormancy.data.hasContact
        );
    }

    get lastContactDate() {
        return this.dormancy?.data?.lastContactDate;
    }

    get daysSinceLastContact() {
        return this.dormancy?.data?.daysSinceLastContact;
    }

    get dormancyThresholdDays() {
        return this.dormancy?.data?.thresholdDays;
    }

    get score() {
        return this.health.data.score;
    }

    get calculatedAt() {
        return this.health.data.calculatedAt;
    }

    get statusLabel() {
        if (this.score >= HEALTHY_THRESHOLD) return "良好";
        if (this.score >= AT_RISK_THRESHOLD) return "要注意";
        return "リスクあり";
    }

    get statusBadgeClass() {
        if (this.score >= HEALTHY_THRESHOLD) return "slds-theme_success";
        if (this.score >= AT_RISK_THRESHOLD) return "slds-theme_warning";
        return "slds-theme_error";
    }

    get ringVariant() {
        if (this.score >= HEALTHY_THRESHOLD) return "base-autocomplete";
        if (this.score >= AT_RISK_THRESHOLD) return "warning";
        return "expired";
    }

    get scoreAriaLabel() {
        return `ヘルススコア ${this.score} / 100、${this.statusLabel}`;
    }

    get weightsHelpText() {
        return (
            "総合スコア（0〜100）は次の加重平均です: " +
            this.health.data.factors
                .map((f) => `${f.label} ${f.weight}%`)
                .join("、")
        );
    }

    get factors() {
        const factors = this.health.data.factors;
        const minScore = Math.min(...factors.map((f) => f.score));
        return factors.map((f) => ({
            ...f,
            isWeakest: f.score === minScore,
            ariaLabel: `${f.label}: ${f.score} / 100`
        }));
    }
}
