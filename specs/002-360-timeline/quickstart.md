# 検証手順書: 360° タイムライン

**要件定義書**: [spec.md](./spec.md) | **I/F 定義**: [contracts/getTimeline.md](./contracts/getTimeline.md)

実装後に、機能がエンドツーエンドで動くことを確認する手順。

## 1. 前提条件

- Salesforce CLI と npm の依存関係がインストール済み（`npm install`）
- デフォルト組織 `lab-org` が認証済み（`.sf/config.json`）
- `accountInsights` コンポーネントが取引先レコードページに配置済み

## 2. ローカル検証

```bash
sf project deploy start --dry-run --source-dir force-app
sf code-analyzer run --target force-app/main/default/classes --rule-selector "pmd:(Security,Performance,ErrorProne)"
npx sfdx-lwc-jest -- force-app/main/default/lwc/accountInsights
```

期待結果: dry-run 成功、新たな PMD 違反なし、Jest の全テストが成功。

## 3. デプロイと Apex テスト

```bash
sf project deploy start --source-dir force-app
sf apex run test --class-names AccountInsightsServiceTest --class-names AccountInsightsTimelineTest --code-coverage --result-format human --wait 10
```

期待結果: すべてのテストが成功し、組織全体のカバレッジが 75% 以上（WBS の単体テストの完了条件は 80% 以上）。

## 4. デモデータの再作成

メール（`TaskSubtype = 'Email'`）と契約を含むデモデータにするため、更新したスクリプトで作り直す（[research.md](./research.md) R9）。

```bash
npm run data:clean
npm run data:seed
```

期待結果: seed のログに契約の件数が出力される。

## 5. 画面での確認

| シナリオ               | 手順                                                                         | 期待結果                                                           | 対応                |
| ---------------------- | ---------------------------------------------------------------------------- | ------------------------------------------------------------------ | ------------------- |
| 5 種類の混在表示       | 商談・ケース・メール・会議・契約を持つデモ取引先を開く                       | 5 種類が新しい順に並び、各項目に種類・日付・件名・状態が表示される | US1、FR-001〜FR-004 |
| 将来の項目を表示しない | 完了予定日が未来の商談、開始日が未来の契約を持つ取引先を開く                 | それらの項目は表示されない                                         | FR-007              |
| 表示期間               | 366 日以上前の項目を持つ取引先を開く                                         | その項目は表示されない                                             | FR-005              |
| 履歴なし               | 活動・商談・ケース・契約のない取引先を開く                                   | 「表示できる履歴はありません」                                     | FR-009              |
| 表示上限               | 対象レコードが 51 件以上ある取引先を開く（なければ匿名 Apex のテストで代替） | 50 件と「さらに古い項目があります」                                | FR-006              |
| 絞り込み               | 「ケース」と「メール」だけを選ぶ                                             | ケースとメールだけが表示される。すべて選び直すと 5 種類に戻る      | US2、FR-011         |
| 元レコードを開く       | ケースの件名をクリック                                                       | そのケースのレコードページが開く                                   | US3、FR-012         |
| 既存表示への影響なし   | 上記のいずれかでヘルススコアと休眠アラートを確認                             | 従来どおり表示される                                               | FR-010、NFR-001     |

対象の取引先を探すには、コミットしない一時ファイル（例: `timeline-check.apex`）で次の匿名 Apex を実行する
（1 取引先あたり SOQL 5 本のため、ガバナ制限内に収まるよう 15 件に絞る）。

```apex
List<String> allTypes = new List<String>{ 'opportunity', 'case', 'email', 'meeting', 'contract' };
for (Account a : [SELECT Id, Name FROM Account WHERE AccountNumber LIKE 'DEMO-%' LIMIT 15]) {
    AccountTimelineDTO t = AccountInsightsService.getTimeline(a.Id, allTypes);
    System.debug(LoggingLevel.ERROR, a.Name + ': ' + t.items.size() + ' items, hasMore=' + t.hasMore);
}
```

## 6. アクセシビリティの確認

- 各項目の種類が、アイコンの代替テキストとラベルの文字で読み上げられること（NFR-006）。
- 件名のリンクと絞り込みのチェックボックスが、キーボードだけで操作できること。
