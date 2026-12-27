# 基本設計書: 360° タイムライン

| 文書番号 | 版数 | 作成日     | 作成者     | 承認者 |
| -------- | ---- | ---------- | ---------- | ------ |
| BD-002   | 0.2  | 2026-12-20 | AlgoMotion | 未定   |

**フィーチャーブランチ**: `feat/360-timeline`（フィーチャー ID: `002-360-timeline`） | **要件定義書**: [spec.md](./spec.md)

## 改訂履歴

| 版数 | 日付       | 変更内容                                                                                          | 作成者     | 承認者 |
| ---- | ---------- | ------------------------------------------------------------------------------------------------- | ---------- | ------ |
| 0.1  | 2026-12-20 | 初版作成                                                                                          | AlgoMotion | 未定   |
| 0.2  | 2026-12-20 | 実装時の変更を反映（参照権限の確認に項目を追加、契約の件名を契約番号に変更。research.md R6・R10） | AlgoMotion | 未定   |

## 1. システム概要・方式設計

### 1.1 目的・概要

取引先レコードページの取引先ヘルス概要カードに、商談・ケース・メール・会議・契約を過去 365 日分、新しい順に最大 50 件表示する
「360° タイムライン」を追加する（要件定義書 FR-001〜FR-013）。種類による絞り込みと、各項目から元レコードを開く操作を提供する。

実現方式は、既存の Controller → Service → Selector の各クラスにメソッドを追加し、新しい DTO `AccountTimelineDTO` を返す
`@AuraEnabled(cacheable=true)` メソッド `getTimeline(accountId, types)` を公開する。Selector が種類ごとに最大 51 件を
`WITH USER_MODE` で取得し、Service が結合・並べ替え・上限での切り詰めを行う。LWC `accountInsights` は別の `@wire` で読み込み、
HTML の「360° タイムライン」のプレースホルダーだけを置き換える。ヘルススコアと休眠取引先アラートは変更しない。

**対象外**: タイムライン上の編集・作成、メール以外の ToDo、ページ送り、モバイル最適化（要件定義書 1.3、7.2）。

### 1.2 関連文書

| 文書       | ファイル                                               |
| ---------- | ------------------------------------------------------ |
| 要件定義書 | [spec.md](./spec.md)                                   |
| 方式検討書 | [research.md](./research.md)                           |
| データ定義 | [data-model.md](./data-model.md)                       |
| I/F 定義   | [contracts/getTimeline.md](./contracts/getTimeline.md) |
| 検証手順書 | [quickstart.md](./quickstart.md)                       |

### 1.3 技術的前提

| 項目                 | 内容                                                                                                                                                                                               |
| -------------------- | -------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| 言語・バージョン     | Apex（API 68.0）、JavaScript（Lightning Web Components）                                                                                                                                           |
| 主な依存関係         | 標準オブジェクト（Account、Opportunity、Case、Task、Event、Contract）、SLDS（タイムライン）、`lightning-checkbox-group`、`lightning-icon`、`lightning-formatted-date-time`、`lightning/navigation` |
| データ保存           | なし（新しいオブジェクト・項目は作らず、表示のたびに組み立てる）                                                                                                                                   |
| テスト               | Apex テストクラス（`sf apex run test`）、`@salesforce/sfdx-lwc-jest`、dry-run デプロイ、Code Analyzer（PMD）                                                                                       |
| 対象プラットフォーム | Lightning Experience の取引先レコードページ（デスクトップ）                                                                                                                                        |
| プロジェクト種別     | Salesforce DX プロジェクト（Apex + LWC）                                                                                                                                                           |
| 性能目標             | 画面表示の追加遅延 1 秒未満（SC-003、NFR-002）。1 回の表示で SOQL 最大 5 本・最大 255 行                                                                                                           |
| 制約                 | ガバナ制限（ループ内 SOQL なし）、`with sharing` と `WITH USER_MODE`、表示期間 365 日・上限 50 件を各 1 か所で定義（NFR-003）、UI テキストは日本語                                                 |
| 規模                 | 1 画面・1 コンポーネント。取引先あたりのレコード数に関係なく、取得は種類ごとに最大 51 行                                                                                                           |

未確定事項はない（方式は [research.md](./research.md) R1〜R9 で決定済み）。

### 1.4 方式設計

**レイヤー構成と責務**

| レイヤー   | クラス／ファイル                          | 責務                                                                             |
| ---------- | ----------------------------------------- | -------------------------------------------------------------------------------- |
| UI         | `lwc/accountInsights`                     | 種類の絞り込み、`@wire(getTimeline)`、状態ごとの表示、元レコードへの遷移         |
| Controller | `AccountInsightsController.getTimeline`   | Service への委譲、例外の `AuraHandledException` への変換                         |
| Service    | `AccountInsightsService.getTimeline`      | 種類キーの検証、参照権限のない種類の除外、期間の計算、結合・並べ替え・上限の適用 |
| Selector   | `AccountInsightsSelector.get*ForTimeline` | 種類ごとの SOQL（`WITH USER_MODE`、`LIMIT` 付き）                                |
| DTO        | `AccountTimelineDTO`（`Item` 内部クラス） | LWC との契約                                                                     |

```mermaid
sequenceDiagram
    participant U as 利用者
    participant L as LWC accountInsights
    participant C as AccountInsightsController
    participant S as AccountInsightsService
    participant Q as AccountInsightsSelector
    U->>L: レコードページを開く／種類を選ぶ
    L->>C: getTimeline(recordId, types)
    C->>S: getTimeline(accountId, types)
    S->>S: 種類キーの検証、参照権限の確認、periodStart の計算
    loop 選択され、参照できる種類ごと
        S->>Q: get*ForTimeline(accountId, periodStart, 51)
        Q-->>S: レコード（最大 51 件）
    end
    S->>S: Item に変換、並べ替え、先頭 50 件、hasMore 判定
    S-->>C: AccountTimelineDTO
    C-->>L: AccountTimelineDTO
    L-->>U: タイムラインを表示
```

**既存機能との関係**: ヘルススコア（`getHealthScore`）と休眠取引先アラート（`getDormancyStatus`）のロジック・DTO・wire は変更しない。
タイムラインは独立した wire のため、取得失敗が既存表示に影響しない（NFR-001）。

### 1.5 憲章適合性チェック

_ゲート: Phase 0（方式検討）の前に合格し、Phase 1（設計）の後に再確認する。_

| 原則                        | ゲート                                                                                  | 設計前               | 設計後                                                                                                                                |
| --------------------------- | --------------------------------------------------------------------------------------- | -------------------- | ------------------------------------------------------------------------------------------------------------------------------------- |
| I. レイヤー化               | SOQL は Selector のみ、ロジックは Service、Controller は委譲と例外変換のみ、UI へは DTO | 合格                 | 合格: 1.4 の構成。SOQL は `get*ForTimeline` のみ、結合・並べ替えは Service                                                            |
| I. Selector の戻り値        | Selector は null を返さない                                                             | 合格                 | 合格: 各メソッドは `List<SObject>`（0 件なら空リスト）を返す                                                                          |
| II. 安全                    | `with sharing`、`WITH USER_MODE`、`AuraHandledException`                                | 合格                 | 合格: 既存クラスに追加。全クエリ `WITH USER_MODE`。参照権限のない種類は事前に除外（R6）                                               |
| III. 決定的な算出           | しきい値・上限は名前付き定数、不明なキーは明示的に失敗、データなしは明示的に扱う        | 合格                 | 合格: `TIMELINE_PERIOD_DAYS`、`TIMELINE_MAX_ITEMS`。未知の種類キーは `IllegalArgumentException`。並び順は決定的（R4）。0 件は空リスト |
| III. 「過去 12 か月」の表記 | `LAST_N_DAYS:365` で表す                                                                | 要確認               | **逸脱**: NFR-003 のため、定数から計算した開始日のバインドで同じ範囲を表す（1.6、R2）                                                 |
| IV. 検証                    | 新規 Apex のテストクラス、LWC の各状態の Jest テスト、dry-run、PMD                      | 合格（計画に含める） | 合格: `AccountInsightsTimelineTest` と Jest テストを計画（10.2）                                                                      |
| V. シンプルさ               | ApexDoc、日本語の文言、YAGNI、自分のプレースホルダーだけを置き換える                    | 合格                 | 合格: 新規クラスは DTO とテストクラスのみ。ページ送り・編集は対象外。HTML は「360° タイムライン」の `<p>` だけを置き換える            |
| ワークフロー                | フィーチャーブランチ、PR は `master` 向け                                               | 合格                 | 合格: `feat/360-timeline`                                                                                                             |

### 1.6 憲章からの逸脱と正当化

| 逸脱内容                                                                                                                                                         | 必要な理由                                                                                                                                                                                                 | より単純な案を採らなかった理由                                                                                         |
| ---------------------------------------------------------------------------------------------------------------------------------------------------------------- | ---------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- | ---------------------------------------------------------------------------------------------------------------------- |
| 憲章 III「過去 12 か月は `LAST_N_DAYS:365` で表す」に対し、`表示日付 >= :periodStart AND 表示日付 <= TODAY`（`periodStart = 今日 − TIMELINE_PERIOD_DAYS`）で表す | 5 本のクエリで同じ期間を使うため、NFR-003（表示期間を 1 か所で定義）を満たすには定数から計算する必要がある。範囲は `LAST_N_DAYS:365` と同じで、憲章の目的（`LAST_N_YEARS:1` による取りすぎの防止）も満たす | 各クエリに `LAST_N_DAYS:365` を書くと期間の定義が 5 か所に分散する。動的 SOQL は静的なコンパイル検査が効かず読みにくい |

### 1.7 成果物構成

#### 設計文書（この機能）

```text
specs/002-360-timeline/
├── spec.md              # 要件定義書（/speckit-specify）
├── plan.md              # 基本設計書。このファイル（/speckit-plan）
├── research.md          # 方式検討書（Phase 0）
├── data-model.md        # データ定義（Phase 1）
├── quickstart.md        # 検証手順書（Phase 1）
├── contracts/
│   └── getTimeline.md   # I/F・画面表示の定義（Phase 1）
├── checklists/
│   └── requirements.md  # 仕様品質チェックリスト
└── tasks.md             # WBS・作業一覧（Phase 2、/speckit-tasks で作成）
```

#### ソースコード

```text
force-app/main/default/
├── classes/
│   ├── AccountInsightsController.cls      # 変更: getTimeline を追加
│   ├── AccountInsightsService.cls         # 変更: TIMELINE_PERIOD_DAYS、TIMELINE_MAX_ITEMS、getTimeline、並べ替え用 Comparator を追加
│   ├── AccountInsightsSelector.cls        # 変更: 種類ごとの get*ForTimeline（5 メソッド）を追加
│   ├── AccountTimelineDTO.cls             # 新規: タイムラインの DTO（Item 内部クラス）（+ -meta.xml）
│   └── AccountInsightsTimelineTest.cls    # 新規: タイムラインの Apex テストクラス（+ -meta.xml）
└── lwc/accountInsights/
    ├── accountInsights.js                 # 変更: getTimeline の @wire、種類の絞り込み、表示用 getter、NavigationMixin
    ├── accountInsights.html               # 変更: 「360° タイムライン」のプレースホルダーのみ置き換え
    └── __tests__/accountInsights.test.js  # 変更: タイムラインの各状態のテストを追加
scripts/apex/
├── seed-demo-data.apex                    # 変更: メール（TaskSubtype = Email）と契約を作成
└── cleanup-demo-data.apex                 # 変更: 契約を削除
```

**構成の決定**: 既存の単一パッケージ `force-app/main/default/` の構成をそのまま使う。新しいレイヤーは作らず、既存の 3 クラスに
メソッドを追加し、新規クラスは DTO とテストクラスに限る（[research.md](./research.md) R7）。

## 2. システム構成図(インフラ・ネットワーク)

新たなインフラ・ネットワーク要素はない。すべて Salesforce 組織内で完結する。

```mermaid
flowchart LR
    User[利用者のブラウザ] -- HTTPS --> Org[Salesforce 組織<br/>Lightning Experience]
    Org --> Data[(Account / Opportunity / Case<br/>Task / Event / Contract)]
```

| 環境               | 用途                         | 備考                               |
| ------------------ | ---------------------------- | ---------------------------------- |
| 開発組織 `lab-org` | 開発・単体テスト・結合テスト | デモデータは seed スクリプトで作成 |

## 3. 機能一覧(FR-xxxとの対応表)

| 機能 ID | 機能名                 | 対応要件                                       | 実現コンポーネント                                                              | 処理概要                                                                         |
| ------- | ---------------------- | ---------------------------------------------- | ------------------------------------------------------------------------------- | -------------------------------------------------------------------------------- |
| F-001   | 履歴の取得             | FR-001、FR-005、FR-007、FR-008                 | `AccountInsightsSelector.get*ForTimeline`、`AccountInsightsService.getTimeline` | 種類ごとに期間内（今日以前）のレコードを最大 51 件取得。参照権限のない種類は除外 |
| F-002   | 項目への変換と並べ替え | FR-002、FR-003、FR-004                         | `AccountInsightsService`（Comparator）、`AccountTimelineDTO.Item`               | 代表日・時刻・件名・状態を設定し、data-model.md 4 章の順に並べる                 |
| F-003   | 上限の適用             | FR-006                                         | `AccountInsightsService.getTimeline`                                            | 先頭 50 件に切り詰め、超過時に `hasMore = true`                                  |
| F-004   | 公開 API               | FR-010                                         | `AccountInsightsController.getTimeline`                                         | Service に委譲し、例外を `AuraHandledException` に変換                           |
| F-005   | タイムライン表示       | FR-003、FR-004、FR-006、FR-009、FR-010、FR-013 | `accountInsights`（JS／HTML）                                                   | 状態ごとの表示、項目一覧、上限超過の案内                                         |
| F-006   | 種類の絞り込み         | FR-011                                         | `accountInsights`（JS／HTML）                                                   | チェックボックスの選択を wire のパラメータに反映                                 |
| F-007   | 元レコードを開く       | FR-012                                         | `accountInsights`（JS、NavigationMixin）                                        | 件名のリンクからレコードページへ遷移                                             |
| F-008   | デモデータ             | SC-002                                         | `seed-demo-data.apex`、`cleanup-demo-data.apex`                                 | メールと契約を作成・削除                                                         |

## 4. 画面設計(画面遷移図・画面レイアウト)

### 4.1 画面遷移図

画面遷移はない（取引先レコードページ内の表示切り替えのみ。元レコードを開く操作は標準のレコードページへの遷移）。
タイムライン領域の状態遷移は次のとおり。

```mermaid
stateDiagram-v2
    [*] --> 読み込み中
    読み込み中 --> 項目あり
    読み込み中 --> 履歴なし
    読み込み中 --> エラー
    項目あり --> 読み込み中: 種類の選択を変更
    履歴なし --> 読み込み中: 種類の選択を変更
    項目あり --> 元レコード: 件名をクリック
```

### 4.2 画面レイアウト

```text
┌ 取引先ヘルス概要 ─────────────────────────────┐
│ ヘルススコア（既存）                            │
│ 休眠取引先アラート（既存）                       │
│ 360° タイムライン                               │
│ ☑商談 ☑ケース ☑メール ☑会議 ☑契約               │
│ ● [会議] 2026/12/18 10:00  Quarterly Business Review │
│ ● [メール] 2026/12/15      Email                 │
│ ● [ケース] 2026/12/10 14:30 Invoice amount incorrect  新規 │
│ ● [商談] 2026/11/30        Apex Energy JSC - Analytics  成立 │
│ さらに古い項目があります（最新 50 件を表示）       │
│ 営業／カスタマーサービス／ユーティリティ（予定、変更なし） │
└────────────────────────────────────────────┘
```

### 4.3 画面項目定義

| No. | 項目名         | 表示形式                                   | 表示条件                     | データ元                             |
| --- | -------------- | ------------------------------------------ | ---------------------------- | ------------------------------------ |
| 1   | 見出し         | テキスト「360° タイムライン」              | 常に                         | 固定                                 |
| 2   | 種類の絞り込み | チェックボックス（横並び、初期値は全選択） | 常に                         | 固定の種類一覧                       |
| 3   | 種類           | アイコン + ラベル                          | 項目ごと                     | `Item.type` → contracts 2.2 の対応表 |
| 4   | 表示日付       | 日付（ケース・会議は日時）                 | 項目ごと                     | `Item.itemDate`／`Item.itemDateTime` |
| 5   | 件名           | 元レコードへのリンク                       | 項目ごと                     | `Item.title`、`Item.recordId`        |
| 6   | 状態           | テキスト                                   | `Item.status` が null でない | `Item.status`                        |
| 7   | 上限超過の案内 | テキスト                                   | `hasMore = true`             | `AccountTimelineDTO.hasMore`         |

### 4.4 メッセージ一覧

| メッセージ ID | 種別   | 文言                                                          | 表示条件                              |
| ------------- | ------ | ------------------------------------------------------------- | ------------------------------------- |
| MSG-001       | 情報   | 表示できる履歴はありません                                    | 全種類選択で 0 件                     |
| MSG-002       | 情報   | 選択した種類の履歴はありません                                | 絞り込み中で 0 件、または種類が未選択 |
| MSG-003       | 情報   | さらに古い項目があります（最新 50 件を表示）                  | `hasMore = true`                      |
| MSG-004       | エラー | （Apex から返されたメッセージ）／不明なエラーが発生しました。 | 取得失敗                              |
| MSG-005       | 情報   | （件名なし）                                                  | 件名が空の項目（Service で設定）      |

アクセシビリティ: 種類はアイコンの代替テキスト（ラベルと同じ文言）と文字で示す。件名はリンク、絞り込みはチェックボックスで、キーボード操作に対応する。
読み込み中のスピナーには代替テキスト「タイムラインを読み込み中」を付ける。

## 5. 帳票設計

該当なし。

## 6. データベース設計(ER図・テーブル一覧)

### 6.1 ER図

```mermaid
erDiagram
    ACCOUNT ||--o{ OPPORTUNITY : "AccountId"
    ACCOUNT ||--o{ CASE : "AccountId"
    ACCOUNT ||--o{ TASK : "AccountId（TaskSubtype = Email）"
    ACCOUNT ||--o{ EVENT : "AccountId"
    ACCOUNT ||--o{ CONTRACT : "AccountId"
```

### 6.2 テーブル一覧

| オブジェクト／DTO          | 区分（既存／新規）  | 用途                                    | 操作（参照／更新） |
| -------------------------- | ------------------- | --------------------------------------- | ------------------ |
| Account                    | 既存                | 対象の取引先                            | 参照（Id のみ）    |
| Opportunity                | 既存                | 商談の項目                              | 参照               |
| Case                       | 既存                | ケースの項目                            | 参照               |
| Task                       | 既存                | メールの項目（`TaskSubtype = 'Email'`） | 参照               |
| Event                      | 既存                | 会議の項目                              | 参照               |
| Contract                   | 既存                | 契約の項目                              | 参照               |
| AccountTimelineDTO（Item） | 新規（Apex クラス） | LWC との契約                            | -                  |

項目定義と絞り込み条件の詳細は [data-model.md](./data-model.md)。

## 7. 外部インターフェース設計

外部システムとの連携はない。LWC と Apex の間の I/F は次のとおり（詳細は [contracts/getTimeline.md](./contracts/getTimeline.md)）。

| IF ID  | I/F 名                          | 種別                           | 呼び出し元 → 呼び出し先           | 概要                                                       |
| ------ | ------------------------------- | ------------------------------ | --------------------------------- | ---------------------------------------------------------- |
| IF-001 | `getTimeline(accountId, types)` | `@AuraEnabled(cacheable=true)` | LWC → `AccountInsightsController` | 選択した種類のタイムライン（最大 50 件と `hasMore`）を返す |

## 8. エラー処理・ログ設計

### 8.1 エラー処理

| 発生箇所   | エラーの種類               | 処理                                | 利用者への表示                                  |
| ---------- | -------------------------- | ----------------------------------- | ----------------------------------------------- |
| Service    | 未知の種類キー             | `IllegalArgumentException` をスロー | MSG-004（Controller で変換）                    |
| Service    | オブジェクトの参照権限なし | 例外にせず、その種類を除外          | 参照できる種類だけを表示                        |
| Controller | 上記を含むすべての例外     | `AuraHandledException` に変換       | MSG-004                                         |
| LWC        | wire のエラー              | タイムライン領域にだけエラーを表示  | MSG-004。ヘルススコア・休眠アラートは通常どおり |

### 8.2 ログ

新たなログ出力は行わない。調査は Salesforce のデバッグログ（`sf apex tail log`）で行う。レコードの内容（件名など）を `System.debug` で出力しない。

## 9. セキュリティ設計

| 観点                     | 対策                                                                                                      |
| ------------------------ | --------------------------------------------------------------------------------------------------------- |
| レコードの共有           | 既存クラスに追加するため `with sharing` を継承。新規 DTO も `with sharing`                                |
| オブジェクト・項目の権限 | オブジェクトと、クエリが読み取る項目の参照権限を確認し、1 つでも参照できない種類を除外（R6）              |
| クエリの実行             | すべての SOQL に `WITH USER_MODE`（事前の確認で除外しきれない権限不足があれば例外となり、MSG-004 になる） |
| 情報漏えい               | 参照できないレコードは取得しないため、件数や内容は画面に出ない。スタックトレースは返さない                |

**補足**: 項目の参照権限が一部欠ける利用者（例: ToDo の「期日」を参照できない Minimum Access - Salesforce プロファイル）では、
その種類だけが表示されず、他の種類は通常どおり表示される。

## 10. 非機能要件への対応方針

### 10.1 非機能要件ごとの対応

| 要件 ID | 大項目（IPA）            | 対応方針                                                                                                                  |
| ------- | ------------------------ | ------------------------------------------------------------------------------------------------------------------------- |
| NFR-001 | 可用性                   | タイムラインを独立した `@wire` で読み込み、エラーはタイムライン領域にだけ表示する                                         |
| NFR-002 | 性能・拡張性             | 種類ごとに `LIMIT 51`、`AccountId` で絞り込み。1 回の表示で SOQL 最大 5 本・255 行。`cacheable=true` で再表示はキャッシュ |
| NFR-003 | 運用・保守性             | `TIMELINE_PERIOD_DAYS` と `TIMELINE_MAX_ITEMS` を Service の 1 か所で定義（1.6）                                          |
| NFR-004 | 移行性                   | 新しいデータを保存しないため移行なし。デモデータのみ seed スクリプトを更新                                                |
| NFR-005 | セキュリティ             | 9 章のとおり                                                                                                              |
| NFR-006 | システム環境・エコロジー | SLDS と基本コンポーネントのみ使用。種類はアイコンの代替テキストと文字で区別                                               |

### 10.2 テスト方針

| 工程       | 対象                                  | 方法・ツール                                                                                                                                                                                    | 完了基準                                                  |
| ---------- | ------------------------------------- | ----------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- | --------------------------------------------------------- |
| 単体テスト | Apex（Service／Selector／Controller） | `AccountInsightsTimelineTest`: 5 種類の取得と代表日、期間の境界（365／366 日前）、将来の項目の除外、並び順、50 件の上限と `hasMore`、絞り込み、空の種類、未知の種類キー、参照権限のないユーザー | 全件合格、組織全体のカバレッジ 80% 以上（WBS の完了条件） |
| 単体テスト | LWC                                   | Jest: 読み込み中、エラー、履歴なし、絞り込み中の 0 件、項目あり（種類・日付・件名・状態）、`hasMore`、種類の選択変更で wire のパラメータが変わること                                            | 全件合格                                                  |
| 結合テスト | 組織にデプロイした機能                | デモデータの再作成後、[quickstart.md](./quickstart.md) 5 章のシナリオ                                                                                                                           | 全シナリオが期待どおり                                    |
| 受入テスト | 要件定義書 2.3 の受入シナリオ         | レコードページでの確認                                                                                                                                                                          | 全シナリオ合格                                            |
