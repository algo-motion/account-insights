# Implementation Plan: 休眠取引先アラート（Cold Account Alert）

**Branch**: `feat/cold-account-alert`（Spec Kit のフィーチャー ID: `001-cold-account-alert`） | **Date**: 2026-12-20 | **Spec**: [spec.md](./spec.md)

**Note**: This template is filled in by the `/speckit-plan` command; its definition describes the execution workflow.

## Summary

取引先レコードページの「取引先ヘルス概要」カードに、直近 30 日間に接触（完了済み ToDo、記録されたメール、過去の行動）が
ない取引先を「休眠」として知らせるアラートを表示する。

技術的には、既存の Controller → Service → Selector の各クラスにメソッドを 1 つずつ追加し、新しい DTO
`AccountDormancyDTO` を返す `@AuraEnabled(cacheable=true)` メソッド `getDormancyStatus` を公開する。
Selector は `Task` と `Event` を `WITH USER_MODE` でクエリして閲覧ユーザーが参照できる最新の接触日を求め、
Service が固定しきい値 `DORMANT_THRESHOLD_DAYS = 30` で判定する。LWC `accountInsights` は別の `@wire` で読み込み、
HTML の休眠取引先アラートのプレースホルダーだけを置き換える。ヘルススコアの算出と契約は変更しない。

## Technical Context

**Language/Version**: Apex（API 68.0）、JavaScript（Lightning Web Components）

**Primary Dependencies**: Salesforce Platform 標準オブジェクト（`Account`、`Task`、`Event`）、SLDS、基本の `lightning-*` コンポーネント

**Storage**: なし（新しいオブジェクト・項目は作らず、表示のたびに算出。[data-model.md](./data-model.md)）

**Testing**: Apex テストクラス（`sf apex run test`）、`@salesforce/sfdx-lwc-jest`、dry-run デプロイ、Code Analyzer（PMD）

**Target Platform**: Salesforce Lightning Experience の取引先レコードページ

**Project Type**: Salesforce DX プロジェクト（Apex バックエンド + LWC）

**Performance Goals**: アラートの追加でカードの表示が体感できるほど遅くならない（SC-003: 1 秒未満の追加遅延）。
追加の SOQL は 1 回の表示につき 2 本（各 `LIMIT 1`、`AccountId` で絞り込み）

**Constraints**: ガバナ制限（ループ内 SOQL なし）、`with sharing` と `WITH USER_MODE`（FR-008）、
しきい値は固定値 30 日（Clarifications Q1: A）、UI テキストとドキュメントは日本語

**Scale/Scope**: 1 画面（取引先レコードページ）の 1 コンポーネント。1 取引先あたりの活動数に関係なく、クエリは各 1 行のみ取得

## Constitution Check

_GATE: Must pass before Phase 0 research. Re-check after Phase 1 design._

| 原則                 | ゲート                                                                                               | 設計前               | 設計後                                                                                                                              |
| -------------------- | ---------------------------------------------------------------------------------------------------- | -------------------- | ----------------------------------------------------------------------------------------------------------------------------------- |
| I. レイヤー化        | SOQL は Selector のみ、ロジックは Service、Controller は委譲と例外変換のみ、UI へは DTO              | 合格                 | 合格: `getLatestActivityDates`（Selector）→ `getDormancyStatus`（Service）→ `getDormancyStatus`（Controller）、`AccountDormancyDTO` |
| I. Selector の戻り値 | Selector は null を返さない                                                                          | 合格                 | 合格: 見つかった日付だけを入れた `Map<String, Date>` を返す（なければ空のマップ）                                                   |
| II. 安全             | `with sharing`、`WITH USER_MODE`、`AuraHandledException`                                             | 合格                 | 合格: 既存クラスに追加するため `with sharing` を継承。新 DTO も `with sharing`。両クエリに `WITH USER_MODE`（R1）                   |
| III. 決定的な算出    | しきい値は名前付き定数、データなしは明示的に扱う、例外や null で失敗しない                           | 合格                 | 合格: `DORMANT_THRESHOLD_DAYS`（R4）、接触なし → `hasContact = false` かつ休眠（R5）。ヘルススコアのファクターと重みは無変更        |
| IV. 検証             | 新規 Apex のテストクラス、LWC の各状態の Jest テスト、プレースホルダーテストの置き換え、dry-run、PMD | 合格（計画に含める） | 合格: `AccountInsightsServiceTest` と Jest テストを計画（R7）。カバレッジ 75% のため既存 `getHealthScore` の最小限のテストも含める  |
| V. シンプルさ        | ApexDoc、日本語の文言、YAGNI、自分のプレースホルダーだけを置き換える、空ブロックなし                 | 合格                 | 合格: 新規クラスは DTO とテストクラスのみ。設定画面・通知・クイックアクションは対象外。HTML は休眠アラートの `<p>` だけを置き換える |
| ワークフロー         | フィーチャーブランチ、PR は `master` 向け                                                            | 合格                 | 合格: `feat/cold-account-alert`                                                                                                     |

違反なし。Complexity Tracking は不要。

## Project Structure

### Documentation (this feature)

```text
specs/001-cold-account-alert/
├── spec.md              # 機能仕様（/speckit-specify）
├── plan.md              # このファイル（/speckit-plan）
├── research.md          # Phase 0（/speckit-plan）
├── data-model.md        # Phase 1（/speckit-plan）
├── quickstart.md        # Phase 1（/speckit-plan）
├── contracts/
│   └── getDormancyStatus.md   # Phase 1: Apex メソッドと画面表示の契約
├── checklists/
│   └── requirements.md  # 仕様品質チェックリスト
└── tasks.md             # Phase 2（/speckit-tasks で作成。/speckit-plan では作成しない）
```

### Source Code (repository root)

```text
force-app/main/default/
├── classes/
│   ├── AccountInsightsController.cls      # 変更: getDormancyStatus を追加
│   ├── AccountInsightsService.cls         # 変更: DORMANT_THRESHOLD_DAYS と getDormancyStatus を追加
│   ├── AccountInsightsSelector.cls        # 変更: getLatestActivityDates（Task／Event の最新接触日）を追加
│   ├── AccountDormancyDTO.cls             # 新規: 休眠判定の DTO（+ -meta.xml）
│   └── AccountInsightsServiceTest.cls     # 新規: Apex テストクラス（+ -meta.xml）
└── lwc/accountInsights/
    ├── accountInsights.js                 # 変更: getDormancyStatus の @wire と表示用 getter
    ├── accountInsights.html               # 変更: 休眠取引先アラートのプレースホルダーのみ置き換え
    └── __tests__/accountInsights.test.js  # 変更: プレースホルダーテストを各状態のテストに置き換え
```

**Structure Decision**: 既存の単一パッケージディレクトリ `force-app/main/default/` の構成をそのまま使う。
新しいレイヤーやコンポーネントは作らず、既存の 3 クラスにメソッドを追加し、新規クラスは DTO とテストクラスに限る
（[research.md](./research.md) R3）。

## Complexity Tracking

> **Fill ONLY if Constitution Check has violations that must be justified**

違反なし。
