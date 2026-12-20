import { createElement } from "@lwc/engine-dom";
import AccountInsights from "c/accountInsights";

describe("c-account-insights", () => {
    afterEach(() => {
        // jsdom インスタンスは同じファイル内のテストケースで共有されるため、DOM をリセットする
        while (document.body.firstChild) {
            document.body.removeChild(document.body.firstChild);
        }
    });

    it("TODO: CLI コマンドで生成されたテストケース。テストロジックを記述すること", () => {
        // 準備 (Arrange)
        const element = createElement("c-account-insights", {
            is: AccountInsights
        });

        // 実行 (Act)
        document.body.appendChild(element);

        // 検証 (Assert)
        // const div = element.shadowRoot.querySelector('div');
        expect(1).toBe(1);
    });
});
