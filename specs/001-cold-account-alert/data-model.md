# Data Model: 休眠取引先アラート（Cold Account Alert）

**Feature**: [spec.md](./spec.md) | **Research**: [research.md](./research.md) | **Date**: 2026-12-20

新しいオブジェクトや項目は作成しない。判定結果は保存せず、表示のたびに算出する（spec Assumptions）。

## 既存の Salesforce オブジェクト（読み取りのみ）

### Account（取引先）

| 項目 | 用途                                           |
| ---- | ---------------------------------------------- |
| `Id` | 判定対象のキー。LWC の `recordId` から渡される |

### Task（ToDo、記録されたメールを含む）

| 項目           | 用途                                                                   |
| -------------- | ---------------------------------------------------------------------- |
| `AccountId`    | 取引先との紐づけ（取引先・その取引先責任者・商談に紐づく ToDo を含む） |
| `IsClosed`     | 完了済みの ToDo のみを接触とみなす                                     |
| `ActivityDate` | 接触日。`null` と将来日付は除外する                                    |

### Event（行動）

| 項目           | 用途                                 |
| -------------- | ------------------------------------ |
| `AccountId`    | 取引先との紐づけ                     |
| `ActivityDate` | 接触日（開始日）。将来日付は除外する |

## AccountDormancyDTO（新規、LWC との契約）

休眠判定（spec の Key Entities「休眠判定（Cold Status）」）を表す DTO。すべてのプロパティは `@AuraEnabled`。

| プロパティ             | 型      | null                             | 説明                                   |
| ---------------------- | ------- | -------------------------------- | -------------------------------------- |
| `isDormant`            | Boolean | 不可                             | 休眠かどうか                           |
| `hasContact`           | Boolean | 不可                             | 参照できる接触記録が 1 件以上あるか    |
| `lastContactDate`      | Date    | `hasContact = false` のとき null | 最終接触日                             |
| `daysSinceLastContact` | Integer | `hasContact = false` のとき null | 最終接触日から今日までの日数（0 以上） |
| `thresholdDays`        | Integer | 不可                             | 判定に使ったしきい値（30）             |

### 検証ルール（spec の要件との対応）

- `lastContactDate` は、完了済みかつ日付ありの ToDo と、今日以前の行動のうち最も新しい日付（FR-001）。
- `isDormant = !hasContact || daysSinceLastContact > thresholdDays`（FR-002、FR-003）。ちょうど `thresholdDays` 日は休眠ではない。
- `daysSinceLastContact >= 0`（将来日付はクエリで除外済み）。
- 閲覧ユーザーが参照できる活動のみで算出する（FR-008）。

### 状態

保存される状態はなく、算出結果は次の 3 通り。

| 状態                   | `hasContact` | `isDormant` | UI                                             |
| ---------------------- | ------------ | ----------- | ---------------------------------------------- |
| 接触あり（休眠でない） | true         | false       | アラートなし（FR-005）                         |
| 休眠（接触記録あり）   | true         | true        | 最終接触日・経過日数・しきい値を表示（FR-004） |
| 休眠（接触記録なし）   | false        | true        | 「接触記録なし」を表示（FR-003）               |

## しきい値

| 名前                     | 場所                                                                     | 値  |
| ------------------------ | ------------------------------------------------------------------------ | --- |
| `DORMANT_THRESHOLD_DAYS` | `AccountInsightsService`（`private static final Integer`、ApexDoc 付き） | 30  |
