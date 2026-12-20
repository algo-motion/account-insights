# データ定義: 360° タイムライン

**要件定義書**: [spec.md](./spec.md) | **方式検討書**: [research.md](./research.md) | **作成日**: 2026-12-20

新しいオブジェクト・項目は作成しない。タイムラインは保存せず、表示のたびに元のレコードから組み立てる（要件定義書 7.2）。

## 1. 参照する既存オブジェクト

すべて `AccountId = :accountId` で絞り込み、`WITH USER_MODE` で読み取る。表示期間は `periodStart`（今日 − 365 日）〜今日（[research.md](./research.md) R2）。

| オブジェクト | 種類キー      | 絞り込み条件                                                                       | 表示日付             | 時刻            | 件名                                                            | 状態                 |
| ------------ | ------------- | ---------------------------------------------------------------------------------- | -------------------- | --------------- | --------------------------------------------------------------- | -------------------- |
| Opportunity  | `opportunity` | `CloseDate >= :periodStart AND CloseDate <= TODAY`                                 | `CloseDate`          | -               | `Name`                                                          | `toLabel(StageName)` |
| Case         | `case`        | `CreatedDate >= :periodStartDateTime`（今日以前は自明）                            | `CreatedDate` の日付 | `CreatedDate`   | `Subject`                                                       | `toLabel(Status)`    |
| Task         | `email`       | `TaskSubtype = 'Email' AND ActivityDate >= :periodStart AND ActivityDate <= TODAY` | `ActivityDate`       | -               | `Subject`                                                       | -                    |
| Event        | `meeting`     | `IsChild = FALSE AND ActivityDate >= :periodStart AND ActivityDate <= TODAY`       | `ActivityDate`       | `StartDateTime` | `Subject`                                                       | -                    |
| Contract     | `contract`    | `StartDate >= :periodStart AND StartDate <= TODAY`                                 | `StartDate`          | -               | 「契約 」+ `ContractNumber`（[research.md](./research.md) R10） | `toLabel(Status)`    |

各クエリは `ORDER BY 表示日付 DESC LIMIT :limitPerType`（`TIMELINE_MAX_ITEMS + 1` = 51）。

## 2. AccountTimelineDTO（新規、LWC との契約）

タイムライン全体を表す DTO。すべてのプロパティは `@AuraEnabled`。

| プロパティ | 型                              | null                     | 説明                                                           |
| ---------- | ------------------------------- | ------------------------ | -------------------------------------------------------------- |
| `items`    | `List<AccountTimelineDTO.Item>` | 不可（0 件なら空リスト） | 表示する項目。並び順は 4 章。最大 `TIMELINE_MAX_ITEMS`（50）件 |
| `hasMore`  | Boolean                         | 不可                     | 表示期間内に、上限を超える項目がある場合 true                  |

### 2.1 AccountTimelineDTO.Item（タイムライン項目）

| プロパティ     | 型       | null | 説明                                                                        |
| -------------- | -------- | ---- | --------------------------------------------------------------------------- |
| `type`         | String   | 不可 | 種類キー: `opportunity`、`case`、`email`、`meeting`、`contract` のいずれか  |
| `recordId`     | Id       | 不可 | 元のレコードの Id（FR-012 の遷移先）                                        |
| `title`        | String   | 不可 | 件名・名前。空の場合は「（件名なし）」。契約は常に「契約 {ContractNumber}」 |
| `status`       | String   | 可   | 状態の表示ラベル。メール・会議は null                                       |
| `itemDate`     | Date     | 不可 | 表示日付（periodStart 以上、今日以下）                                      |
| `itemDateTime` | Datetime | 可   | 時刻を持つ種類（ケース、会議）のみ設定。並び順の第 2 キー                   |

## 3. 検証ルール（要件との対応）

- `itemDate` は `periodStart`（今日 − 365 日）以上、今日以下（FR-005、FR-007、3.2 の境界条件）。
- `items.size() <= 50`。種類ごとに 51 件まで取得し、結合後に 50 件を超えたら `hasMore = true`（FR-006）。
- `type` は上記 5 種類のキーのいずれか。Apex メソッドに渡す `types` に未知のキーがあれば `IllegalArgumentException`（[research.md](./research.md) R5）。
- 閲覧ユーザーが参照できないオブジェクト、またはクエリが読み取る項目を 1 つでも参照できない種類は結果に含めない（FR-008、R6）。

## 4. 並び順

1. `itemDate` の降順
2. 同じ日付では、`itemDateTime` を持つ項目を `itemDateTime` の降順で先に
3. `itemDateTime` のない項目は種類の順: `opportunity` → `case` → `email` → `meeting` → `contract`
4. 最後に `title` の昇順

## 5. 定数

| 名前                   | 場所                                                                     | 値  |
| ---------------------- | ------------------------------------------------------------------------ | --- |
| `TIMELINE_PERIOD_DAYS` | `AccountInsightsService`（`private static final Integer`、ApexDoc 付き） | 365 |
| `TIMELINE_MAX_ITEMS`   | `AccountInsightsService`（`private static final Integer`、ApexDoc 付き） | 50  |

## 6. ER 図

```mermaid
erDiagram
    ACCOUNT ||--o{ OPPORTUNITY : "AccountId"
    ACCOUNT ||--o{ CASE : "AccountId"
    ACCOUNT ||--o{ TASK : "AccountId（TaskSubtype = Email）"
    ACCOUNT ||--o{ EVENT : "AccountId"
    ACCOUNT ||--o{ CONTRACT : "AccountId"
```
