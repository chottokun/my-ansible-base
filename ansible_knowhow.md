# Ansible & Antigravity サーバー管理開始ガイド

本書は、Ansible と AI エージェント（Antigravity）を組み合わせて、安全・堅牢・冪等なインフラ管理を始めるための開発ノウハウとベストプラクティスをまとめたものです。

---

## 1. 推奨されるプロジェクトディレクトリ構成

Ansibleのモジュール性、再利用性、環境間の疎結合を担保するため、以下の標準的なレイアウトに従ってプロジェクトを構成します。

```text
servers-with-ansible/
├── ansible.cfg              # プロジェクト単位のAnsible設定
├── inventories/             # 環境別のインベントリ構成
│   ├── production/
│   │   ├── hosts.yml        # 本番サーバーのホスト定義
│   │   └── group_vars/      # 本番環境固有の変数・暗号化データ
│   │       └── all/
│   │           ├── vars.yml
│   │           └── vault.yml
│   └── staging/
│       ├── hosts.yml        # 検証サーバー（localhost等）のホスト定義
│       └── group_vars/      # 検証環境固有の変数
│           └── all/
│               ├── vars.yml
│               └── vault.yml
├── playbooks/               # Playbookのメインエントリーポイント（site.yml等）
├── roles/                   # 再利用可能な処理のまとまり（ロール）
│   └── common/
│       ├── tasks/           # メインの実行タスク
│       └── templates/       # Jinja2 テンプレートファイル
└── reports/                 # サーバー状態調査レポート（※Git管理除外）
    └── template.md          # レポートのテンプレート（Git管理対象）
```

---

## 2. 始める前の前提条件

1. **Python / 仮想環境の準備**
   本リポジトリでは `uv` をパッケージ・仮想環境マネージャとして推奨しています。すべての Ansible コマンドは仮想環境内のバイナリを使用するか、`uv run` を経由して実行します。
   ```bash
   uv sync
   ```
2. **接続情報の分離とローカル検証用インベントリの運用**
   - ホスト名や接続ポートはインベントリ（`inventories/<env>/hosts.yml`）に定義し、パスワードや秘密鍵パスなどの機密情報は絶対に直接記述しないでください。
   - **継続テスト用のローカル設定（Git除外）**:
     本リポジトリでは、各開発者が固有の接続先ホスト（例: Raspberry Pi）に対する接続・適用テストを継続して行えるよう、実機データを格納する `hosts_local.yml` の使用をサポートしています。
     `inventories/<env>/hosts_local.yml` ファイルは `.gitignore` に登録されているため、Git管理外で自由に変更可能です。テスト実行時は以下のコマンドのように明示的に指定して実行します。
     ```bash
     uv run ansible-playbook -i inventories/production/hosts_local.yml site.yml
     ```
   - **【重要】本番環境の運用における注意**:
     実際の運用サーバー情報や本格運用時におけるインベントリ情報（`hosts.yml`）は、セキュリティ要件に準拠した方法で安全にGit等の構成管理に含めて管理してください。本リポジトリに用意されているデフォルトの `hosts.yml` はテンプレート（プレースホルダー）です。

---

## 3. 秘密情報の管理（Ansible Vault と公開リポジトリ設計）

本リポジトリは**公開（Public）リポジトリ**を想定しています。秘密情報の漏洩を防ぐため、以下の運用ルールを徹底します。

### 暗号化変数のプレフィックスルール
- Vaultで暗号化する変数には、必ず頭に `vault_` を付けます（例: `vault_ansible_ssh_pass`）。
- 標準の変数ファイル（`vars.yml` など）側でマッピングを定義します。
  ```yaml
  ansible_ssh_pass: "{{ vault_ansible_ssh_pass | default(omit) }}"
  ```
  これによって「どの変数が暗号化されているか」が一目で分かります。

### 初期クローン時のセットアップ手順
1. 本リポジトリの初期クローン直後は、暗号化変数ファイル `vault.yml` はデフォルトパスワード `template_password` で暗号化されています。
2. 開発者はローカルテストを開始するために、同梱されている `.vault_pass.example` をコピーして `.vault_pass` を作成します。
   ```bash
   cp .vault_pass.example .vault_pass
   ```
   これで、すぐにプレイブックの実行や `ansible-vault` での編集ができるようになります。

### ローカルでのパスワード上書き運用
1. 公開リポジトリには、ダミーの値を暗号化したプレースホルダーとなる `vault.yml` をコミットしておきます。
2. 個々の開発者は、ローカルで以下のコマンドを使用して `vault.yml` を編集し、実際の環境に合わせたパスワードに上書きします（この変更はGitにコミットしません）。
   ```bash
   # vault.ymlの編集
   uv run ansible-vault edit inventories/production/group_vars/all/vault.yml
   ```
   *※部分暗号化された変数を新規作成・更新する場合は、新しいパスワード（`.vault_pass`に記載したもの）を用いて `ansible-vault encrypt_string` コマンドで生成し、貼り替えてください。*
3. パスワードの復号に必要な `.vault_pass`（または `.tmp_vault_pass`）は、**絶対にGitにコミットしないでください**（`.gitignore` に明記されています）。
4. **【重要】平文パスワードファイルの運用方針**:
   - 平文の `.vault_pass` は、開発者のローカル環境における一時的な動作確認（テスト）用途にのみ限定して使用してください。
   - 本格運用（本番環境のデプロイやCI/CD連携など）においては、平文の `.vault_pass` は一切利用せず、環境変数 `ANSIBLE_VAULT_PASSWORD` による動的インジェクションや、GPGで暗号化された `.vault_pass.gpg` を利用した運用を徹底します。

### Vault ID による複数環境の鍵管理
ステージング環境と本番環境で暗号キーを分けたい場合、`--vault-id` オプションを使用してキーを個別にマッピングして実行します。

- 実行コマンドの例:
  ```bash
  # stagingとproductionで別個のパスワードクライアントを使用する場合
  uv run ansible-playbook -i inventories/production/hosts.yml site.yml \
    --vault-id production@.vault_pass_client.sh
  ```

#### スクリプト方式における `--vault-id` 引数の自動受け渡し仕様
Ansibleは、`vault_password_file` に指定された実行可能スクリプトに対して、自動的に `--vault-id=<id>` という形式の第1引数を渡して実行します。これを利用して、引数（呼び出し元のID）に応じた複数の暗号キーを1つのスクリプト内で動的に切り替えてロードさせることが可能です。

- **引数判定を行うスクリプトの応用例**:
  ```bash
  #!/bin/bash
  # 第1引数から vault-id の値を切り出す (--vault-id=production など)
  VAULT_ID=$(echo "$1" | cut -d'=' -f2)

  if [ "$VAULT_ID" = "production" ]; then
      # 本番環境向けのパスワード取得ロジック (例: 環境変数や専用シークレットから)
      echo "$PROD_VAULT_PASSWORD"
  elif [ "$VAULT_ID" = "staging" ]; then
      # ステージング環境向けのパスワード取得ロジック
      echo "$STAGE_VAULT_PASSWORD"
  else
      # デフォルトまたはフォールバック
      echo "$ANSIBLE_VAULT_PASSWORD"
  fi
  ```
これにより、複数の環境に対する復号キーの解決を1つのスクリプトに集約し、環境に応じたアクセス制御を設定できます。

---

### 変数配置構造のベストプラクティス（group_vars分離の優位性）

Ansible公式ドキュメント（[Keep vaulted variables safely visible](https://docs.ansible.com/ansible/latest/tips_tricks/ansible_tips_tricks.html#keep-vaulted-variables-safely-visible)）に基づき、本リポジトリではPlaybookやロール内へ暗号化ブロックを直接埋め込むのではなく、`group_vars/<group>/` 配下での **「vars.yml (平文定義・マッピング)」と「vault.yml (暗号化変数)」の2ファイル分離構造** を採用しています。

Playbook直接埋め込み方式と比較した際の優位性は以下の通りです。

1. **検索性（可読性）の向上**
   - すべての変数名が `vars.yml` に平文で列挙されているため、プロジェクト内の変数を `grep` などの文字列検索で容易に発見できます。
2. **Playbookの健全性の維持**
   - Playbookやロールのファイル内に長大な暗号化ブロック（16進数の羅列）が混入しないため、インフラのコードロジック自体の見通しが極めて良くなります。
3. **PR差分のノイズ削減**
   - 暗号化された値の変更は `vault.yml` のみに閉じ、Playbookや変数名マッピングの変更は `vars.yml` やPlaybookファイル側でプレーンテキストとして確認できるため、Pull Request (PR) でのコードレビュー時の視認性が飛躍的に向上します。
4. **環境分離とローテーションの容易さ**
   - `inventories/<env>/` ディレクトリ配下にそれぞれの `vault.yml` を配置できるため、環境ごとの鍵切り替えが自然に行えます。また、値の変更時にPlaybook自体を修正・再コミットする必要がありません。

---

### GitHub / GitLab によるチーム共同管理

本リポジトリを用いてGitでチーム共同管理・開発を行う場合、秘密情報を保護しつつ円滑にコラボレーションするために以下のルールを適用します。

#### 1. リポジトリへのコミット対象ファイル
秘密情報の漏洩を防ぎつつ、構成管理の履歴を残すための選別基準です。

- **Git管理対象（コミットする）**:
  - `vault.yml`: 暗号化済みの変数ファイル（値は `!vault |` で暗号化されているため安全）
  - `vars.yml`: 平文変数および `vault_` 変数のマッピング定義
  - `.vault_pass_client.sh`: パスワード取得用の動的ローダースクリプト本体
  - `ansible.cfg`: プロジェクト共通のAnsible設定
  - `.agents/`: エージェント用のカスタムスキルや設定
  - `AGENTS.md`: エージェント協調・運用ルールドキュメント
- **Git管理外（絶対にコミットしない）**:
  - `.vault_pass`: 平文のパスワードファイル（ローカル検証用）
  - `.vault_pass.gpg`: GPG暗号化されたパスワードファイル
  - `hosts_local.yml`: 開発者個人のローカル実機接続環境のホスト情報
  - `reports/*`（テンプレートファイルを除く）: 実際のサーバー調査結果や作業履歴の報告書

#### 2. チームメンバー間でのVaultパスワードの安全な共有
Vaultの復号用パスワード（共通鍵）は、チャットツール等での平文送信を避け、以下の安全な経路を用いて共有します。
- **共有パスワードマネージャー (1Password, Bitwarden 等)**:
  - チーム共有のセキュアなVault（保管庫）に復号パスワードを格納します。
  - 開発者は CLI（`op` コマンド等）を介して `.vault_pass_client.sh` 内でパスワードを動的に取得するようカスタマイズできます。
- **環境変数の利用**:
  - 各自の端末の環境変数 `ANSIBLE_VAULT_PASSWORD` にロードさせて利用します（ディスクへの平文保存を防ぐ）。

#### 3. CI/CDパイプラインとの連携
自動適用を行うCI/CDでは、プラットフォームが提供する秘匿値の注入機能を利用します。本リポジトリの `.vault_pass_client.sh` は環境変数を最優先で読み込むため、CI/CD側のスクリプトを変更することなくそのまま動作します。

- **GitHub Actions での運用例**:
  GitHubの Environment Secrets などに本番/検証用のVaultパスワードを登録し、ワークフローで環境変数にマッピングして実行します。
  ```yaml
  jobs:
    deploy:
      runs-on: ubuntu-latest
      environment: production
      steps:
        - uses: actions/checkout@v4
        - name: Run Playbook
          run: uv run ansible-playbook -i inventories/production/hosts.yml site.yml
          env:
            ANSIBLE_VAULT_PASSWORD: ${{ secrets.ANSIBLE_VAULT_PASSWORD }}
  ```
- **GitLab CI での運用例**:
  GitLab CI/CDの Protected Variables を用い、環境スコープを絞って適用します。
  ```yaml
  deploy:
    stage: deploy
    script:
      - uv run ansible-playbook -i inventories/production/hosts.yml site.yml
    variables:
      ANSIBLE_VAULT_PASSWORD: $ANSIBLE_VAULT_PASSWORD
    only:
      - main
  ```

#### 4. Pull Request (PR) / Merge Request (MR) でのレビュー運用
暗号化された `vault.yml` は差分が16進数の羅列になり、人間にはレビューできません。そのため、以下のレビュー規律を設けます。
- **変更の可視化**: 機密変数の追加・変更を含むPRを作成する際は、PRの本文（テンプレート等）に「どの変数を、何の目的で追加・変更したか」をテキストで明記させます（例: `[ ] 変更対象: vault_db_password, 理由: 本番DBパスワードのローテーション`）。
- **`vars.yml` の変更レビュー**: `vars.yml` に新規マッピングが正しく追加されているか、命名規則（`vault_` プレフィックス）が守られているかを差分からレビューします。

#### 5. Vault パスワードの定期的なローテーション（rekey）
漏洩リスクの軽減やメンバーの離脱に対応するため、定期的にVaultパスワードのローテーションを実行します。

```bash
# 1. すべての環境の vault.yml の復号パスワードを一括変更 (プロンプトで新旧パスワードを入力)
find inventories/ -name "vault.yml" -exec uv run ansible-vault rekey {} +

# 2. 暗号化データブロックが更新された vault.yml をコミットしてプッシュ
git add inventories/*/group_vars/*/vault.yml
git commit -m "chore: vaultパスワードの定期ローテーション (YYYY-MM-DD)"
git push origin main

# 3. 共同メンバーへ新しいパスワードを共有（パスワードマネージャーの値を更新）
# 4. GitHub/GitLab上の CI/CD 連携用 Secret (ANSIBLE_VAULT_PASSWORD) の値を最新に更新
```
*※ローテーションとCI/CDのSecret更新は同時に行う必要があります。更新の不整合があるとCI/CDパイプラインが失敗します。*

---

### スケールアップ時の外部シークレットマネージャーへの移行

プロジェクトの規模拡大やセキュリティ要件の高度化に伴い、Ansible Vaultによる静的な共通鍵管理が限界に達した場合、以下の外部シークレットマネージャーへのスケールアップを検討します。

- **HashiCorp Vault / AWS Secrets Manager / Google Cloud Secret Manager**:
  - **移行の目安**: 「誰がどのパスワードを復号したか」の完全な監査ログ（監査証跡）が必要になった場合、あるいはロールベースのアクセス制御（RBAC）や短寿命の動的シークレット生成が必要になった場合。
  - **連携方法**: Ansibleの組み込みルックアッププラグイン（例: `amazon.aws.aws_secret` や `community.hashiCorp.vault`）を使用することで、Playbook内の変数を動的に外部マネージャーから取得する構造へスムーズに移行できます。

---

## 4. エージェント（Antigravity）との協調ルール

AIエージェントとペアプログラミングでインフラを管理する場合、以下の規律を守ることで事故を防ぎます。

1. **変更計画の承認 (Planning Mode)**
   - 大きな設定追加や構成変更を行う前に、エージェントは必ず `implementation_plan.md` を作成して設計方針を提示します。
   - 人間がその計画を承認（Approve）した後にのみ、エージェントはコード編集や実行に移ります。
2. **冪等性（Idempotency）の担保**
   - ロールやタスクを作成する際は、何度実行しても同じ状態になるように設計します。
   - `shell` や `command` モジュールは極力避け、Ansible 組み込みの `builtin` モジュール（`file`, `template`, `apt`, `systemd` など）を使用してください。
3. **ログ流出防止 (`no_log: true`)**
   - パスワードなどの機密データを扱うモジュール（`user` 作成や `template` による設定出力など）を実行するタスクでは、コンソールログや実行履歴に値が出力されないよう、必ず `no_log: true` を記述します。
   - **コード例**:
     ```yaml
     - name: ユーザーの作成（機密データ処理）
       ansible.builtin.user:
         name: admin
         password: "{{ vault_admin_password }}"
       no_log: true  # 実行ログにパスワードが露出するのを防ぐ
     ```
4. **継続的な検証**
   - Playbook の適用前には必ず `ansible-lint` を実行します。
     ```bash
     uv run ansible-lint site.yml
     ```
   - 変更のテストは、まず `staging`（localhost 接続）に対してドライラン（`--check`）と実際の適用テストを行い、2回目の適用で `changed=0`（冪等）になることを確認した後に本番環境に適用します。

---

## 5. サーバーの構成状態の調査と「作業ログ」の記録

サーバーの状態調査、およびPlaybookの適用・設定変更などの何らかの作業（パッケージ更新など）を行った際の手順とログ記録方法です。

1. **接続テスト**
   ```bash
   uv run ansible -i inventories/production/hosts.yml raspberrypi -m ping --become
   ```
2. **構成情報の収集 (ファクト収集)**
   ```bash
   uv run ansible -i inventories/production/hosts.yml raspberrypi -m setup
   ```
3. **サーバー状態レポート（最新状態）の保管**
   - 収集した結果は `reports/template.md` をもとに、ローカル上に `reports/<hostname>_report.md` として保存し、常に現在の最新状態（スナップショット）が確認できるように維持します。
4. **変更履歴 / 詳細作業ログの分離記録**
   - 何らかの作業（例：`apt upgrade` や設定変更など）を適用した場合、メインレポートのファイルサイズ肥大化と視認性低下を防ぐため、詳細な実行ログや変更リストは `reports/history/<hostname>/YYYYMMDD_workname.md`（テンプレート: `reports/history_template.md`）として別ファイルに保存します。
   - メインレポートの「5. 直近の変更履歴 / 作業ログ」セクションに日付と概要、および作成した個別ログファイルへのリンク（例: `[2026-06-13]: [パッケージの一括アップグレード](./history/raspberrypi/20260613_apt_upgrade.md)`）を追加します。
5. **セキュリティ管理**
   - メインレポートおよび `reports/history/` ディレクトリ配下のすべての個別ログファイルは、機密情報を含む可能性があるため Git の追跡対象外（`.gitignore`）とします。フォーマット用のテンプレート（`template.md` / `history_template.md`）のみが Git 追跡対象となります。
6. **直接SSH接続による手動作業ログの記録とコード化（IaCフィードバック）**
   - デバッグや緊急メンテ等で直接SSH接続して手動作業を行った場合は、その作業履歴を同じ `reports/history/<hostname>/YYYYMMDD_ssh_workname.md` に記録します。
   - レポートには、作業理由、実行コマンドの履歴、行った変更を記載し、**「手動で行った変更内容をAnsibleコード（Playbookやロール）に落とし込んで自動化を維持する（IaC化）」ためのタスク（ToDo）を明記**します。
   - メインレポートの「5. 直近の変更履歴 / 作業ログ」セクションにインデックスを追加します。
     - 例: `- [2026-06-13]: [直接SSH: 〇〇設定のデバッグ](./history/raspberrypi/20260613_ssh_debug.md) - nobuhiko`