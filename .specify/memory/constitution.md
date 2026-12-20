# Account Insights 憲章

## 基本原則

### I. レイヤー化された Apex アーキテクチャ

Apex コードは Controller → Service → Selector のレイヤー構成に従わなければならない（MUST）。UI との契約には DTO を使う。

- Controller（`*Controller`）は `@AuraEnabled` のエントリポイントの公開のみを行い、処理を Service に委譲し、
  例外を `AuraHandledException` に変換しなければならない（MUST）。ビジネスロジックや SOQL を含めてはならない
  （MUST NOT）。
- Service（`*Service`）はすべてのビジネスロジックと計算を持たなければならない（MUST）。インラインの SOQL を
  含めてはならない（MUST NOT）。データの読み取りはすべて Selector を経由する。
- Selector（`*Selector`）は SOQL を書く唯一の場所でなければならない（MUST）。各メソッドは 1 つの問いに答え、
  null ではない値（`0`、空のコレクション、または初期値入りのマップ）を返す。
- LWC に返すデータは `@AuraEnabled` プロパティを持つ DTO で整形しなければならない（MUST）。LWC は算出結果について
  SObject の生の構造に依存してはならない（MUST NOT）。

理由: 関心事ごとに置き場所を 1 つにすることで、クエリをセキュリティとガバナ制限の観点でレビューしやすくなり、
UI との契約に触れずにスコアリングロジックを変更できる。

### II. デフォルトで安全

- すべての Apex クラスは、レビューで承認され文書化された例外がない限り、`with sharing` で宣言しなければならない
  （MUST）。
- すべての SOQL クエリは、オブジェクトと項目レベルのセキュリティを適用するために `WITH USER_MODE` を使わなければ
  ならない（MUST）（PMD `ApexCRUDViolation` で必須）。
- UI に表示するエラーは `AuraHandledException` を経由しなければならない（MUST）。スタックトレースや内部の詳細を
  ユーザーに公開してはならない（MUST NOT）。
- シークレット、組織の認証情報、ローカルの組織設定（`.sf/`、`.sfdx/`）をコミットしてはならない（MUST NOT）。

理由: このコンポーネントは多くのユーザーのレコードページで動作する。データの可視性は、追加のコードなしに
各ユーザーの権限と一致しなければならない。

### III. 透明で決定的なスコアリング

取引先ヘルススコアは、UI に表示される内容から説明できなければならない（MUST）。

- すべてのファクターは、0〜100 の範囲のスコア、重み、人が読める `label`、およびスコアの元になった生の入力値を
  示す `displayValue` を生成しなければならない（MUST）。
- ファクターの重みは合計がちょうど 100 になるパーセント値でなければならない（MUST）。総合スコアは
  `Σ (weight / 100 × score)` とする。
- スコアリングのしきい値とペナルティは、ApexDoc 付きの名前付き `private static final` 定数でなければならない
  （MUST）。計算式内のマジックナンバーは認めない。
- 「過去 12 か月」は `LAST_N_DAYS:365` で表さなければならない（MUST）（`LAST_N_YEARS:1` は使わない）。
- データが欠けている場合は、明示的で文書化されたスコア（例: 完了した商談がない → 中立の 50、活動がない → 0）と、
  その旨を示す `displayValue` に対応付けなければならない（MUST）。例外をスローしたり null を返したりしては
  ならない（MUST NOT）。
- 不明なファクターキーは明示的に失敗しなければならず（`IllegalArgumentException`）、黙って無視してはならない。
- UI のステータス区分（良好 ≥ 70、要注意 ≥ 40、リスクあり < 40）は、1 か所で名前付き定数として定義しなければ
  ならない（MUST）。

理由: ユーザーはスコアに基づいて行動する。入力値までたどれない数値は信頼を損なう。

### IV. マージ前の検証

- 新規または変更した Apex には、成功パス、データなしのパス、エラーパスをカバーする Apex テストクラスを
  含めなければならない（MUST）。組織全体のカバレッジは 75% 以上とし、実行だけでなくスコアに対するアサーションを
  含める。
- 新規または変更した LWC の動作には、UI の各状態（読み込み中、エラー、データなし、データあり）に対する Jest テストが
  なければならない（MUST）。コンポーネントに手を入れる際は、プレースホルダーのテスト（`expect(1).toBe(1)`）を
  置き換えなければならない（MUST）。
- Apex はコミット前に dry-run デプロイ（`sf project deploy start --dry-run`）に成功しなければならない（MUST）。
  pre-commit の Prettier ステップは Apex の構文エラーで失敗するため。
- Apex は、PMD の Security、Performance、ErrorProne ルールセットによる Code Analyzer で、新たな違反がない状態で
  合格しなければならない（MUST）。

理由: 組織が唯一の実行環境である。デプロイ済みの組織よりもローカルでエラーを見つけるほうがはるかに安い。

### V. 文書化されたシンプルさ

- すべての Apex クラスとメンバー（public／private を問わず）は ApexDoc（`@description`、および該当する場合は
  `@param`／`@return`）を持たなければならない（MUST）。
- コメント、ApexDoc の説明文、UI テキスト、ドキュメントは日本語で書かなければならない（MUST）。識別子
  （クラス名、メソッド名、変数名、API 名）、ファクターキー、ピックリスト値、ApexDoc のタグ名は英語（ASCII）の
  ままとする。
- 現在の機能に必要なものだけを作る（YAGNI）。LWC の予定機能はプレーンな `<p>` プレースホルダーとして残し、
  各機能は自分のプレースホルダーだけを置き換える。
- 空のブロック（空のコンストラクタ、空の `when else`）を追加してはならない（MUST NOT）（PMD
  `EmptyStatementBlock`）。
- 複雑さの追加（新しいレイヤー、フレームワーク、トリガー、非同期ジョブ）は、機能の計画で正当化しなければ
  ならない（MUST）。

理由: これは学習用のラボプロジェクトであり、読みやすく最小限のコードは機能と同じくらい重要な成果物である。

## プラットフォームと技術の制約

- プラットフォーム: Salesforce DX プロジェクト、ソース形式、`sourceApiVersion` 68.0、名前空間なし、
  単一のパッケージディレクトリ `force-app/main/default/`。
- バックエンド: Apex のみ。UI: SLDS と基本の `lightning-*` コンポーネントを使った Lightning Web Components。
  改定なしにサードパーティの UI ライブラリを使わない。
- データアクセスはガバナ制限を守る: レコードを読み込むより集計クエリ（`SUM`、`COUNT`、`GROUP BY`）を優先し、
  ループ内で SOQL や DML を実行しない。
- LWC は可能な限り `cacheable=true` の Apex を `@wire` で読み込む。UI の getter は、Jest では wire の値が
  undefined になるため、オプショナルチェーン（`this.health?.`）を使う。
- フォーマットは Prettier（`prettier-plugin-apex` と `@prettier/plugin-xml` 付き）が担う。LWC の HTML は対象外で、
  折り返さない。LWC の JavaScript は ESLint（`eslint.config.js`）で検査する。
- デモデータの作成と削除は `scripts/apex/seed-demo-data.apex` と `scripts/apex/cleanup-demo-data.apex` だけで行う。

## 開発ワークフローと品質ゲート

- 作業はフィーチャーブランチ（`feat/…`、`fix/…`、`chore/…`）で行い、プルリクエストは `master` 向けに作成する。
  `master` への直接コミットは認めない。
- コミットメッセージには種別のプレフィックス（`feat:`、`fix:`、`chore:`、`docs:`、`add:`）を付け、1 つの論理的な
  変更を記述する。
- pre-commit フック（husky + lint-staged）に合格しなければならない（MUST）: Prettier、LWC JavaScript への ESLint、
  関連する Jest テスト。フックをスキップしてはならない（MUST NOT）（`--no-verify`）。
- PR を作成する前に、作成者は次を満たしていなければならない（MUST）: dry-run デプロイの成功、Jest テストの成功、
  Code Analyzer の新たな違反なし、そしてスコアリングの変更の場合は、匿名 Apex またはデモデータを投入した
  レコードページでの手動確認。
- Spec Kit の機能（`/speckit-specify` → `/speckit-plan` → `/speckit-tasks` → `/speckit-implement`）は、実装前に
  計画の Constitution Check に合格しなければならない（MUST）。

## ガバナンス

- この憲章は、このリポジトリの他の慣行より優先される。`CLAUDE.md` やその他のガイダンスと矛盾する場合は、
  改定されるまで憲章が優先される。
- 改定は、このファイルを編集するプルリクエストで行い、理由を記載し、バージョンを上げ、最終改定日を更新する。
  既存のコードに影響する変更には、移行に関する注記またはフォローアップのタスクを含める。
- バージョニングはセマンティックバージョニングに従う: 原則の削除または再定義は MAJOR、新しい原則やセクションの
  追加、またはガイダンスの大幅な拡充は MINOR、明確化や文言の修正は PATCH。
- すべての PR レビューとすべての Spec Kit の計画で、基本原則への準拠を確認しなければならない（MUST）。逸脱がある場合は、
  その正当な理由を計画の Complexity Tracking セクションに記録しなければならない（MUST）。
- 実行時の開発ガイダンス（コマンド、アーキテクチャのメモ）は `CLAUDE.md` にある。

**Version**: 2.0.0 | **Ratified**: 2026-12-19 | **Last Amended**: 2026-12-20
