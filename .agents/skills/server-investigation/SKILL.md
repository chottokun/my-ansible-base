# Skill: Server State Investigation

## 概要
管理対象サーバーの稼働状態、リソース使用率、主要サービスの状態を安全かつ最小限の負荷で調査・レポートするためのスキル。

## 前提条件
- 調査結果に含まれる詳細なサーバー情報（IPアドレス、ディスク構成、プロセス等）は、公開リポジトリへコミットしない（`reports/*.md` を除外する `.gitignore` ルールに従うこと）。
- 調査時に一時的なデバッグタスクで機密情報（パスワード、トークン、秘密鍵）を含む変数を出力しないこと。デバッグ等で出力せざるを得ない場合は、必ず `no_log: true` を設定し、漏洩を防止する。


## 実行手順

1. **基本疎通と特権昇格の確認**
   対象サーバーへのSSH接続および特権昇格が正常にできるかをまずテストします。
   ```bash
   uv run ansible -i <inventory> <target_host> -m ping --become
   ```

2. **基本ファクト情報の収集 (setup モジュール)**
   対象のシステム構成を一括で収集します。
   ```bash
   uv run ansible -i <inventory> <target_host> -m setup
   ```
   ※ 情報量が多いため、特定の項目を確認したい場合は `-a "filter=..."` オプションを使用します。

3. **リソース使用率の取得 (アドホックコマンドの活用)**
   リアルタイムのメモリ、ディスク使用量などをコマンドで取得します。
   - メモリ:
     ```bash
     uv run ansible -i <inventory> <target_host> -m command -a "free -h"
     ```
   - ディスク:
     ```bash
     uv run ansible -i <inventory> <target_host> -m command -a "df -h /"
     ```

4. **稼働中サービスの状態確認**
   systemdモジュールを使用して主要なサービスのステータスを取得します。
   ```bash
   uv run ansible -i <inventory> <target_host> -m ansible.builtin.systemd -a "name=<service_name>"
   ```

5. **調査結果のレポート化と管理**
   - 取得したデータを `reports/template.md` に基づきレポート化します。
   - 作成したレポート（例：`reports/<hostname>_report.md`）が `.gitignore` の定義により Git にコミットされない設定になっていることを確認します。
