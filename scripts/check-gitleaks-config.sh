#!/usr/bin/env bash
# Regression check for .gitleaks.toml: the repo config must detect a
# synthetic GitHub token (built-in rule) and a synthetic Nexus token in a
# Bearer header (own rule). Guards against a config that silently drops the
# built-in ruleset (a custom config without [extend] useDefault = true).
#
# The fixtures are generated at runtime so no token-shaped string is committed.

set -euo pipefail

repo_root="$(cd "$(dirname "$0")/.." && pwd)"
work="$(mktemp -d)"
trap 'rm -rf "$work"' EXIT

# expect_rule <rule id> <fixture text>: the scan must report that rule.
expect_rule() {
  local rule="$1" code=0
  printf '%s\n' "$2" > "$work/fixture.txt"
  rm -f "$work/report.json"

  gitleaks detect --no-git --no-banner --redact \
    --config "$repo_root/.gitleaks.toml" \
    --source "$work/fixture.txt" \
    --report-format json --report-path "$work/report.json" >/dev/null 2>&1 || code=$?

  if [ "$code" -ne 1 ]; then
    echo "gitleaks config check failed: $rule: expected exit code 1 (leak found), got $code" >&2
    exit 1
  fi
  if ! node -e 'const [file, rule] = process.argv.slice(1); process.exit(JSON.parse(require("fs").readFileSync(file, "utf8")).some((f) => f.RuleID === rule) ? 0 : 1)' "$work/report.json" "$rule"; then
    echo "gitleaks config check failed: rule $rule did not report the synthetic token" >&2
    exit 1
  fi
  echo "gitleaks config check passed: $rule"
}

# Synthetic, non-functional tokens, split so this file holds no token.
body="aB3dE5fG7hJ9kL1mN2pQ4rS6tU8vW0xY2zA4"
expect_rule "github-pat" "token = \"ghp_""$body\""
expect_rule "nexus-token" "Authorization: Bearer nxs_""pat_${body}bC5dE7fG"
