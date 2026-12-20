# Research: 休眠取引先アラート（Cold Account Alert）

**Feature**: [spec.md](./spec.md) | **Plan**: [plan.md](./plan.md) | **Date**: 2026-12-20

Technical Context に残った未確定事項と、spec の要件（FR-001〜FR-010）を実現するための技術的な判断をまとめる。

## R1. 最終接触日のデータソース

- **Decision**: `Task` と `Event` を Selector から直接クエリし、新しいほうの日付を最終接触日とする。
    - `Task`: `AccountId = :accountId AND IsClosed = TRUE AND ActivityDate != null AND ActivityDate <= TODAY`
      を `ActivityDate DESC` で並べ、`LIMIT 1`。
    - `Event`: `AccountId = :accountId AND ActivityDate <= TODAY` を `ActivityDate DESC` で並べ、`LIMIT 1`。
    - どちらも `WITH USER_MODE`。
- **Rationale**:
    - FR-008（閲覧ユーザーの権限内で判定）: `Account.LastActivityDate` はシステムが全活動から集計する項目のため、
      ユーザーが参照できない活動の日付まで反映される。`Task`／`Event` を `WITH USER_MODE` でクエリすれば、
      共有設定と項目レベルセキュリティが適用される。
    - spec のエッジケース（将来の予定は接触とみなさない）: `ActivityDate <= TODAY` で将来の行動を除外し、
      その前の活動にフォールバックできる。`LastActivityDate` では将来の行動を除外できない。
    - FR-001（メールも接触に含める）: Salesforce に記録されたメールは `TaskSubtype = 'Email'` の完了済み ToDo として
      保存されるため、`Task` のクエリに自然に含まれる。
    - `Task.AccountId`／`Event.AccountId` は、取引先に直接紐づく活動に加え、その取引先の取引先責任者・商談に紐づく活動
      でも設定されるため、「取引先との接触」として妥当な範囲になる。
- **Alternatives considered**:
    - `Account.LastActivityDate`（既存の Last Activity ファクターと同じ）: クエリ 1 本で済むが、FR-008 と将来日付の
      エッジケースを満たせないため不採用。
    - `MAX(ActivityDate)` の集計クエリ: `Task.ActivityDate` は `MAX()` に対応していない（CLAUDE.md に記載）ため不可。
    - `Task.CompletedDateTime`: デモデータ（seed スクリプト）は過去の `ActivityDate` で完了済み ToDo を作成するため、
      `CompletedDateTime` が作成日時になり、全取引先が「最近接触あり」に見えてしまう。不採用。

## R2. アーカイブ済みの活動

- **Decision**: 通常の SOQL（`ALL ROWS` なし）を使い、アーカイブ済みの活動は対象外とする。
- **Rationale**: Salesforce は 365 日以上前に完了した活動をアーカイブし、通常のクエリでは返さない。
  アーカイブ対象の活動はしきい値 30 日を大きく超えているため、休眠かどうかの判定結果は変わらない。
  表示が「接触記録なし」になるだけで、FR-002／FR-003 の判定には影響しない。
  `ALL ROWS` は削除済みレコードも含み、`WITH USER_MODE` との組み合わせも検証が必要になるため、v1 では使わない。
- **Alternatives considered**: `ALL ROWS` + `IsDeleted = FALSE`。表示の正確さはわずかに上がるが、複雑さに見合わない。

## R3. API の形（ヘルススコアとの分離）

- **Decision**: 既存の `AccountInsightsController` に新しい `@AuraEnabled(cacheable=true)` メソッド
  `getDormancyStatus(Id accountId)` を追加し、新しい DTO `AccountDormancyDTO` を返す。LWC では別の `@wire` で読み込む。
- **Rationale**:
    - FR-009（アラートの取得失敗がヘルススコアに影響しない）: wire を分けることで、片方のエラーがもう片方に波及しない。
    - 憲章 III / spec Assumptions（ヘルススコアのロジックや重みは変更しない）: `AccountInsightsDTO` に項目を足すと
      スコアの契約に触れることになる。DTO を分けると既存の契約は無変更のまま。
    - 憲章 I（レイヤー構成）: Controller → Service → Selector の既存クラスにメソッドを追加するだけで、新しいレイヤーは不要。
- **Alternatives considered**:
    - `AccountInsightsDTO` に休眠項目を追加: wire は 1 本で済むが、取得失敗が両方の表示に波及し、FR-009 を満たしにくい。
    - 専用の Controller／Service／Selector クラス一式: 規模に対してクラスが増えすぎる（YAGNI）。

## R4. しきい値の定義場所

- **Decision**: `AccountInsightsService` に `private static final Integer DORMANT_THRESHOLD_DAYS = 30;` を
  ApexDoc 付きで定義し、DTO の `thresholdDays` として LWC に返す。LWC 側にしきい値を重複定義しない。
- **Rationale**: Clarifications（Q1: A）と FR-007（名前付き定数で 1 か所に定義）、憲章 III（マジックナンバー禁止）に従う。
  表示（FR-004 の「適用中のしきい値 X」）も DTO から取るため、値の定義は 1 か所だけになる。
- **Alternatives considered**: カスタムメタデータ／カスタム設定。Q1 で不要と決定済み。

## R5. 休眠判定の境界

- **Decision**: `daysSinceLastContact = lastContactDate.daysBetween(Date.today())`。
  `isDormant = (lastContactDate == null) || (daysSinceLastContact > DORMANT_THRESHOLD_DAYS)`。
- **Rationale**: spec のエッジケース「ちょうど X 日前は休眠とみなさない」に一致する。
  将来日付は R1 のクエリで除外済みのため、`daysSinceLastContact` は常に 0 以上になる。

## R6. LWC の表示とアクセシビリティ

- **Decision**: 取引先ヘルス概要カード内、HTML の休眠取引先アラートのプレースホルダー `<p>` だけを置き換える。
  休眠時は SLDS の警告スタイル（`slds-notify slds-notify_alert slds-alert_warning`、`role="status"`）に
  `utility:warning` アイコン（代替テキスト付き）と文言を表示する。休眠でないときは何も表示しない。
  読み込み中は何も表示せず（誤ったアラートを出さない）、エラー時はアラート領域にエラーメッセージを表示する。
- **Rationale**: FR-004〜FR-006、FR-009、FR-010。`role="status"` は、ページを開いた直後に割り込み読み上げをする
  `role="alert"` より控えめで、レコードページの補助情報として適切。色だけでなく文言とアイコンで状態を伝える。
- **Alternatives considered**: `lightning-badge` のみの表示。最終接触日と日数を伝えるには情報が足りない。

## R7. テスト方針

- **Decision**:
    - Apex: 新しいテストクラス `AccountInsightsServiceTest` を作成する。休眠判定について、活動なし、最近の完了 ToDo、
      古い完了 ToDo、メール（`TaskSubtype = 'Email'`）、将来の行動のみ、ちょうど 30 日前／31 日前の境界、
      未完了 ToDo は無視、を検証する。Controller 経由の呼び出しと、例外が `AuraHandledException` になるエラーパスも含める。
      組織全体のカバレッジ 75% を確保するため、既存の `getHealthScore` もスコア範囲と重みの合計をアサートする最小限のテストで覆う。
    - LWC: プレースホルダーのテスト（`expect(1).toBe(1)`）を置き換え、`createApexTestWireAdapter` で
      `getDormancyStatus` と `getHealthScore` の wire をモックし、休眠アラートの読み込み中／エラー／非休眠／
      休眠（日付あり）／休眠（接触記録なし）の各状態を検証する。
- **Rationale**: 憲章 IV（新規 Apex のテストクラス、LWC の各状態の Jest テスト、プレースホルダーテストの置き換え）。
  テストでは日付を `Date.today()` からの相対値で作るため、実行日に依存しない。
- **Alternatives considered**: 休眠部分だけのテスト。既存コードが未テストのままだと組織全体のカバレッジ 75% を
  満たせない可能性が高いため、既存メソッドの最小限のテストを加える。
