# I/F 定義: getTimeline

**要件定義書**: [../spec.md](../spec.md) | **データ定義**: [../data-model.md](../data-model.md)

LWC `accountInsights` と Apex の間の I/F、および画面表示の定義。

## 1. Apex メソッド（IF-001）

```text
AccountInsightsController.getTimeline(Id accountId, List<String> types) : AccountTimelineDTO
  @AuraEnabled(cacheable=true)
```

| 項目         | 内容                                                                                                                                                                                       |
| ------------ | ------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------ |
| 入力         | `accountId`: 取引先の Id（LWC の `recordId`）。`types`: 表示する種類キーの一覧（`opportunity`、`case`、`email`、`meeting`、`contract`）                                                    |
| 出力         | `AccountTimelineDTO`（[data-model.md](../data-model.md) 2 章）                                                                                                                             |
| 権限         | 実行ユーザーの共有設定と項目レベルセキュリティを適用（`with sharing`、`WITH USER_MODE`）。オブジェクト、またはクエリが読み取る項目の参照権限がない種類は結果から除外する（エラーにしない） |
| 空の `types` | `items` が空、`hasMore = false` を返す                                                                                                                                                     |
| エラー       | 未知の種類キーなどの例外は `AuraHandledException` に変換して返す。スタックトレースは返さない                                                                                               |
| キャッシュ   | `cacheable=true`。新しいレコードを作成した直後は、ページを再読み込みするまで前回の結果が表示されることがある                                                                               |

### レスポンス例

```json
{
    "hasMore": false,
    "items": [
        {
            "type": "meeting",
            "recordId": "00UHF000001xyzAAA",
            "title": "Quarterly Business Review",
            "status": null,
            "itemDate": "2026-12-18",
            "itemDateTime": "2026-12-18T01:00:00.000Z"
        },
        {
            "type": "email",
            "recordId": "00THF000002abcAAA",
            "title": "Email",
            "status": null,
            "itemDate": "2026-12-15",
            "itemDateTime": null
        },
        {
            "type": "case",
            "recordId": "500HF000003defAAA",
            "title": "Invoice amount incorrect",
            "status": "新規",
            "itemDate": "2026-12-10",
            "itemDateTime": "2026-12-10T05:30:00.000Z"
        },
        {
            "type": "opportunity",
            "recordId": "006HF000004ghiAAA",
            "title": "Apex Energy JSC - Analytics",
            "status": "成立",
            "itemDate": "2026-11-30",
            "itemDateTime": null
        },
        {
            "type": "contract",
            "recordId": "800HF000005jklAAA",
            "title": "契約 00000101",
            "status": "ドラフト",
            "itemDate": "2026-09-01",
            "itemDateTime": null
        }
    ]
}
```

## 2. 画面表示の定義（取引先ヘルス概要カード）

表示位置: 休眠取引先アラートの下、「360° タイムライン」のプレースホルダーがあった場所（FR-013）。

### 2.1 構成

1. 見出し「360° タイムライン」
2. 種類の絞り込み: チェックボックス（横並び）「商談」「ケース」「メール」「会議」「契約」。初期状態はすべて選択（FR-011）
3. タイムライン（SLDS タイムライン）: 各項目に種類のアイコンとラベル、表示日付、件名（元レコードへのリンク）、状態

### 2.2 種類の表示

| 種類キー      | ラベル | アイコン               |
| ------------- | ------ | ---------------------- |
| `opportunity` | 商談   | `standard:opportunity` |
| `case`        | ケース | `standard:case`        |
| `email`       | メール | `standard:email`       |
| `meeting`     | 会議   | `standard:event`       |
| `contract`    | 契約   | `standard:contract`    |

### 2.3 状態ごとの表示

| wire の状態                 | 表示                                                                                                     | 要件           |
| --------------------------- | -------------------------------------------------------------------------------------------------------- | -------------- |
| 読み込み中                  | スピナー（代替テキスト「タイムラインを読み込み中」）。項目は表示しない                                   | 3.2            |
| エラー                      | エラーメッセージ（`error.body.message`、なければ汎用メッセージ）。ヘルススコア・休眠アラートは通常どおり | FR-010         |
| 全種類選択で 0 件           | 「表示できる履歴はありません」                                                                           | FR-009         |
| 絞り込み中で 0 件           | 「選択した種類の履歴はありません」                                                                       | 3.2            |
| 種類を 1 つも選択していない | 「選択した種類の履歴はありません」（Apex は呼ばない）                                                    | 3.2            |
| 項目あり                    | 新しい順の一覧                                                                                           | FR-003、FR-004 |
| `hasMore = true`            | 一覧の下に「さらに古い項目があります（最新 50 件を表示）」                                               | FR-006         |

- 件名は元レコードへのリンク（`<a href>`）。クリックでそのレコードページへ遷移する（FR-012）。
- 日付はユーザーのロケールで表示する（`lightning-formatted-date-time`）。ケースと会議は時刻も表示する。
- 状態が null の項目は状態を表示しない。
- 種類はアイコンの代替テキストとラベルの文字で示し、色に頼らない（NFR-006）。
