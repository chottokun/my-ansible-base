#!/bin/bash
# Ansible Vault password dynamic loader

# 1. Check environment variable (Best for CI/CD & Agent executions)
if [ -n "$ANSIBLE_VAULT_PASSWORD" ]; then
    echo "$ANSIBLE_VAULT_PASSWORD"
    exit 0
fi

# 2. Check for GPG encrypted password file (Best for secure local dev)
if [ -f ".vault_pass.gpg" ]; then
    gpg --decrypt --quiet .vault_pass.gpg 2>/dev/null
    exit 0
fi

# 3. Check for plaintext password file (Fallback for local dev)
if [ -f ".vault_pass" ]; then
    cat .vault_pass
    exit 0
fi

echo "Error: No Ansible Vault password found in environment variables, .vault_pass.gpg, or .vault_pass" >&2
exit 1
