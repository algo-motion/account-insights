import { createElement } from "@lwc/engine-dom";
import AccountInsights from "c/accountInsights";
import getDormancyStatus from "@salesforce/apex/AccountInsightsController.getDormancyStatus";
import getTimeline from "@salesforce/apex/AccountInsightsController.getTimeline";
import getPipeline from "@salesforce/apex/AccountInsightsController.getPipeline";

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

jest.mock(
    "@salesforce/apex/AccountInsightsController.getTimeline",
    () => {
        const {
            createApexTestWireAdapter
        } = require("@salesforce/sfdx-lwc-jest");
        return { default: createApexTestWireAdapter(jest.fn()) };
    },
    { virtual: true }
);

jest.mock(
    "@salesforce/apex/AccountInsightsController.getPipeline",
    () => {
        const {
            createApexTestWireAdapter
        } = require("@salesforce/sfdx-lwc-jest");
        return { default: createApexTestWireAdapter(jest.fn()) };
    },
    { virtual: true }
);

// 遷移の呼び出しを検証するため、NavigationMixin を差し替える
const mockNavigate = jest.fn();
jest.mock("lightning/navigation", () => {
    const Navigate = Symbol("Navigate");
    const GenerateUrl = Symbol("GenerateUrl");
    const NavigationMixin = (Base) =>
        class extends Base {
            [Navigate](pageReference) {
                mockNavigate(pageReference);
            }
            [GenerateUrl]() {
                return Promise.resolve("https://www.example.com");
            }
        };
    NavigationMixin.Navigate = Navigate;
    NavigationMixin.GenerateUrl = GenerateUrl;
    return { NavigationMixin };
});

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

const TIMELINE = {
    hasMore: false,
    items: [
        {
            type: "meeting",
            recordId: "00U000000000001AAA",
            title: "Quarterly Business Review",
            status: null,
            itemDate: "2026-12-18",
            itemDateTime: "2026-12-18T01:00:00.000Z"
        },
        {
            type: "email",
            recordId: "00T000000000001AAA",
            title: "Email",
            status: null,
            itemDate: "2026-12-15",
            itemDateTime: null
        },
        {
            type: "case",
            recordId: "500000000000001AAA",
            title: "Invoice amount incorrect",
            status: "新規",
            itemDate: "2026-12-10",
            itemDateTime: "2026-12-10T05:30:00.000Z"
        },
        {
            type: "opportunity",
            recordId: "006000000000001AAA",
            title: "Apex Energy JSC - Analytics",
            status: "成立",
            itemDate: "2026-11-30",
            itemDateTime: null
        },
        {
            type: "contract",
            recordId: "800000000000001AAA",
            title: "契約 00000101",
            status: "ドラフト",
            itemDate: "2026-09-01",
            itemDateTime: null
        }
    ]
};

describe("c-account-insights 360° タイムライン", () => {
    afterEach(() => {
        while (document.body.firstChild) {
            document.body.removeChild(document.body.firstChild);
        }
        jest.clearAllMocks();
    });

    /**
     * タイムラインの要素を data-id で取得する。
     * @param {HTMLElement} element コンポーネント
     * @param {string} id data-id の値
     * @returns {Element} 見つかった要素（なければ null）
     */
    function query(element, id) {
        return element.shadowRoot.querySelector(`[data-id="${id}"]`);
    }

    it("初期状態では全種類を選択して取得し、読み込み中はスピナーを表示する", async () => {
        const element = createComponent();
        await flushPromises();

        expect(getTimeline.getLastConfig()).toEqual({
            accountId: "001000000000001AAA",
            types: ["opportunity", "case", "email", "meeting", "contract"]
        });
        expect(query(element, "timeline-spinner")).not.toBeNull();
        expect(query(element, "timeline-item")).toBeNull();
        expect(
            element.shadowRoot.querySelector("lightning-checkbox-group").value
        ).toEqual(["opportunity", "case", "email", "meeting", "contract"]);
    });

    it("取得に失敗した場合はタイムラインにだけエラーを表示する", async () => {
        const element = createComponent();
        getTimeline.error({ message: "ケースを参照する権限がありません。" });
        getDormancyStatus.emit(DORMANT_NO_CONTACT);
        await flushPromises();

        const error = query(element, "timeline-error");
        expect(error).not.toBeNull();
        expect(error.textContent).toContain(
            "ケースを参照する権限がありません。"
        );
        expect(query(element, "timeline-spinner")).toBeNull();
        expect(query(element, "dormancy-alert")).not.toBeNull();
    });

    it("全種類を選択して 0 件の場合は「表示できる履歴はありません」を表示する", async () => {
        const element = createComponent();
        getTimeline.emit({ hasMore: false, items: [] });
        await flushPromises();

        expect(query(element, "timeline-empty").textContent).toBe(
            "表示できる履歴はありません"
        );
    });

    it("項目を新しい順に、種類・日付・件名のリンク・状態付きで表示する", async () => {
        const element = createComponent();
        getTimeline.emit(TIMELINE);
        await flushPromises();

        const items = element.shadowRoot.querySelectorAll(
            '[data-id="timeline-item"]'
        );
        expect(items.length).toBe(5);

        const caseItem = items[2];
        expect(caseItem.textContent).toContain("ケース");
        expect(caseItem.textContent).toContain("新規");
        const icon = caseItem.querySelector("lightning-icon");
        expect(icon.iconName).toBe("standard:case");
        expect(icon.alternativeText).toBe("ケース");
        const link = caseItem.querySelector("a");
        expect(link.textContent).toBe("Invoice amount incorrect");
        expect(link.getAttribute("href")).toBe(
            "/lightning/r/500000000000001AAA/view"
        );
        // 時刻を持つ種類は日時を表示する
        const caseDate = caseItem.querySelector(
            "lightning-formatted-date-time"
        );
        expect(caseDate.value).toBe("2026-12-10T05:30:00.000Z");
        expect(caseDate.hour).toBe("2-digit");

        const emailItem = items[1];
        expect(emailItem.querySelector("lightning-icon").alternativeText).toBe(
            "メール"
        );
        const emailDate = emailItem.querySelector(
            "lightning-formatted-date-time"
        );
        expect(emailDate.value).toBe("2026-12-15");
        expect(emailDate.hour).toBeUndefined();
        expect(query(element, "timeline-more")).toBeNull();
    });

    it("さらに古い項目がある場合は案内を表示する", async () => {
        const element = createComponent();
        getTimeline.emit({ ...TIMELINE, hasMore: true });
        await flushPromises();

        expect(query(element, "timeline-more").textContent).toBe(
            "さらに古い項目があります（最新 50 件を表示）"
        );
    });

    it("種類の選択を変更すると選択した種類で取得し直す", async () => {
        const element = createComponent();
        getTimeline.emit(TIMELINE);
        await flushPromises();

        element.shadowRoot
            .querySelector("lightning-checkbox-group")
            .dispatchEvent(
                new CustomEvent("change", {
                    detail: { value: ["case", "email"] }
                })
            );
        await flushPromises();

        expect(getTimeline.getLastConfig()).toEqual({
            accountId: "001000000000001AAA",
            types: ["case", "email"]
        });

        getTimeline.emit({ hasMore: false, items: [] });
        await flushPromises();
        expect(query(element, "timeline-empty").textContent).toBe(
            "選択した種類の履歴はありません"
        );
    });

    it("種類をすべて外すと「選択した種類の履歴はありません」を表示する", async () => {
        const element = createComponent();
        getTimeline.emit(TIMELINE);
        await flushPromises();

        element.shadowRoot
            .querySelector("lightning-checkbox-group")
            .dispatchEvent(
                new CustomEvent("change", { detail: { value: [] } })
            );
        await flushPromises();

        expect(query(element, "timeline-empty").textContent).toBe(
            "選択した種類の履歴はありません"
        );
        expect(query(element, "timeline-item")).toBeNull();
    });

    it("件名をクリックすると元レコードのページへ遷移する", async () => {
        const element = createComponent();
        getTimeline.emit(TIMELINE);
        await flushPromises();

        element.shadowRoot
            .querySelectorAll('[data-id="timeline-item"]')[2]
            .querySelector("a")
            .click();

        expect(mockNavigate).toHaveBeenCalledWith({
            type: "standard__recordPage",
            attributes: {
                recordId: "500000000000001AAA",
                actionName: "view"
            }
        });
    });
});

const PIPELINE = {
    totalAmount: 1000000,
    openCount: 4,
    closingSoonDays: 30,
    stages: [
        {
            stageName: "Prospecting",
            label: "見込み",
            count: 1,
            amount: 250000
        },
        {
            stageName: "Negotiation/Review",
            label: "交渉/レビュー",
            count: 3,
            amount: 750000
        }
    ],
    overdue: [
        {
            recordId: "006000000000011AAA",
            name: "Apex Energy JSC - Renewal",
            amount: 300000,
            closeDate: "2026-12-01",
            stageLabel: "交渉/レビュー",
            days: 26
        }
    ],
    overdueCount: 3,
    closingSoon: [
        {
            recordId: "006000000000012AAA",
            name: "Apex Energy JSC - Analytics",
            amount: 250000,
            closeDate: "2027-01-10",
            stageLabel: "見込み",
            days: 14
        }
    ],
    closingSoonCount: 1
};

describe("c-account-insights パイプライン", () => {
    afterEach(() => {
        while (document.body.firstChild) {
            document.body.removeChild(document.body.firstChild);
        }
        jest.clearAllMocks();
    });

    /**
     * パイプラインの要素を data-id で取得する。
     * @param {HTMLElement} element コンポーネント
     * @param {string} id data-id の値
     * @returns {Element} 見つかった要素（なければ null）
     */
    function query(element, id) {
        return element.shadowRoot.querySelector(`[data-id="${id}"]`);
    }

    /**
     * パイプラインの要素を data-id ですべて取得する。
     * @param {HTMLElement} element コンポーネント
     * @param {string} id data-id の値
     * @returns {NodeList} 見つかった要素の一覧
     */
    function queryAll(element, id) {
        return element.shadowRoot.querySelectorAll(`[data-id="${id}"]`);
    }

    it("取引先 Id で取得し、読み込み中はスピナーを表示する", async () => {
        const element = createComponent();
        await flushPromises();

        expect(getPipeline.getLastConfig()).toEqual({
            accountId: "001000000000001AAA"
        });
        expect(query(element, "pipeline-spinner")).not.toBeNull();
        expect(query(element, "pipeline-total")).toBeNull();
    });

    it("取得に失敗した場合はパイプラインにだけエラーを表示する", async () => {
        const element = createComponent();
        getPipeline.error({ message: "商談を参照する権限がありません。" });
        getDormancyStatus.emit(DORMANT_NO_CONTACT);
        await flushPromises();

        const error = query(element, "pipeline-error");
        expect(error).not.toBeNull();
        expect(error.textContent).toContain("商談を参照する権限がありません。");
        expect(query(element, "pipeline-spinner")).toBeNull();
        expect(query(element, "dormancy-alert")).not.toBeNull();
    });

    it("未完了の商談がない場合は「未完了の商談はありません」を表示する", async () => {
        const element = createComponent();
        getPipeline.emit({
            ...PIPELINE,
            totalAmount: 0,
            openCount: 0,
            stages: [],
            overdue: [],
            overdueCount: 0,
            closingSoon: [],
            closingSoonCount: 0
        });
        await flushPromises();

        expect(query(element, "pipeline-empty").textContent).toBe(
            "未完了の商談はありません"
        );
        expect(query(element, "pipeline-total")).toBeNull();
    });

    it("合計金額・件数とフェーズ別の件数・割合を表示する", async () => {
        const element = createComponent();
        getPipeline.emit(PIPELINE);
        await flushPromises();

        expect(query(element, "pipeline-total").value).toBe(1000000);
        expect(query(element, "pipeline-open-count").textContent).toBe(
            "未完了の商談 4 件"
        );

        const stages = queryAll(element, "pipeline-stage");
        expect(stages.length).toBe(2);
        expect(stages[1].textContent).toContain("交渉/レビュー");
        expect(stages[1].textContent).toContain("3 件");
        const bar = stages[1].querySelector("lightning-progress-bar");
        expect(bar.value).toBe(75);
        expect(bar.ariaLabel).toBe("交渉/レビュー: 3 件");
    });

    it("期限切れの商談を超過日数付きで表示し、表示しきれない件数を案内する", async () => {
        const element = createComponent();
        getPipeline.emit(PIPELINE);
        await flushPromises();

        expect(query(element, "overdue-count").label).toBe(3);
        const items = queryAll(element, "overdue-item");
        expect(items.length).toBe(1);
        expect(items[0].textContent).toContain("26 日超過");
        expect(items[0].textContent).toContain("交渉/レビュー");
        const link = items[0].querySelector("a");
        expect(link.textContent).toBe("Apex Energy JSC - Renewal");
        expect(link.getAttribute("href")).toBe(
            "/lightning/r/006000000000011AAA/view"
        );
        expect(
            items[0].querySelector("lightning-formatted-date-time").value
        ).toBe("2026-12-01");
        expect(query(element, "overdue-more").textContent).toBe("ほか 2 件");
    });

    it("間もなく完了予定の商談を残り日数としきい値付きで表示する", async () => {
        const element = createComponent();
        getPipeline.emit(PIPELINE);
        await flushPromises();

        expect(query(element, "closing-heading").textContent).toBe(
            "間もなく完了予定の商談（30 日以内）"
        );
        const items = queryAll(element, "closing-item");
        expect(items.length).toBe(1);
        expect(items[0].textContent).toContain("あと 14 日");
        // 件数と一覧の件数が同じ場合は「ほか N 件」を表示しない
        expect(query(element, "closing-more")).toBeNull();
    });

    it("期限切れ・間もなく完了予定の商談がない場合はそれぞれのメッセージを表示する", async () => {
        const element = createComponent();
        getPipeline.emit({
            ...PIPELINE,
            closingSoonDays: 14,
            overdue: [],
            overdueCount: 0,
            closingSoon: [],
            closingSoonCount: 0
        });
        await flushPromises();

        expect(query(element, "overdue-empty").textContent).toBe(
            "期限切れの商談はありません"
        );
        expect(query(element, "closing-empty").textContent).toBe(
            "14 日以内に完了予定の商談はありません"
        );
        expect(query(element, "overdue-item")).toBeNull();
        expect(query(element, "closing-item")).toBeNull();
    });

    it("商談名をクリックすると商談のレコードページへ遷移する", async () => {
        const element = createComponent();
        getPipeline.emit(PIPELINE);
        await flushPromises();

        query(element, "closing-item").querySelector("a").click();

        expect(mockNavigate).toHaveBeenCalledWith({
            type: "standard__recordPage",
            attributes: {
                recordId: "006000000000012AAA",
                actionName: "view"
            }
        });
    });
});
