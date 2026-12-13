import { createElement } from "@lwc/engine-dom";
import AccountInsights from "c/accountInsights";
import getHealthScore from "@salesforce/apex/AccountInsightsController.getHealthScore";

jest.mock(
    "@salesforce/apex/AccountInsightsController.getHealthScore",
    () => {
        const {
            createApexTestWireAdapter
        } = require("@salesforce/sfdx-lwc-jest");
        return { default: createApexTestWireAdapter(jest.fn()) };
    },
    { virtual: true }
);

const buildData = (overrides = {}) => ({
    score: 80,
    calculatedAt: "2026-12-13T00:00:00.000Z",
    factors: [
        {
            key: "revenue",
            label: "Revenue",
            score: 80,
            weight: 20,
            displayValue: "$1,000 / Year"
        }
    ],
    coldThresholdDays: 30,
    ...overrides
});

const flushPromises = () => Promise.resolve();

describe("c-account-insights", () => {
    let element;

    beforeEach(() => {
        element = createElement("c-account-insights", {
            is: AccountInsights
        });
        document.body.appendChild(element);
    });

    afterEach(() => {
        // The jsdom instance is shared across test cases in a single file so reset the DOM
        while (document.body.firstChild) {
            document.body.removeChild(document.body.firstChild);
        }
    });

    it("shows a neutral line when the account is not cold", async () => {
        getHealthScore.emit(
            buildData({
                isCold: false,
                daysSinceLastActivity: 5,
                lastActivityDate: "2026-12-08"
            })
        );
        await flushPromises();

        expect(element.shadowRoot.querySelector(".cold-alert")).toBeNull();
        const status = element.shadowRoot.querySelector(".cold-status");
        expect(status.textContent).toBe("Last activity: 5 days ago");
    });

    it("shows a warning when the last activity is older than the threshold", async () => {
        getHealthScore.emit(
            buildData({
                isCold: true,
                daysSinceLastActivity: 45,
                lastActivityDate: "2026-10-29"
            })
        );
        await flushPromises();

        const alert = element.shadowRoot.querySelector(".cold-alert");
        expect(alert).not.toBeNull();
        expect(alert.classList.contains("slds-alert_warning")).toBe(true);
        expect(alert.querySelector("lightning-icon").iconName).toBe(
            "utility:warning"
        );
        expect(alert.textContent).toContain("No activity in the last 45 days");
        expect(element.shadowRoot.querySelector(".cold-status")).toBeNull();
    });

    it("shows a warning when there is no activity at all", async () => {
        getHealthScore.emit(
            buildData({
                isCold: true,
                daysSinceLastActivity: null,
                lastActivityDate: null
            })
        );
        await flushPromises();

        const alert = element.shadowRoot.querySelector(".cold-alert");
        expect(alert).not.toBeNull();
        expect(alert.textContent).toContain("No activity recorded yet");
    });

    it("shows no cold status while loading", () => {
        expect(element.shadowRoot.querySelector(".cold-alert")).toBeNull();
        expect(element.shadowRoot.querySelector(".cold-status")).toBeNull();
    });
});
