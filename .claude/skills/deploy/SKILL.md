---
name: deploy
description: dry-run デプロイで検証し、検証に成功した場合のみ force-app をデフォルト組織にデプロイする。ユーザーがデプロイを依頼したときに使う。
disable-model-invocation: true
---

1. `npm run deploy:check` を実行する。
2. 失敗した場合: Component Failures の表（ファイル、行、問題）を示し、各エラーとその修正方法をベトナム語で
   説明して、そこで停止する。デプロイはしない。ユーザーに頼まれない限りコードも編集しない。
   "Dependent class is invalid" の行は、別のクラスの失敗による副作用なので無視する。
3. 成功した場合: `sf project deploy start --source-dir force-app` を実行し、変更されたコンポーネントを報告する。
