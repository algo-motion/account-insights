# CLAUDE.md

このファイルは、このリポジトリで作業する Claude Code (claude.ai/code) 向けのガイダンスです。

## プロジェクト

**Account Insights** の Salesforce DX プロジェクト（API 68.0、名前空間なし）。取引先レコードページに配置する LWC と、取引先ヘルススコア（Account Health Score）を算出する Apex で構成される。ソースは `force-app/main/default/` 配下にある。ユーザーとはベトナム語でやり取りする。コメント、ApexDoc、UI テキスト、ドキュメントは日本語で書く。識別子（クラス名、メソッド名、変数名、API 名）、ファクターキー、ピックリスト値は英語（ASCII）のまま変えない。

## コマンド

```bash
# デプロイ（デフォルト組織のエイリアス `lab-org` は、git 管理外の .sf/config.json でローカルに設定）
sf project deploy start --metadata ApexClass
sf project deploy start --metadata LightningComponentBundle:accountInsights
sf project deploy start --dry-run --metadata ApexClass      # 組織を変更せずにコンパイルを確認する

# LWC の Jest テストを個別に実行
npx sfdx-lwc-jest -- force-app/main/default/lwc/accountInsights   # 単一のコンポーネント／テストファイル

# フォーマット
npx prettier --check force-app/main/default/classes/<File>.cls

# 静的解析（Apex に PMD ルールを適用。rule-selector にはスペースを入れない）
sf code-analyzer run --target force-app/main/default/classes --rule-selector "pmd:(Security,Performance,ErrorProne)"

# 匿名 Apex の実行／デバッグログ
sf apex run --file <file.apex>
sf apex tail log --debug-level SFDC_DevConsole
```

Apex のテストは `AccountInsightsServiceTest`（休眠判定と `getHealthScore` の最小限のテスト）にある。`sf apex run test --class-names AccountInsightsServiceTest --code-coverage --result-format human --wait 10` で実行する（組織へのデプロイが必要）。ヘルススコアのロジックは、匿名 Apex で `AccountInsightsService.getHealthScore(accountId)` を呼び出してファクターを出力して確認することもできる。

## アーキテクチャ

Apex はレイヤー構成で、SOQL は Selector にのみ書く。

- `AccountInsightsService.getHealthScore` はファクターごとに Selector を 1 回呼び出し、その結果を `Map<String, Decimal>` として private の `addFactor(dto, values, key)` に渡す。`addFactor` は `switch on key`（`revenue`、`openCases`、`lastActivity`、`winRate`。`when else` は例外をスローする）。各分岐で 0〜100 のスコア、重み、`displayValue` 文字列を算出する。スコアリング定数（`REVENUE_TARGET`、`OPEN_CASE_PENALTY`、`DAYS_INACTIVE_PENALTY`）はクラス先頭の `private static final`。最後に `dto.calcScore()` を呼び出す。
- `AccountInsightsSelector` は static のクエリメソッドを持つ。すべて `WITH USER_MODE` を使い（PMD `ApexCRUDViolation` で必須）、「過去 12 か月」には `LAST_N_DAYS:365` を使う（`LAST_N_YEARS:1` は `>=` と組み合わせると約 2 年になるため使わない）。戻り値は null にしない（0、または空／初期値入りのマップ）。`Task.ActivityDate` は `MAX()` に対応していないため、`Account.LastActivityDate` を使う。
- `AccountInsightsDTO` のファクターの重みは合計 100 になるパーセント値。`calcScore()` は `weight / 100 * score` を合計する。
- 休眠取引先アラートは `getDormancyStatus`（Controller → Service → Selector）が `AccountDormancyDTO` を返す。ヘルススコアとは別のメソッド・DTO・`@wire` なので、片方のエラーがもう片方に影響しない。Selector の `getLatestActivityDates` は、完了済みで日付のある `Task`（記録されたメールを含む）と今日以前の `Event` の最新日付を `WITH USER_MODE` で取得する。`Account.LastActivityDate` は閲覧ユーザーが参照できない活動や将来の行動も反映するため、ここでは使わない。しきい値は Service の `DORMANT_THRESHOLD_DAYS`（30 日、ちょうど 30 日は休眠ではない）で、LWC は DTO の `thresholdDays` を表示する。

LWC `accountInsights`:

- UI の状態を返す getter は `this.health?.` のオプショナルチェーンを使う。Jest では wire の値が undefined になるため。
- ヘルプテキストは `${label} ${weight}%` を表示するので、重みはパーセント値のままにする。
- HTML にはヘルススコアのセクションと、予定機能（タイムライン、営業／カスタマーサービス／ユーティリティのカード）のプレーンテキストの `<p>` プレースホルダーが含まれる（休眠取引先アラートは実装済み）。実装する機能のプレースホルダーだけを置き換える。

## 規約とツール

- LWC の HTML は Prettier の対象外で、折り返さない（長い行のまま）。
- pre-commit の Prettier ステップは Apex の構文エラーで失敗するため、Apex をコミットする前に dry-run デプロイを実行する。
- public／private を問わず、すべての Apex メンバーに ApexDoc（`@description`、`@param`、`@return`）を付ける。ApexDoc のタグ名は英語のまま、説明文は日本語で書く。
- PMD は空のブロックを検出する（`EmptyStatementBlock`）。空のコンストラクタや空の `when else` 分岐を追加しない。
- `code-analyzer.yml`: flow エンジンは無効（Python 3.10 以上が必要なため）。ESLint は `eslint.config.js` を使う。
- PR は `master` 向けに作成する。GitHub で `@claude` とメンションすると `.github/workflows/claude.yml` 経由で Claude が起動する。
- Spec Kit のスキル、コアテンプレート、スクリプト（`.claude/skills/speckit-*`、`.specify/templates/*.md`、`.specify/scripts`）は英語のまま残し、編集しない。Spec Kit の更新で上書きされるため。
- 仕様書は日本の SI 文書の書式に合わせ、`.specify/templates/overrides/` のプロジェクト独自テンプレートで定義している（コアテンプレートより優先され、Spec Kit の更新でも上書きされない）。見出しはすべて日本語。
    - `spec-template.md` = 要件定義書（文書情報の表、改訂履歴、1. 概要 〜 9. 用語集）、`plan-template.md` = 基本設計書（1. システム概要・方式設計 〜 10. 非機能要件への対応方針）、`tasks-template.md` = WBS・作業一覧（記法、工程別サマリ、1. 環境構築 〜 7. 仕上げ、依存関係、要件トレーサビリティ、リスク・課題）。
    - `/speckit-*` スキルの英語のセクション名は次の章として読み替える: User Scenarios & Testing／User Stories → 要件定義書 2.3、Functional Requirements → 3.1、Edge Cases → 3.2、Key Entities → 3.3、Success Criteria → 1.4、Assumptions → 7.1、Summary → 基本設計書 1.1、Technical Context → 1.3、Constitution Check → 1.5、Complexity Tracking → 1.6、Project Structure → 1.7。対応表は各テンプレート冒頭のコメントにもある。
    - `/speckit-tasks` はタスクをユーザーストーリー別ではなく工程別（1. 環境構築 〜 7. 仕上げ）にまとめ、ラベルは `[US1]` ではなく要件 ID（`[FR-xxx]`／`[NFR-xxx]`）を付ける。スキルの「ユーザーストーリー別に整理する」指示よりテンプレートを優先する。タスク行の書式 `- [ ] T001 [P] [FR-001] タスク名 — 成果物: パス / 工数: 0.5人日` は変えない（`/speckit-implement` が `- [ ] T###` の行を読み取る）。要件定義書のユーザーストーリー（優先度付き）は受入シナリオとして引き続き書く。
    - `/speckit-clarify` は `## Clarifications`、`/speckit-converge` は `## Phase N: Convergence` を英語の見出しで追記する（スキル側の仕様）。追記後に日本語の見出しへ直してよい。
