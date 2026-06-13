# Skill: Execute Ansible with Vault (Dynamic Loader)

## 概要
動的パスワードローダー `.vault_pass_client.sh` を活用し、暗号化変数（プレフィックス `vault_` を持つ変数など）を復号しながら、安全かつ一時ファイルを作成せずに Playbook を適用・実行するスキル。

## 前提条件
- リポジトリの `ansible.cfg` に `vault_password_file = .vault_pass_client.sh` が指定されていること。
- パスワード等の機密変数は、`group_vars/*/vault.yml` などの変数定義ファイル内に `ansible-vault` で暗号化されて保存されていること。

## 実行手順

1. **環境変数のエクスポート**
   実行するシェルプロセスの環境変数に `ANSIBLE_VAULT_PASSWORD` を設定します。
   ```bash
   export ANSIBLE_VAULT_PASSWORD="実際のVaultパスワード"
   ```

2. **Playbookの実行**
   特別な `--vault-password-file` 指定を行う必要はありません。Ansible が `ansible.cfg` の定義に従って自動的に `.vault_pass_client.sh` を実行し、環境変数からパスワードを読み込みます。
   ```bash
   uv run ansible-playbook -i inventories/production/hosts.yml site.yml
   ```
   *注意: エージェントは、この実行ログ（stdout/stderr）に生のパスワードなどの機密情報が出力されていないか走査し、もし含まれていた場合は人間に提示する前にログをマスク（非表示化）すること。また、タスクが機密情報を扱う場合は必ず `no_log: true` を記述してください。*

3. **セッション終了後のクリーンアップ**
   ディスク上には一切一時ファイルが生成されないため、セッション終了時に環境変数をクリアするだけで安全が確保されます。
   ```bash
   unset ANSIBLE_VAULT_PASSWORD
   ```
