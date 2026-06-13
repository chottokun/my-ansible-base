# servers-with-ansible

Ansibleを用いたサーバー構成管理リポジトリのテンプレートです。

## 概要

本リポジトリは、AnsibleとAIエージェントによる運用のための構成管理構造を提供します。
開発者のローカルテスト用インベントリをGit管理外として運用するための仕組み、およびAnsible Vaultを用いたシークレット管理方式を含んでいます。

## ディレクトリ構成

- `ansible.cfg`: プロジェクト固有のAnsible動作設定ファイル（Pipelining、ファクトキャッシュ設定等）
- `inventories/`: 各環境（production/staging）のインベントリおよび環境変数定義
- `roles/`: 再利用可能なタスクを格納するロールディレクトリ
- `playbooks/`: メインの実行用Playbook
- `reports/`: サーバーの構成状態および作業履歴を格納するディレクトリ（※レポート実体はGit管理除外）
- `requirements.yml`: 使用するAnsible Collectionの依存関係・バージョン定義

## クローン後の初期セットアップ

1. **Python仮想環境の同期**
   ```bash
   uv sync
   ```
2. **依存コレクションのインストール**
   ```bash
   uv run ansible-galaxy collection install -r requirements.yml -p ./collections
   ```
3. **ローカル検証用 Vault パスワードファイルの作成**
   同梱されているテンプレート用パスワードファイルから `.vault_pass` を作成します。
   ```bash
   cp .vault_pass.example .vault_pass
   ```
4. **ローカル検証用ホスト定義ファイルの作成**
   継続的な実機テストを行う場合、テンプレート（`hosts.yml`）をコピーして `hosts_local.yml` を作成し、接続先IPなどを記述します。
   ※ `hosts_local.yml` はGitの追跡から自動的に除外されます。
   ```bash
   cp inventories/production/hosts.yml inventories/production/hosts_local.yml
   # hosts_local.yml の接続情報を実環境に合わせて編集してください。
   ```

## 動作確認コマンド

- **接続テスト (ping)**:
  ```bash
  uv run ansible -i inventories/production/hosts_local.yml all -m ping
  ```
- **Playbookの実行 (Check Mode)**:
  ```bash
  uv run ansible-playbook -i inventories/production/hosts_local.yml site.yml --check
  ```
- **Playbookの実行 (本適用)**:
  ```bash
  uv run ansible-playbook -i inventories/production/hosts_local.yml site.yml
  ```

## 注意事項

- **本番環境でのインベントリ管理**:
  ローカル検証用の `hosts_local.yml` はGit管理外となりますが、実際の運用で用いるホスト情報（`hosts.yml`）は、セキュリティ要件に準拠した方法でGit等のバージョン管理下に含めて適切に管理してください。
- **機密情報の管理**:
  平文の `.vault_pass` はローカル開発環境での検証に限定して使用してください。実運用環境では、環境変数による動的なインジェクションや暗号化された `.vault_pass.gpg` を利用してください。

## 共同開発とCI/CD

- **GitHub/GitLab での共同管理**:
  暗号化された `vault.yml` は安全にコミット可能です。復号パスワードはリポジトリ外（共有パスワードマネージャーなど）で管理・共有します。
- **CI/CD連携**:
  GitHub Actions や GitLab CI などのパイプラインで自動適用を行う際は、プラットフォームの Secrets 機能を用いて環境変数 `ANSIBLE_VAULT_PASSWORD` にパスワードを注入することで、安全に自動実行を行えます。

詳細は [ansible_knowhow.md](ansible_knowhow.md) の「GitHub / GitLab によるチーム共同管理」を参照してください。

## 関連ドキュメント

- [AGENTS.md](AGENTS.md): AIエージェントおよび開発メンバー間でのセキュリティルールと運用指針。
- [ansible_knowhow.md](ansible_knowhow.md): 秘密情報の詳細な管理方法、接続情報分離、および作業ログの記録手順。

