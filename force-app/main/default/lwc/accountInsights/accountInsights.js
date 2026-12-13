import { api, LightningElement, wire } from "lwc";
import getHealthScore from "@salesforce/apex/AccountInsightsController.getHealthScore";

const HEALTHY_THRESHOLD = 70;
const AT_RISK_THRESHOLD = 40;

export default class AccountInsights extends LightningElement {
    @api recordId;

    @wire(getHealthScore, { accountId: "$recordId" })
    health;

    handleRetry() {
        //TODO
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
        // Apex errors carry the message in body.message, JS errors in message
        const error = this.health?.error;
        return (
            error?.body?.message ??
            error?.message ??
            "An unknown error occurred."
        );
    }

    get score() {
        return this.health.data.score;
    }

    get calculatedAt() {
        return this.health.data.calculatedAt;
    }

    get statusLabel() {
        if (this.score >= HEALTHY_THRESHOLD) return "Healthy";
        if (this.score >= AT_RISK_THRESHOLD) return "Needs Attention";
        return "At Risk";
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
        return `Health score ${this.score} out of 100, ${this.statusLabel}`;
    }

    get weightsHelpText() {
        return (
            "Overall score (0–100) is a weighted average of: " +
            this.health.data.factors
                .map((f) => `${f.label} ${f.weight}%`)
                .join(", ")
        );
    }

    get hasActivityInfo() {
        return !!this.health?.data && this.health.data.isCold !== undefined;
    }

    get isCold() {
        return this.health.data.isCold === true;
    }

    get coldMessage() {
        const days = this.health.data.daysSinceLastActivity;
        if (days === null || days === undefined) {
            return "No activity recorded yet";
        }
        return `No activity in the last ${days} ${days === 1 ? "day" : "days"}`;
    }

    get lastActivityMessage() {
        const days = this.health.data.daysSinceLastActivity;
        if (days === 0) return "Last activity: today";
        return `Last activity: ${days} ${days === 1 ? "day" : "days"} ago`;
    }

    get factors() {
        const factors = this.health.data.factors;
        const minScore = Math.min(...factors.map((f) => f.score));
        return factors.map((f) => ({
            ...f,
            isWeakest: f.score === minScore,
            ariaLabel: `${f.label}: ${f.score} out of 100`
        }));
    }
}
