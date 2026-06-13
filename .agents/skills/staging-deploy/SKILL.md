# Skill: Staging Environment Verification

## 概要
修正されたAnsible Playbookがステージング環境でエラーなく適用できるかを自律検証するスキル。

## 前提条件
- `ansible-lint` によるチェックがすべてパスしていること。

## 実行手順
1. **ドライラン（チェックモード）の実行**:
   ```bash
   uv run ansible-playbook -i inventories/staging/hosts.yml site.yml --connection=local --check
   ```
2. **反映テストの実行**:
   ドライランが成功した場合、実際に適用テストを行います。
   ```bash
   uv run ansible-playbook -i inventories/staging/hosts.yml site.yml --connection=local
   ```
3. **冪等性（Idempotency）の検証**:
   再度同じコマンドを実行し、`changed=0` であることを確認します。
   ```bash
   uv run ansible-playbook -i inventories/staging/hosts.yml site.yml --connection=local
   ```
4. **検証結果の報告**:
   - すべてのタスクが正常に完了し、`failed=0` であること、かつ2回目の実行で `changed=0` となることを確認して報告します。
