---
description: "360° タイムラインの WBS・作業一覧"
---

# WBS・作業一覧: 360° タイムライン

| 文書番号 | 版数 | 作成日     | 作成者     | 承認者 |
| -------- | ---- | ---------- | ---------- | ------ |
| WBS-002  | 0.1  | 2026-12-20 | AlgoMotion | 未定   |

**入力**: specs/002-360-timeline/spec.md(要件定義書), plan.md(基本設計書)

**前提**: 要件定義書・基本設計書のレビュー承認済みであること（基本設計書 1.6 の憲章からの逸脱を含む）

## 改訂履歴

| 版数 | 日付       | 変更内容 | 作成者     | 承認者 |
| ---- | ---------- | -------- | ---------- | ------ |
| 0.1  | 2026-12-20 | 初版作成 | AlgoMotion | 未定   |

## 記法

- 形式: `- [ ] T001 [P] [FR-001] タスク名 — 成果物: ファイルパス / 工数: 0.5人日`
- `[P]`: 他タスクと並行作業可能(別ファイル・依存なし)
- `[FR-xxx]`: 対応する要件ID(要件定義書とのトレーサビリティ)。非機能要件は `[NFR-xxx]`
- 工数単位: 人日(1人日 = 8時間)
- パス: Apex は `force-app/main/default/classes/`、LWC は `force-app/main/default/lwc/accountInsights/`。新規 Apex クラスには `-meta.xml`（`apiVersion` 68.0、`status` Active）も作る
- コメント・ApexDoc の説明文・UI テキストは日本語、識別子は英語（憲章 V）

## 工程別サマリ

| WBS | 工程       | タスク数 | 予定工数(人日) | 主な成果物                                          | 完了条件                    |
| --- | ---------- | -------- | -------------- | --------------------------------------------------- | --------------------------- |
| 1   | 環境構築   | 2        | 0.6            | ベースライン確認結果、デモデータのスクリプト        | ビルド成功                  |
| 2   | 詳細設計   | 2        | 0.2            | データ定義（data-model.md）、I/F 定義（contracts/） | レビュー承認                |
| 3   | テスト設計 | 2        | 1.0            | Apex テストクラス、Jest テスト                      | レビュー承認                |
| 4   | 製造       | 7        | 3.6            | Apex（DTO・Selector・Service・Controller）、LWC     | 静的解析エラー0件           |
| 5   | 単体テスト | 2        | 0.75           | テスト結果                                          | 全件合格・カバレッジ80%以上 |
| 6   | 結合テスト | 2        | 1.0            | 検証手順書の実施結果                                | 全件合格                    |
| 7   | 仕上げ     | 4        | 0.7            | CLAUDE.md、リリースノート、受入確認結果             | 受入確認                    |
|     | **合計**   | **21**   | **7.85**       |                                                     |                             |

## 1. 環境構築

- [x] T001 ベースラインの確認（`sf project deploy start --dry-run --source-dir force-app` と `npx sfdx-lwc-jest -- force-app/main/default/lwc/accountInsights` が成功すること。失敗する場合は着手前に報告する） — 成果物: 確認結果 / 工数: 0.1人日
- [x] T002 [P] [FR-001] デモデータの拡張（research.md R9）: `seed-demo-data.apex` で件名「Email」の ToDo に `TaskSubtype = 'Email'` を設定し、約半数の取引先に契約（`Status = 'Draft'`、`StartDate` は過去 400 日〜未来 60 日、`ContractTerm = 12`）を 1 件作成してログに件数を出す。`cleanup-demo-data.apex` は取引先の削除前に契約を削除し、ログに件数を出す — 成果物: scripts/apex/seed-demo-data.apex、scripts/apex/cleanup-demo-data.apex / 工数: 0.5人日

## 2. 詳細設計

- [x] T003 [FR-002, FR-004, FR-006] テーブル定義(data-model.md)の確定: 1 章の種類ごとの絞り込み条件・表示日付、2 章の `AccountTimelineDTO`／`AccountTimelineDTO.Item` のプロパティ、4 章の並び順、5 章の定数を基本設計書と突き合わせ、差異があれば修正する — 成果物: specs/002-360-timeline/data-model.md / 工数: 0.1人日
- [x] T004 [P] [FR-009, FR-010, FR-011, FR-012] API仕様(contracts/)の確定: `getTimeline` の入出力・エラー・空の `types` の扱いと、画面表示の定義（2.2 種類の表示、2.3 状態ごとの表示）を基本設計書 4 章と突き合わせ、差異があれば修正する — 成果物: specs/002-360-timeline/contracts/getTimeline.md / 工数: 0.1人日

## 3. テスト設計(実装前に作成・失敗することを確認)

- [x] T005 [P] [FR-001, FR-002, FR-003, FR-005, FR-006, FR-007, FR-008, FR-011] Apex 単体テストケース作成: `AccountInsightsTimelineTest`（`@IsTest private class`、`@TestSetup` で取引先を作成、日付は `Date.today()` からの相対値）に次を書く — 5 種類がそれぞれ data-model.md 1 章の代表日・件名・状態で返る／ちょうど 365 日前は含み 366 日前は含まない／未来の商談・会議・契約は含まない／メール以外の ToDo と子行動（`IsChild`）は含まない／data-model.md 4 章の並び順（同日の時刻あり・なし、種類の順）／51 件で先頭 50 件と `hasMore = true`、ちょうど 50 件で `hasMore = false`／`types` で絞り込める／空の `types` は 0 件／未知の種類キーは Controller 経由で `AuraHandledException`／オブジェクトの参照権限がないユーザー（Minimum Access - Salesforce プロファイル）では例外にならずその種類が除外される。実装前の dry-run で、未定義のクラス・メソッドによるコンパイルエラーになることを確認する — 成果物: force-app/main/default/classes/AccountInsightsTimelineTest.cls（+ -meta.xml） / 工数: 0.5人日
- [x] T006 [P] [FR-003, FR-004, FR-006, FR-009, FR-010, FR-011, FR-012] LWC 単体テストケース作成: `accountInsights.test.js` に `getTimeline` の `jest.mock`（`createApexTestWireAdapter`）を追加し、タイムラインの読み込み中（スピナー）、エラー（他の表示に影響しない）、全種類で 0 件（MSG-001）、項目あり（種類のラベル・アイコンの代替テキスト、日付、件名のリンク、状態）、`hasMore = true`（MSG-003）、チェックボックスの変更で wire のパラメータ `types` が変わること、全種類の選択解除で MSG-002、件名クリックで `NavigationMixin.Navigate` が呼ばれることを検証する。既存のテストは残す。実装前に実行して失敗することを確認する — 成果物: force-app/main/default/lwc/accountInsights/**tests**/accountInsights.test.js / 工数: 0.5人日

## 4. 製造

- [x] T007 [P] [FR-002, FR-004] DTO の実装: `public with sharing class AccountTimelineDTO` に data-model.md 2 章の `AccountTimelineDTO.items`、`AccountTimelineDTO.hasMore` と、内部クラス `Item` の `AccountTimelineDTO.Item.type`、`.recordId`、`.title`、`.status`、`.itemDate`、`.itemDateTime` を `@AuraEnabled` プロパティとして定義する。`items` は空リスト、`hasMore` は false で初期化する。日本語の ApexDoc を付ける — 成果物: force-app/main/default/classes/AccountTimelineDTO.cls（+ -meta.xml） / 工数: 0.25人日
- [x] T008 [P] [FR-001, FR-005, FR-007, FR-008] Selector の実装: `AccountInsightsSelector` に `getOpportunitiesForTimeline`、`getCasesForTimeline`、`getEmailsForTimeline`、`getMeetingsForTimeline`、`getContractsForTimeline`（引数 `Id accountId, Date periodStart, Integer limitRows`、ケースは `Datetime periodStartDateTime`）を追加する。data-model.md 1 章の各オブジェクトの絞り込み条件・取得項目（状態は `toLabel()`）で、`WITH USER_MODE`、`ORDER BY 表示日付 DESC LIMIT :limitRows`。戻り値は `List<SObject 型>`（0 件なら空）。日本語の ApexDoc を付ける — 成果物: force-app/main/default/classes/AccountInsightsSelector.cls / 工数: 0.5人日
- [x] T009 [FR-001, FR-002, FR-003, FR-005, FR-006, FR-007, FR-008, FR-011] Service の実装: `AccountInsightsService` に data-model.md 5 章の `TIMELINE_PERIOD_DAYS`、`TIMELINE_MAX_ITEMS`（ApexDoc 付き定数）と `public static AccountTimelineDTO getTimeline(Id accountId, List<String> types)` を追加する。処理: 種類キーの検証（未知なら `IllegalArgumentException`、research.md R5）→ `Schema.SObjectType.<Object>.isAccessible()` で参照できない種類を除外（R6）→ `periodStart = Date.today().addDays(-TIMELINE_PERIOD_DAYS)` を計算（R2）→ 選択された種類だけ Selector を `limitRows = TIMELINE_MAX_ITEMS + 1` で呼ぶ → data-model.md 2.1 の `AccountTimelineDTO.Item` に変換（件名が空なら「（件名なし）」、契約は名前が空なら「契約 {ContractNumber}」）→ data-model.md 4 章の順に並べる `Comparator<AccountTimelineDTO.Item>` の private 内部クラスで並べ替え → 先頭 `TIMELINE_MAX_ITEMS` 件と `AccountTimelineDTO.hasMore` を設定。既存の `getHealthScore`／`getDormancyStatus` は変更しない（T007、T008 に依存） — 成果物: force-app/main/default/classes/AccountInsightsService.cls / 工数: 1.0人日
- [x] T010 [FR-010] Controller の実装: `AccountInsightsController` に `@AuraEnabled(cacheable=true) public static AccountTimelineDTO getTimeline(Id accountId, List<String> types)` を追加し、Service に委譲して例外を `AuraHandledException` に変換する。日本語の ApexDoc を付ける（contracts/getTimeline.md 1 章、T009 に依存） — 成果物: force-app/main/default/classes/AccountInsightsController.cls / 工数: 0.1人日
- [x] T011 [P] [FR-003, FR-004, FR-006, FR-009, FR-010, FR-011, FR-012] LWC JavaScript の実装: `accountInsights.js` のクラスを `NavigationMixin(LightningElement)` に変更し、`getTimeline` の import、種類の定数（contracts/getTimeline.md 2.2 のキー・ラベル・アイコン）、選択中の種類（初期値は全種類）、`@wire(getTimeline, { accountId: "$timelineAccountId", types: "$selectedTypes" }) timeline;`（種類が 0 件のときは `timelineAccountId` を undefined にして Apex を呼ばない）、状態ごとの getter（読み込み中、エラーとメッセージ、0 件と MSG-001／MSG-002 の切り替え、`hasMore`）、表示用の項目（ラベル、アイコン、時刻表示の有無、`/lightning/r/{recordId}/view` の href）、チェックボックスの変更ハンドラ、件名クリックで `preventDefault` して `NavigationMixin.Navigate`（`standard__recordPage`、`actionName: "view"`）するハンドラを実装する。既存の getter はすべて `?.` のオプショナルチェーンを使う — 成果物: force-app/main/default/lwc/accountInsights/accountInsights.js / 工数: 1.0人日
- [x] T012 [FR-004, FR-006, FR-009, FR-010, FR-011, FR-013] LWC HTML の実装: `accountInsights.html` の `<p>360° タイムライン: …</p>` プレースホルダーだけを置き換え、基本設計書 4.2〜4.4 と contracts/getTimeline.md 2 章のとおり、見出し、`lightning-checkbox-group`（横並び）、スピナー、エラー、MSG-001／MSG-002、SLDS タイムライン（`slds-timeline`、種類のアイコンとラベル、`lightning-formatted-date-time`、件名のリンク、状態）、MSG-003 を実装する。テスト用に `data-id` 属性を付ける。他のプレースホルダーは変更しない（T011 に依存） — 成果物: force-app/main/default/lwc/accountInsights/accountInsights.html / 工数: 0.5人日
- [x] T013 静的解析: `sf project deploy start --dry-run --source-dir force-app`、`sf code-analyzer run --target force-app/main/default/classes --rule-selector "pmd:(Security,Performance,ErrorProne)"`、`npx prettier --check`（Apex・LWC の JS）、`npm run lint` を実行し、エラー・新たな違反を 0 件にする（T007〜T012 に依存） — 成果物: 静的解析結果 / 工数: 0.25人日

## 5. 単体テスト

- [x] T014 Apex 単体テスト実施・不具合修正: Apex をデプロイし、`sf apex run test --class-names AccountInsightsServiceTest --class-names AccountInsightsTimelineTest --code-coverage --result-format human --wait 10` で全件合格・組織全体のカバレッジ 80% 以上を確認する（T005、T013 に依存） — 成果物: テスト結果 / 工数: 0.5人日
- [x] T015 [P] LWC 単体テスト実施・不具合修正: `npx sfdx-lwc-jest -- force-app/main/default/lwc/accountInsights` で全件合格を確認する（T006、T013 に依存） — 成果物: テスト結果 / 工数: 0.25人日

## 6. 結合テスト

- [x] T016 [FR-001, FR-003, FR-004, FR-005, FR-006, FR-007, FR-009, FR-011, FR-012] 結合シナリオ実施: `force-app` をデプロイし、`npm run data:clean` → `npm run data:seed` でデモデータを作り直してから、quickstart.md 5 章の全シナリオを実施して結果を記録する（T002、T014、T015 に依存） — 成果物: specs/002-360-timeline/quickstart.md の実施結果 / 工数: 0.5人日
- [x] T017 [NFR-001, NFR-002, NFR-005] 非機能確認: タイムラインの取得失敗時にヘルススコア・休眠アラートが表示されること、項目数の多い取引先でカードの表示の追加遅延が 1 秒未満であること、権限の異なるユーザー（ケースの参照権限なしなど）で参照できる種類だけが表示されることを確認する（T016 に依存） — 成果物: 非機能確認結果 / 工数: 0.5人日

## 7. 仕上げ

- [x] T018 [P] CLAUDE.md の更新: アーキテクチャ節に `getTimeline`（Controller／Service／Selector）、`AccountTimelineDTO`、`TIMELINE_PERIOD_DAYS`／`TIMELINE_MAX_ITEMS`、期間を開始日のバインドで表す理由（基本設計書 1.6）、種類ごとの代表日を日本語で追記し、予定機能の一覧から 360° タイムラインを外す — 成果物: CLAUDE.md / 工数: 0.1人日
- [x] T019 [P] リリースノートの作成: 変更内容、デプロイ手順（`force-app` のデプロイ、デモデータの再作成）、既知の制約（項目レベルの権限不足はエラー表示、ページ送りなし、キャッシュによる表示の遅れ）を記載する — 成果物: specs/002-360-timeline/release-notes.md / 工数: 0.25人日
- [x] T020 [NFR-006] アクセシビリティ確認: quickstart.md 6 章（種類の読み上げ、リンクとチェックボックスのキーボード操作）を確認する（T016 に依存） — 成果物: 確認結果 / 工数: 0.1人日
- [x] T021 [FR-001, FR-011, FR-012] 受入確認: 要件定義書 2.3 のユーザーストーリー 1〜3 の受入シナリオをレコードページで確認する（T016〜T020 に依存） — 成果物: 受入確認結果 / 工数: 0.25人日

## 依存関係

- 2 → 3 → 4 → 5 → 6 → 7(同一工程内の[P]タスクは並行可)
- 1 の T002（デモデータ）は 6 の T016 までに完了していればよい
- 4 の中では T007・T008 → T009 → T010、T011 → T012 の順。T011 は Apex（T007〜T010）と並行できる。T013 は 4 の最後
- 5 の T014 と T015 は並行可。7 の T018 と T019 は並行可

## 要件トレーサビリティ

| 要件ID  | 設計タスク | 製造タスク       | テストタスク           |
| ------- | ---------- | ---------------- | ---------------------- |
| FR-001  | T003       | T002, T008, T009 | T005, T014, T016, T021 |
| FR-002  | T003       | T007, T009       | T005, T014             |
| FR-003  | T003       | T009, T011       | T005, T006, T014, T016 |
| FR-004  | T003       | T007, T011, T012 | T006, T015, T016       |
| FR-005  | T003       | T008, T009       | T005, T014, T016       |
| FR-006  | T003       | T009, T011, T012 | T005, T006, T014, T016 |
| FR-007  | T003       | T008, T009       | T005, T014, T016       |
| FR-008  | T003       | T008, T009       | T005, T014, T017       |
| FR-009  | T004       | T011, T012       | T006, T015, T016       |
| FR-010  | T004       | T010, T011, T012 | T006, T015, T017       |
| FR-011  | T004       | T009, T011, T012 | T005, T006, T016, T021 |
| FR-012  | T004       | T011             | T006, T016, T021       |
| FR-013  | -          | T012             | T016                   |
| NFR-001 | -          | T011             | T017                   |
| NFR-002 | T003       | T008, T009       | T017                   |
| NFR-003 | T003       | T009             | T013（レビュー）       |
| NFR-005 | -          | T008, T009       | T005, T017             |
| NFR-006 | T004       | T012             | T020                   |

NFR-004（移行性）は新たなデータを保存しないため、作業なし。

## リスク・課題

| No  | 内容                                                                                                  | 影響                                                    | 対応策                                                                                                               | 担当       | 期限        |
| --- | ----------------------------------------------------------------------------------------------------- | ------------------------------------------------------- | -------------------------------------------------------------------------------------------------------------------- | ---------- | ----------- |
| 1   | デモデータの再作成（T016）で既存のデモデータがすべて削除・再作成される                                | 手動で追加した確認用データが消える                      | 再作成前に必要なデータを控える。デモ取引先（`DEMO-%`）以外は削除されない                                             | AlgoMotion | T016 実施前 |
| 2   | 項目の参照権限が一部欠けるユーザーではタイムライン全体がエラーになる（基本設計書 9 章）               | 一部ユーザーでタイムラインが使えない                    | **解決済み**: 製造時に、項目の参照権限も確認して該当する種類だけを除外するよう変更（research.md R6、基本設計書 0.2） | AlgoMotion | T009        |
| 3   | 憲章 III からの逸脱（期間を開始日のバインドで表す、基本設計書 1.6）の承認                             | 承認されない場合、Selector の書き方を変更する必要がある | 基本設計書のレビューで承認を得る。不承認なら各クエリを `LAST_N_DAYS:365` に変更（NFR-003 は未達として記録）          | AlgoMotion | T003        |
| 4   | Apex のテストは実装前にコンパイルできないため、「失敗することを確認」はコンパイルエラーでの確認になる | テストファーストの確認が形式的になる                    | 製造後、テストが期待どおりの理由で失敗・成功することを T014 で確認する                                               | AlgoMotion | T014        |
