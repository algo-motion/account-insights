import { createElement } from "@lwc/engine-dom";
import AccountInsights from "c/accountInsights";
import getDormancyStatus from "@salesforce/apex/AccountInsightsController.getDormancyStatus";

// Apex の wire をテスト用アダプタに差し替え、emit／error でデータを流し込めるようにする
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
jest.mock(
    "@salesforce/apex/AccountInsightsController.getDormancyStatus",
    () => {
        const {
            createApexTestWireAdapter
        } = require("@salesforce/sfdx-lwc-jest");
        return { default: createApexTestWireAdapter(jest.fn()) };
    },
    { virtual: true }
);

const DORMANT_WITH_CONTACT = {
    isDormant: true,
    hasContact: true,
    lastContactDate: "2026-11-05",
    daysSinceLastContact: 45,
    thresholdDays: 30
};

const DORMANT_NO_CONTACT = {
    isDormant: true,
    hasContact: false,
    lastContactDate: null,
    daysSinceLastContact: null,
    thresholdDays: 30
};

const NOT_DORMANT = {
    isDormant: false,
    hasContact: true,
    lastContactDate: "2026-12-10",
    daysSinceLastContact: 10,
    thresholdDays: 30
};

/**
 * コンポーネントを生成して DOM に追加する。
 * @returns {HTMLElement} 生成したコンポーネント
 */
function createComponent() {
    const element = createElement("c-account-insights", {
        is: AccountInsights
    });
    element.recordId = "001000000000001AAA";
    document.body.appendChild(element);
    return element;
}

/**
 * 保留中のマイクロタスクを処理し、再描画を待つ。
 * @returns {Promise<void>}
 */
function flushPromises() {
    return Promise.resolve();
}

describe("c-account-insights 休眠取引先アラート", () => {
    afterEach(() => {
        // jsdom はテスト間で共有されるため、DOM をリセットする
        while (document.body.firstChild) {
            document.body.removeChild(document.body.firstChild);
        }
        jest.clearAllMocks();
    });

    it("読み込み中は警告もエラーも表示しない", () => {
        const element = createComponent();

        expect(
            element.shadowRoot.querySelector('[data-id="dormancy-alert"]')
        ).toBeNull();
        expect(
            element.shadowRoot.querySelector('[data-id="dormancy-error"]')
        ).toBeNull();
    });

    it("取得に失敗した場合はエラーメッセージを表示する", async () => {
        const element = createComponent();
        getDormancyStatus.error({
            message: "活動を参照する権限がありません。"
        });
        await flushPromises();

        const error = element.shadowRoot.querySelector(
            '[data-id="dormancy-error"]'
        );
        expect(error).not.toBeNull();
        expect(error.textContent).toContain("活動を参照する権限がありません。");
        expect(
            element.shadowRoot.querySelector('[data-id="dormancy-alert"]')
        ).toBeNull();
    });

    it("休眠でない取引先では警告を表示しない", async () => {
        const element = createComponent();
        getDormancyStatus.emit(NOT_DORMANT);
        await flushPromises();

        expect(
            element.shadowRoot.querySelector('[data-id="dormancy-alert"]')
        ).toBeNull();
    });

    it("休眠かつ接触記録ありの場合は最終接触日・経過日数・しきい値付きの警告を表示する", async () => {
        const element = createComponent();
        getDormancyStatus.emit(DORMANT_WITH_CONTACT);
        await flushPromises();

        const alert = element.shadowRoot.querySelector(
            '[data-id="dormancy-alert"]'
        );
        expect(alert).not.toBeNull();
        expect(alert.getAttribute("role")).toBe("status");
        expect(alert.textContent).toContain("休眠取引先");
        expect(alert.textContent).toContain("45 日間接触なし");
        expect(alert.textContent).toContain("基準: 30 日");

        const date = alert.querySelector("lightning-formatted-date-time");
        expect(date).not.toBeNull();
        expect(date.value).toBe("2026-11-05");

        const icon = alert.querySelector("lightning-icon");
        expect(icon.iconName).toBe("utility:warning");
        expect(icon.alternativeText).toBe("警告");
    });

    it("休眠かつ接触記録なしの場合は「接触記録なし」としきい値付きの警告を表示する", async () => {
        const element = createComponent();
        getDormancyStatus.emit(DORMANT_NO_CONTACT);
        await flushPromises();

        const alert = element.shadowRoot.querySelector(
            '[data-id="dormancy-alert"]'
        );
        expect(alert).not.toBeNull();
        expect(alert.getAttribute("role")).toBe("status");
        expect(alert.textContent).toContain("休眠取引先: 接触記録なし");
        expect(alert.textContent).toContain("基準: 30 日");
        expect(alert.querySelector("lightning-formatted-date-time")).toBeNull();
        expect(alert.querySelector("lightning-icon").alternativeText).toBe(
            "警告"
        );
    });
});
