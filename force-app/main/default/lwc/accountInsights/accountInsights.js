import { api, LightningElement, wire } from "lwc";
import { NavigationMixin } from "lightning/navigation";
import getHealthScore from "@salesforce/apex/AccountInsightsController.getHealthScore";
import getDormancyStatus from "@salesforce/apex/AccountInsightsController.getDormancyStatus";
import getTimeline from "@salesforce/apex/AccountInsightsController.getTimeline";

const HEALTHY_THRESHOLD = 70;
const AT_RISK_THRESHOLD = 40;

// 360° タイムラインの種類（キー、表示ラベル、アイコン）。並び順はチェックボックスの表示順
const TIMELINE_TYPES = [
    { value: "opportunity", label: "商談", iconName: "standard:opportunity" },
    { value: "case", label: "ケース", iconName: "standard:case" },
    { value: "email", label: "メール", iconName: "standard:email" },
    { value: "meeting", label: "会議", iconName: "standard:event" },
    { value: "contract", label: "契約", iconName: "standard:contract" }
];
const TIMELINE_TYPES_BY_VALUE = Object.fromEntries(
    TIMELINE_TYPES.map((type) => [type.value, type])
);
const ALL_TIMELINE_TYPE_VALUES = TIMELINE_TYPES.map((type) => type.value);
const TIMELINE_EMPTY_MESSAGE = "表示できる履歴はありません";
const TIMELINE_FILTERED_EMPTY_MESSAGE = "選択した種類の履歴はありません";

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

export default class AccountInsights extends NavigationMixin(LightningElement) {
    @api recordId;

    // タイムラインで選択中の種類キー（初期状態は全種類）
    selectedTimelineTypes = [...ALL_TIMELINE_TYPE_VALUES];

    @wire(getHealthScore, { accountId: "$recordId" })
    health;

    @wire(getDormancyStatus, { accountId: "$recordId" })
    dormancy;

    // 種類が 1 つも選択されていないときは accountId を undefined にして Apex を呼ばない
    @wire(getTimeline, {
        accountId: "$timelineAccountId",
        types: "$selectedTimelineTypes"
    })
    timeline;

    get timelineAccountId() {
        return this.selectedTimelineTypes.length > 0
            ? this.recordId
            : undefined;
    }

    get timelineTypeOptions() {
        return TIMELINE_TYPES.map(({ label, value }) => ({ label, value }));
    }

    get hasTimelineTypeSelected() {
        return this.selectedTimelineTypes.length > 0;
    }

    get hasTimelineError() {
        return this.hasTimelineTypeSelected && !!this.timeline?.error;
    }

    get timelineErrorMessage() {
        return toErrorMessage(this.timeline?.error);
    }

    get isTimelineLoading() {
        return (
            this.hasTimelineTypeSelected &&
            !this.timeline?.data &&
            !this.timeline?.error
        );
    }

    get timelineEmptyMessage() {
        if (!this.hasTimelineTypeSelected) {
            return TIMELINE_FILTERED_EMPTY_MESSAGE;
        }
        if (this.timeline?.error || this.timeline?.data?.items?.length !== 0) {
            return null;
        }
        return this.selectedTimelineTypes.length ===
            ALL_TIMELINE_TYPE_VALUES.length
            ? TIMELINE_EMPTY_MESSAGE
            : TIMELINE_FILTERED_EMPTY_MESSAGE;
    }

    get hasTimelineItems() {
        return (
            this.hasTimelineTypeSelected &&
            !this.timeline?.error &&
            this.timeline?.data?.items?.length > 0
        );
    }

    get timelineHasMore() {
        return !!this.timeline?.data?.hasMore;
    }

    get timelineItems() {
        return (this.timeline?.data?.items ?? []).map((item) => {
            const type = TIMELINE_TYPES_BY_VALUE[item.type];
            return {
                ...item,
                typeLabel: type?.label ?? item.type,
                iconName: type?.iconName ?? "standard:record",
                hasTime: !!item.itemDateTime,
                url: `/lightning/r/${item.recordId}/view`
            };
        });
    }

    handleTimelineTypeChange(event) {
        this.selectedTimelineTypes = event.detail.value;
    }

    handleTimelineItemClick(event) {
        // 標準のリンク遷移の代わりに、Lightning のレコードページへ遷移する
        event.preventDefault();
        this[NavigationMixin.Navigate]({
            type: "standard__recordPage",
            attributes: {
                recordId: event.currentTarget.dataset.recordId,
                actionName: "view"
            }
        });
    }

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
