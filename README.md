# Salesforce DX プロジェクト

Salesforce DX は、ソース駆動開発、チームコラボレーション、継続的インテグレーションを Salesforce Platform にもたらす開発手法です。Web ブラウザで組織を直接操作する代わりに、ローカルの DX プロジェクトでメタデータをソースファイルとして扱い、バージョン管理で変更を追跡し、自動化されたプロセスでデプロイします。

このプロジェクトテンプレートには、ソース管理、スクラッチ組織、Salesforce CLI を使って Salesforce アプリケーションを構築するために必要なツールと構成が含まれています。

## 前提条件

始める前に、次のものを用意してください。

- **Salesforce CLI** - [developer.salesforce.com/tools/salesforcecli](https://developer.salesforce.com/tools/salesforcecli) からダウンロードします。詳細は [Install Salesforce CLI](https://developer.salesforce.com/docs/atlas.en-us.sfdx_setup.meta/sfdx_setup/sfdx_setup_install_cli.htm) を参照してください。
- **VS Code と Salesforce Extension Pack** - 詳細は [Installation Instructions](https://developer.salesforce.com/docs/platform/sfvscode-extensions/guide/install.html) を参照してください。Agentforce Vibes 拡張機能も含まれます。
- **開発用の組織** - 無料の Developer Edition 組織に[こちら](https://developer.salesforce.com/signup)からサインアップします。
- **Dev Hub の有効化**（任意。スクラッチ組織の作成に必要）- 開発用組織の [設定] > [Dev Hub] で Dev Hub を有効にできます。[Provide Developers Access to Salesforce DX Tools](https://developer.salesforce.com/docs/atlas.en-us.sfdx_dev.meta/sfdx_dev/sfdx_setup_dx_tools.htm) を参照してください。

## プロジェクト構成

DX プロジェクトは次の構成になっています。

- **`force-app/main/default/`** - メタデータのソースファイルを置くデフォルトのパッケージディレクトリです。`sfdx-project.json` ファイルで追加のパッケージディレクトリを設定できます。
- **`config/`** - スクラッチ組織の定義とプロジェクトの設定
- **`scripts/`** - よく使う作業を自動化するスクリプト
- **`sfdx-project.json`** - パッケージディレクトリ、名前空間、API バージョンなど、プロジェクトレベルの設定を定義するプロジェクトマニフェスト

[Salesforce DX Project Configuration](https://developer.salesforce.com/docs/atlas.en-us.sfdx_dev.meta/sfdx_dev/sfdx_dev_ws_config.htm) を参照してください。

## はじめに

開発を始めるには、[Get Started with Salesforce DX](https://developer.salesforce.com/docs/atlas.en-us.sfdx_dev.meta/sfdx_dev/sfdx_dev_get_started_dx.htm) ガイドを参照してください。スクラッチ組織の作成から、簡単な Apex クラスや LWC の作成、Sandbox へのデプロイまで、最初のプロジェクトを順を追って説明しています。

## よく使う Salesforce CLI コマンド

最もよく使う CLI コマンドは次のとおりです。

- `sf org login web`: 組織を認証する
- `sf org open`: ブラウザで組織を開く
- `sf org create scratch`: スクラッチ組織を作成する
- `sf project deploy start`: メタデータを組織にデプロイする
- `sf project retrieve start`: 組織からメタデータを取得する
- `sf template generate <artifact>`: Apex クラスやトリガー、LWC コンポーネント、Lightning アプリなどの新しいコンポーネントのひな形を作成する
- `sf apex <command>`: Apex テストの実行、匿名 Apex ブロックの実行、ログの表示
- `sf data <command>`: テストデータを操作する
- `sf alias <command>`: 組織のエイリアスを管理する
- `sf config <command>`: CLI の設定を行う

## Agentforce Vibes で Lightning アプリを構築する

アイデアを、Lightning Experience で CRM のワークフローを直接拡張するカスタム Lightning アプリに変えましょう。Agentforce Vibes との自然な会話を通じて、カスタムオブジェクトや項目、複雑なビジネスロジック、動的な UI コンポーネントを実装できます。[Build a Lightning App Using Agentforce Vibes](https://developer.salesforce.com/docs/platform/einstein-for-devs/guide/lexapp-overview.html) を参照してください。

## その他のリソース

- [Agentforce Vibes Developer Guide](https://developer.salesforce.com/docs/platform/einstein-for-devs/guide/einstein-overview.html)
- [Salesforce CLI Installation Guide](https://developer.salesforce.com/docs/atlas.en-us.sfdx_setup.meta/sfdx_setup/sfdx_setup_intro.htm)
- [Salesforce DX Developer Guide](https://developer.salesforce.com/docs/atlas.en-us.sfdx_dev.meta/sfdx_dev/)
- [Salesforce CLI Command Reference](https://developer.salesforce.com/docs/atlas.en-us.sfdx_cli_reference.meta/sfdx_cli_reference/)
- [Salesforce CLI Plugin Development Guide](https://developer.salesforce.com/docs/platform/salesforce-cli-plugin/guide/conceptual-overview.html)
- [Salesforce VS Code Extensions Documentation](https://developer.salesforce.com/tools/vscode/)
