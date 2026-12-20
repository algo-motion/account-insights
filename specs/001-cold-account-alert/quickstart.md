# Quickstart: 休眠取引先アラートの検証

**Feature**: [spec.md](./spec.md) | **Contract**: [contracts/getDormancyStatus.md](./contracts/getDormancyStatus.md)

実装後に、機能がエンドツーエンドで動くことを確認する手順。

## 前提条件

- Salesforce CLI と npm の依存関係がインストール済み（`npm install`）
- デフォルト組織 `lab-org` が認証済み（`.sf/config.json`）
- `accountInsights` コンポーネントが取引先レコードページに配置済み

## 1. ローカル検証

```bash
# Apex のコンパイル確認（組織は変更しない）
sf project deploy start --dry-run --metadata ApexClass

# 静的解析（新たな違反がないこと）
sf code-analyzer run --target force-app/main/default/classes --rule-selector "pmd:(Security,Performance,ErrorProne)"

# LWC の Jest テスト
npx sfdx-lwc-jest -- force-app/main/default/lwc/accountInsights
```

期待結果: dry-run 成功、新たな PMD 違反なし、Jest の全テストが成功。

## 2. 組織へのデプロイと Apex テスト

```bash
sf project deploy start --metadata ApexClass
sf project deploy start --metadata LightningComponentBundle:accountInsights
sf apex run test --class-names AccountInsightsServiceTest --code-coverage --result-format human --wait 10
```

期待結果: すべてのテストが成功し、組織全体のカバレッジが 75% 以上。

## 3. デモデータでの手動確認

```bash
npm run data:clean   # 既存のデモデータがある場合
npm run data:seed
```

デモデータでは、約 15% の取引先に活動がなく、それ以外の取引先には過去 90 日〜将来 30 日の活動がある。

| シナリオ                 | 手順                                                                         | 期待結果                                              | 対応                |
| ------------------------ | ---------------------------------------------------------------------------- | ----------------------------------------------------- | ------------------- |
| 接触記録なし             | 活動のないデモ取引先を開く                                                   | 「休眠取引先: 接触記録なし。基準: 30 日」が表示される | US2、FR-003         |
| 休眠（日付あり）         | 最後の完了 ToDo／過去の行動が 31 日以上前の取引先を開く                      | 最終接触日と経過日数付きの警告が表示される            | US1、FR-002、FR-004 |
| 接触あり                 | 30 日以内に完了 ToDo がある取引先を開く                                      | 警告が表示されない                                    | US1、FR-005         |
| メールのみ               | 取引先にメールを記録（5 日前の日付）し、他の活動を削除してページを再読み込み | 警告が表示されない                                    | US1 シナリオ 3      |
| 将来の予定のみ           | 将来日付の行動だけを持つ取引先を開く                                         | 「接触記録なし」が表示される                          | エッジケース        |
| ヘルススコアへの影響なし | 上記のいずれかでヘルススコアの表示を確認                                     | ヘルススコアとファクターが従来どおり表示される        | FR-009、Assumptions |

対象の取引先を探すには、コミットしない一時ファイル（例: `dormancy-check.apex`）に次の匿名 Apex を書いて実行し、
各デモ取引先の判定結果を出力する（1 取引先あたり SOQL 2 本のため、ガバナ制限内に収まるよう 40 件に絞る）。

```apex
for (Account a : [SELECT Id, Name FROM Account WHERE AccountNumber LIKE 'DEMO-%' LIMIT 40]) {
    System.debug(LoggingLevel.ERROR, a.Name + ': ' + JSON.serialize(AccountInsightsService.getDormancyStatus(a.Id)));
}
```

```bash
sf apex run --file dormancy-check.apex
```

## 4. アクセシビリティの確認

- スクリーンリーダー（または開発者ツールのアクセシビリティツリー）で、警告が「休眠取引先」と経過日数を含む文として
  読み上げられること（FR-006）。
- 警告アイコンに代替テキスト「警告」があること。
