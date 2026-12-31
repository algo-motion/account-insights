import { api, LightningElement, wire } from "lwc";
import { NavigationMixin } from "lightning/navigation";
import getHealthScore from "@salesforce/apex/AccountInsightsController.getHealthScore";
import getDormancyStatus from "@salesforce/apex/AccountInsightsController.getDormancyStatus";
import getTimeline from "@salesforce/apex/AccountInsightsController.getTimeline";
import getPipeline from "@salesforce/apex/AccountInsightsController.getPipeline";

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

/**
 * 商談の一覧に、レコードページへのリンク URL を付け加える。
 * @param {object[]} opps Apex から受け取った商談の一覧
 * @returns {object[]} url を付け加えた商談の一覧
 */
function withRecordUrl(opps) {
    return (opps ?? []).map((opp) => ({
        ...opp,
        url: `/lightning/r/${opp.recordId}/view`
    }));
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

    @wire(getPipeline, { accountId: "$recordId" })
    pipeline;

    get isPipelineLoading() {
        return !this.pipeline?.data && !this.pipeline?.error;
    }

    get hasPipelineError() {
        return !!this.pipeline?.error;
    }

    get pipelineErrorMessage() {
        return toErrorMessage(this.pipeline?.error);
    }

    get isPipelineEmpty() {
        return this.pipeline?.data?.openCount === 0;
    }

    get hasPipelineData() {
        return this.pipeline?.data?.openCount > 0;
    }

    get pipelineTotalAmount() {
        return this.pipeline?.data?.totalAmount;
    }

    get pipelineOpenCount() {
        return this.pipeline?.data?.openCount;
    }

    get closingSoonDays() {
        return this.pipeline?.data?.closingSoonDays;
    }

    get pipelineStages() {
        const total = this.pipeline?.data?.totalAmount ?? 0;
        return (this.pipeline?.data?.stages ?? []).map((stage) => ({
            ...stage,
            // 合計金額に占めるフェーズの金額の割合（進捗バーの値）
            percent:
                total > 0 ? Math.round(((stage.amount ?? 0) / total) * 100) : 0,
            ariaLabel: `${stage.label}: ${stage.count} 件`
        }));
    }

    get overdueOpps() {
        return withRecordUrl(this.pipeline?.data?.overdue);
    }

    get closingSoonOpps() {
        return withRecordUrl(this.pipeline?.data?.closingSoon);
    }

    get hasOverdue() {
        return this.overdueOpps.length > 0;
    }

    get hasClosingSoon() {
        return this.closingSoonOpps.length > 0;
    }

    get overdueCount() {
        return this.pipeline?.data?.overdueCount ?? 0;
    }

    get closingSoonCount() {
        return this.pipeline?.data?.closingSoonCount ?? 0;
    }

    // 一覧に表示しきれない件数（0 のときは「ほか N 件」を表示しない）
    get overdueMoreCount() {
        return Math.max(this.overdueCount - this.overdueOpps.length, 0);
    }

    get closingSoonMoreCount() {
        return Math.max(this.closingSoonCount - this.closingSoonOpps.length, 0);
    }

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

    // タイムラインの件名とパイプラインの商談名で共通に使う
    handleRecordLinkClick(event) {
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
