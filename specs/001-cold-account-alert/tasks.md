---
description: "休眠取引先アラートの実装タスク一覧"
---

# Tasks: 休眠取引先アラート（Cold Account Alert）

**Input**: Design documents from `/specs/001-cold-account-alert/`

**Prerequisites**: plan.md, spec.md, research.md, data-model.md, contracts/getDormancyStatus.md, quickstart.md

**Tests**: 憲章 IV（新規 Apex のテストクラス、LWC の各状態の Jest テスト、プレースホルダーテストの置き換え）と
research.md R7 によりテストは必須。各ユーザーストーリーにテストタスクを含める。

**Organization**: Tasks are grouped by user story to enable independent implementation and testing of each story.

## Format: `[ID] [P?] [Story] Description`

- **[P]**: Can run in parallel (different files, no dependencies)
- **[Story]**: Which user story this task belongs to (US1, US2)
- Include exact file paths in descriptions

## Path Conventions

- Salesforce DX の単一パッケージ: Apex は `force-app/main/default/classes/`、LWC は `force-app/main/default/lwc/accountInsights/`
- 新規 Apex クラスには `-meta.xml`（`apiVersion` 68.0、`status` Active）を同じフォルダに作る
- コメント・ApexDoc の説明文・UI テキストは日本語、識別子は英語（憲章 V）

---

## Phase 1: Setup (Shared Infrastructure)

**Purpose**: 変更前のベースラインが正常であることを確認する

- [x] T001 ブランチ `feat/cold-account-alert` 上で、`force-app/main/default/` のベースラインを確認する: `sf project deploy start --dry-run --metadata ApexClass` と `npx sfdx-lwc-jest -- force-app/main/default/lwc/accountInsights` が成功することを確認し、失敗する場合は着手前に報告する

---

## Phase 2: Foundational (Blocking Prerequisites)

**Purpose**: 休眠判定のバックエンド（DTO → Selector → Service → Controller）と Apex テストの土台。US1・US2 の両方が使う

**⚠️ CRITICAL**: No user story work can begin until this phase is complete

- [x] T002 [P] `force-app/main/default/classes/AccountDormancyDTO.cls` と `AccountDormancyDTO.cls-meta.xml` を新規作成する。`public with sharing class`、data-model.md の `AccountDormancyDTO.isDormant`、`AccountDormancyDTO.hasContact`、`AccountDormancyDTO.lastContactDate`、`AccountDormancyDTO.daysSinceLastContact`、`AccountDormancyDTO.thresholdDays` を `@AuraEnabled` の `{ get; set; }` プロパティとして定義し、各プロパティとクラスに日本語の ApexDoc を付ける。空のコンストラクタは作らない（PMD `EmptyStatementBlock`）
- [x] T003 [P] `force-app/main/default/classes/AccountInsightsSelector.cls` に `public static Map<String, Date> getLatestActivityDates(Id accountId)` を追加する。research.md R1 のとおり 2 本のクエリ（data-model.md の `Task.AccountId`／`Task.IsClosed`／`Task.ActivityDate` で絞る完了済み ToDo、`Event.AccountId`／`Event.ActivityDate` で絞る今日以前の行動）を `ORDER BY ActivityDate DESC LIMIT 1`、`WITH USER_MODE` で実行し、見つかった日付だけをキー `'task'`／`'event'` で入れたマップを返す（見つからなければ空のマップ、null は返さない）。リストで受けて空チェックし、単一行代入の `QueryException` を避ける。日本語の ApexDoc を付ける
- [x] T004 `force-app/main/default/classes/AccountInsightsService.cls` に、data-model.md の「しきい値」`DORMANT_THRESHOLD_DAYS`（`private static final Integer`、ApexDoc 付き）と `public static AccountDormancyDTO getDormancyStatus(Id accountId)` を追加する。`AccountInsightsSelector.getLatestActivityDates` の値のうち新しいほうを最終接触日とし、research.md R5 と data-model.md の検証ルールに従って `AccountDormancyDTO.hasContact`、`AccountDormancyDTO.lastContactDate`、`AccountDormancyDTO.daysSinceLastContact`、`AccountDormancyDTO.isDormant`、`AccountDormancyDTO.thresholdDays` を設定する。既存の `getHealthScore`／`addFactor` は変更しない（T002、T003 に依存）
- [x] T005 `force-app/main/default/classes/AccountInsightsController.cls` に `@AuraEnabled(cacheable=true) public static AccountDormancyDTO getDormancyStatus(Id accountId)` を追加する。`AccountInsightsService.getDormancyStatus` に委譲し、既存の `getHealthScore` と同じく例外を `AuraHandledException` に変換する。日本語の ApexDoc を付ける（契約: contracts/getDormancyStatus.md、T004 に依存）
- [x] T006 `force-app/main/default/classes/AccountInsightsServiceTest.cls` と `AccountInsightsServiceTest.cls-meta.xml` を新規作成する（`@IsTest private class`）。`@TestSetup` で取引先を 1 件作り、`Date.today()` からの相対日数で完了済み ToDo（`TaskSubtype` 指定可）、未完了 ToDo、行動を作る private のヘルパーメソッドを用意する。最初のテストとして Controller 経由の `getDormancyStatus` 呼び出しと、エラーパス（オブジェクト権限のないユーザーで `System.runAs` し、`AuraHandledException` がスローされることをアサート）を書く（T005 に依存）
- [x] T007 `sf project deploy start --dry-run --metadata ApexClass` で `force-app/main/default/classes/` 全体のコンパイルを確認する（T002〜T006 に依存）

**Checkpoint**: バックエンドが完成し、`getDormancyStatus` が契約どおりの DTO を返す。ユーザーストーリーの UI 実装を開始できる

---

## Phase 3: User Story 1 - 長期間接触のない取引先に気づく (Priority: P1) 🎯 MVP

**Goal**: 最後の接触が 30 日より前の取引先で、取引先ヘルス概要カードに最終接触日・経過日数・しきい値付きの警告を表示し、30 日以内に接触がある取引先では何も表示しない

**Independent Test**: 最後の完了 ToDo が 45 日前の取引先と 10 日前の取引先を開き、前者にだけ警告が表示されることを確認する（quickstart.md「休眠（日付あり）」「接触あり」「メールのみ」）

### Tests for User Story 1 ⚠️

- [x] T008 [P] [US1] `force-app/main/default/classes/AccountInsightsServiceTest.cls` に US1 のテストを追加する: 10 日前の完了 ToDo → 休眠でない、45 日前の完了 ToDo → 休眠かつ `daysSinceLastContact = 45`、5 日前のメール（`TaskSubtype = 'Email'` の完了 ToDo）→ 休眠でない、ちょうど 30 日前 → 休眠でない、31 日前 → 休眠、最近の未完了 ToDo は無視される、過去の行動も接触として数える、完了 ToDo と行動の新しいほうが使われる。各テストで `isDormant`、`hasContact`、`lastContactDate`、`daysSinceLastContact`、`thresholdDays` をアサートする
- [x] T009 [P] [US1] `force-app/main/default/lwc/accountInsights/__tests__/accountInsights.test.js` のプレースホルダーテスト（`expect(1).toBe(1)`）を置き換える。`jest.mock` と `createApexTestWireAdapter` で `@salesforce/apex/AccountInsightsController.getHealthScore` と `getDormancyStatus` をモックし、休眠アラートについて次を検証する: 読み込み中は警告なし、エラー時はエラーメッセージを表示、`isDormant = false` なら警告なし、`isDormant = true` かつ `hasContact = true` なら `role="status"` の警告に経過日数としきい値が含まれ、アイコンに代替テキスト「警告」がある

### Implementation for User Story 1

- [x] T010 [US1] `force-app/main/default/lwc/accountInsights/accountInsights.js` に `getDormancyStatus` の import と `@wire(getDormancyStatus, { accountId: "$recordId" }) dormancy;` を追加し、表示用 getter（休眠かつ接触記録ありの判定、最終接触日、経過日数、しきい値、エラーの有無とメッセージ）を `this.dormancy?.` のオプショナルチェーンで実装する。しきい値は DTO の `thresholdDays` を使い、JS に定数を重複定義しない（research.md R4）
- [x] T011 [US1] `force-app/main/default/lwc/accountInsights/accountInsights.html` の `<p>「休眠」取引先アラート: …</p>` プレースホルダーだけを置き換え、contracts/getDormancyStatus.md「画面表示の契約」のとおり、エラー表示と、休眠かつ接触記録ありの警告（SLDS 警告スタイル、`role="status"`、`utility:warning` アイコン、`lightning-formatted-date-time` で最終接触日）を実装する。他のプレースホルダーは変更しない（FR-010、T010 に依存）
- [x] T012 [US1] `npx sfdx-lwc-jest -- force-app/main/default/lwc/accountInsights` を実行して T009 が成功することを確認し、Apex と `LightningComponentBundle:accountInsights` をデプロイして、quickstart.md の「休眠（日付あり）」「接触あり」「メールのみ」のシナリオを組織で確認する（T008〜T011 に依存）

**Checkpoint**: US1 が単独で動作する。接触記録のない取引先は、US2 が完了するまで警告が表示されない

---

## Phase 4: User Story 2 - 一度も接触記録のない取引先を識別する (Priority: P2)

**Goal**: 参照できる接触記録が 1 件もない取引先で、「接触記録なし」の警告を表示する

**Independent Test**: 活動が 1 件もない取引先を開き、「休眠取引先: 接触記録なし。基準: 30 日」が表示されることを確認する（quickstart.md「接触記録なし」「将来の予定のみ」）

### Tests for User Story 2 ⚠️

- [x] T013 [P] [US2] `force-app/main/default/classes/AccountInsightsServiceTest.cls` に US2 のテストを追加する: 活動なし → `hasContact = false`、`isDormant = true`、`lastContactDate` と `daysSinceLastContact` が null、将来の行動のみ → 接触記録なし、未完了 ToDo のみ → 接触記録なし
- [x] T014 [P] [US2] `force-app/main/default/lwc/accountInsights/__tests__/accountInsights.test.js` に、`isDormant = true` かつ `hasContact = false` のとき「接触記録なし」としきい値を含む警告が表示され、最終接触日が表示されないことを検証するテストを追加する

### Implementation for User Story 2

- [x] T015 [US2] `force-app/main/default/lwc/accountInsights/accountInsights.js` に、休眠かつ接触記録なしを判定する getter を追加する
- [x] T016 [US2] `force-app/main/default/lwc/accountInsights/accountInsights.html` の休眠アラート部分に、contracts/getDormancyStatus.md の「接触記録なし」の警告表示を追加する（T015 に依存）
- [x] T017 [US2] Jest を実行して T014 が成功することを確認し、LWC をデプロイして quickstart.md の「接触記録なし」「将来の予定のみ」のシナリオを組織で確認する（T013〜T016 に依存）

**Checkpoint**: US1 と US2 の両方が動作する

---

## Phase 5: Polish & Cross-Cutting Concerns

**Purpose**: カバレッジ、静的解析、ドキュメント、最終検証

- [x] T018 `force-app/main/default/classes/AccountInsightsServiceTest.cls` に、既存の `getHealthScore` の最小限のテストを追加する（組織全体のカバレッジ 75% のため。research.md R7）: 4 つのファクターが返ること、各スコアが 0〜100 であること、重みの合計が 100 であること、総合スコアが 0〜100 であることをアサートする
- [x] T019 `sf code-analyzer run --target force-app/main/default/classes --rule-selector "pmd:(Security,Performance,ErrorProne)"` を実行し、`force-app/main/default/classes/` に新たな違反がないことを確認する（あれば修正する）
- [x] T020 [P] `npx prettier --check` で `force-app/main/default/classes/` と `force-app/main/default/lwc/accountInsights/accountInsights.js` のフォーマットを確認し、`npm run lint` で ESLint が成功することを確認する
- [x] T021 Apex をデプロイし、`sf apex run test --class-names AccountInsightsServiceTest --code-coverage --result-format human --wait 10` で全テストが成功し、組織全体のカバレッジが 75% 以上であることを確認する（T018 に依存）
- [x] T022 [P] `CLAUDE.md` のアーキテクチャ節に `getDormancyStatus`（Controller／Service／Selector）、`AccountDormancyDTO`、`DORMANT_THRESHOLD_DAYS`、`Task`／`Event` を `WITH USER_MODE` でクエリする理由を日本語で追記し、「Apex テストクラスはまだない」の記述を `AccountInsightsServiceTest` に合わせて更新する
- [ ] T023 quickstart.md の全手順（ローカル検証、デプロイとテスト、デモデータでの全シナリオ、アクセシビリティ、ヘルススコアへの影響なし）を実施し、結果を確認する（T019〜T022 に依存）

---

## Dependencies & Execution Order

### Phase Dependencies

- **Setup (Phase 1)**: 依存なし
- **Foundational (Phase 2)**: Setup 完了後。すべてのユーザーストーリーをブロックする
- **User Stories (Phase 3〜4)**: Foundational 完了後。US1 → US2 の順を推奨（同じ JS／HTML／テストファイルを編集するため）
- **Polish (Phase 5)**: US1・US2 の完了後

### User Story Dependencies

- **User Story 1 (P1)**: Foundational 完了後に開始できる。他のストーリーに依存しない
- **User Story 2 (P2)**: Foundational 完了後に開始できる。バックエンドは Foundational で完成しているため US1 に機能的には依存しないが、
  `accountInsights.js`／`accountInsights.html`／テストファイルを US1 と共有するため、同時に進める場合はファイルの競合に注意する

### Within Each User Story

- テスト（T008/T009、T013/T014）を先に書き、実装（JS → HTML）の後に成功させる
- JS の getter（T010、T015）→ HTML（T011、T016）→ 検証（T012、T017）

### Parallel Opportunities

- T002（DTO）と T003（Selector）は別ファイルで並行可能
- T008（Apex テスト）と T009（Jest テスト）は並行可能。T013 と T014 も同様
- T020（フォーマット／ESLint）と T022（CLAUDE.md）は並行可能
- 同じファイルを編集するタスク（例: T006・T008・T013・T018 はすべて `AccountInsightsServiceTest.cls`）は並行不可

---

## Parallel Example: User Story 1

```bash
# US1 のテストを同時に作成する:
Task: "T008 AccountInsightsServiceTest.cls に US1 の休眠判定テストを追加"
Task: "T009 accountInsights.test.js のプレースホルダーテストを休眠アラートの各状態のテストに置き換え"
```

## Parallel Example: Foundational

```bash
# DTO と Selector を同時に作成する:
Task: "T002 AccountDormancyDTO.cls を新規作成"
Task: "T003 AccountInsightsSelector.getLatestActivityDates を追加"
```

---

## Implementation Strategy

### MVP First (User Story 1 Only)

1. Phase 1: Setup を完了する
2. Phase 2: Foundational を完了する（バックエンド一式）
3. Phase 3: User Story 1 を完了する
4. **STOP and VALIDATE**: quickstart.md の US1 シナリオで単独に検証する
5. 必要ならデモする

### Incremental Delivery

1. Setup + Foundational → バックエンド完成
2. US1 を追加 → 単独で検証 → デモ（MVP）
3. US2 を追加 → 単独で検証 → デモ
4. Polish → カバレッジ・静的解析・ドキュメント → PR 作成

---

## Notes

- [P] タスク = 別ファイルで、未完了タスクへの依存がない
- [Story] ラベルは、タスクとユーザーストーリーの対応を示す
- Apex をコミットする前に dry-run デプロイを実行する（pre-commit の Prettier は Apex の構文エラーで失敗するため）
- LWC の HTML は Prettier の対象外で、折り返さない
- タスクまたは論理的なまとまりごとにコミットする（プレフィックス `feat:`／`docs:` など）
- 避けること: 曖昧なタスク、同じファイルでの競合、ストーリーの独立性を壊す依存
