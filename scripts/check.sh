#!/usr/bin/env bash
# Runs every check we do before opening a PR, in one command.
# Usage:
#   ./scripts/check.sh          format, validate, trivy (no GCP access needed)
#   ./scripts/check.sh --plan   same + terraform plan (needs gcloud login); never applies anything

set -u

cd "$(dirname "$0")/.." || exit 1

run_plan=false
[ "${1:-}" = "--plan" ] && run_plan=true

results=()
failed=0

# Runs one check, shows its output only if it fails, and records the result
check() {
  local name="$1"
  shift
  printf '%-40s' "$name"
  local output
  if output=$("$@" 2>&1); then
    echo "PASS"
    results+=("PASS  $name")
  else
    echo "FAIL"
    echo "$output" | sed 's/^/    /'
    results+=("FAIL  $name")
    failed=1
  fi
}

for tool in terraform trivy; do
  if ! command -v "$tool" > /dev/null; then
    echo "Missing tool: $tool (see README > Prerequisites)"
    exit 1
  fi
done

if [ ! -d .terraform ]; then
  echo "Run 'terraform init' first (see README > First-time setup)"
  exit 1
fi

check "Format (terraform fmt)" terraform fmt -check -recursive
check "Validate (terraform validate)" terraform validate -no-color

# Whole repo with the real values: any finding fails
check "Security scan: whole repo" trivy config --quiet --exit-code 1 .

# Each module alone: only HIGH/CRITICAL fail, because a module alone only sees its defaults
# (i.e: flow logs off); see README > Security scan per module
for dir in modules/*/; do
  module=$(basename "$dir")
  check "Security scan: $module" trivy config --quiet --exit-code 1 --severity HIGH,CRITICAL "$dir"
done

if $run_plan; then
  # -detailed-exitcode: 0 = no changes, 2 = changes to review, 1 = error
  printf '%-40s' "Plan (terraform plan)"
  plan_output=$(terraform plan -input=false -no-color -detailed-exitcode 2>&1)
  case $? in
    0)
      echo "PASS (no changes)"
      results+=("PASS  Plan: no changes")
      ;;
    2)
      echo "CHANGES"
      echo "$plan_output" | grep -E '^  # .* will be|^Plan:' | sed 's/^/    /'
      results+=("NOTE  Plan: changes to review before any apply")
      ;;
    *)
      echo "FAIL"
      echo "$plan_output" | sed 's/^/    /'
      results+=("FAIL  Plan")
      failed=1
      ;;
  esac
fi

echo
echo "Summary: ${#results[@]} checks"
for line in "${results[@]}"; do
  case "$line" in
    PASS*) ;;
    *) echo "  $line" ;;
  esac
done

if [ "$failed" -ne 0 ]; then
  echo "Some checks failed: fix them before opening a PR."
  exit 1
fi
echo "All checks passed."
