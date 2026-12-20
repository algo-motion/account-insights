# Contract: getDormancyStatus

**Feature**: [../spec.md](../spec.md) | **Data model**: [../data-model.md](../data-model.md)

LWC `accountInsights` と Apex の間の契約、および画面表示の契約。

## Apex メソッド

```text
AccountInsightsController.getDormancyStatus(Id accountId) : AccountDormancyDTO
  @AuraEnabled(cacheable=true)
```

| 項目       | 内容                                                                                                     |
| ---------- | -------------------------------------------------------------------------------------------------------- |
| 入力       | `accountId`: 取引先の Id（LWC の `recordId`）                                                            |
| 出力       | `AccountDormancyDTO`（[data-model.md](../data-model.md) を参照）                                         |
| 権限       | 実行ユーザーの共有設定と項目レベルセキュリティを適用（`with sharing`、`WITH USER_MODE`）                 |
| エラー     | Service／Selector の例外は `AuraHandledException` に変換して返す。スタックトレースは返さない             |
| キャッシュ | `cacheable=true`。新しい活動を記録した直後は、ページを再読み込みするまで前回の結果が表示されることがある |

### レスポンス例

休眠（接触記録あり）:

```json
{
    "isDormant": true,
    "hasContact": true,
    "lastContactDate": "2026-11-05",
    "daysSinceLastContact": 45,
    "thresholdDays": 30
}
```

休眠（接触記録なし）:

```json
{
    "isDormant": true,
    "hasContact": false,
    "lastContactDate": null,
    "daysSinceLastContact": null,
    "thresholdDays": 30
}
```

接触あり（休眠でない）:

```json
{
    "isDormant": false,
    "hasContact": true,
    "lastContactDate": "2026-12-10",
    "daysSinceLastContact": 10,
    "thresholdDays": 30
}
```

## 画面表示の契約（取引先ヘルス概要カード）

表示位置: ヘルススコアのセクションの下、休眠取引先アラートのプレースホルダーがあった場所（FR-010）。

| wire の状態                              | 表示                                                                                                                |
| ---------------------------------------- | ------------------------------------------------------------------------------------------------------------------- |
| 読み込み中                               | 何も表示しない                                                                                                      |
| エラー                                   | エラーメッセージ（`error.body.message`、なければ汎用メッセージ）                                                    |
| `isDormant = false`                      | 何も表示しない                                                                                                      |
| `isDormant = true`、`hasContact = true`  | 警告: 「休眠取引先: 最終接触日 {lastContactDate}（{daysSinceLastContact} 日間接触なし）。基準: {thresholdDays} 日」 |
| `isDormant = true`、`hasContact = false` | 警告: 「休眠取引先: 接触記録なし。基準: {thresholdDays} 日」                                                        |

- 警告は SLDS の警告スタイル、`role="status"`、`utility:warning` アイコン（代替テキスト「警告」）で表示する。
  色だけに頼らず、文言で状態を伝える（FR-006）。
- 日付はユーザーのロケールで表示する（`lightning-formatted-date-time`）。
- 文言は日本語（憲章 V）。
