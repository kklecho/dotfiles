#!/usr/bin/env bash

# Script: extract_ansible_error.sh
# Purpose: Extracts task name and error information from ansible stdout for failed tasks.
# Dependencies: bash (>=4.0), sed
# Usage:
#   ./extract_ansible_error.sh < ansible_stdout.txt
#   ansible-playbook playbook.yml | ./extract_ansible_error.sh

set -euo pipefail

main() {
  local task_current="" task_name="" in_failed=0 error_message="" line trimmed

  while IFS= read -r line; do
    # Normalize carriage returns
    trimmed="${line//$'\r'/}"

    # Detect task header: 'TASK [name] ...'
    if [[ "$trimmed" =~ ^TASK\ \[\([^]]+\)\] ]]; then
      task_name="${BASH_REMATCH[1]}"
      error_message=""
      in_failed=0
      task_current+="Task: $task_name\n"
      continue
    fi

    # Detect failure modes
    if [[ "$trimmed" =~ fatal: ]]; then
      in_failed=1
    elif [[ "$trimmed" =~ msg:[[:space:]]*(.*) ]]; then
      error_message+="${BASH_REMATCH[1]}\n"
      in_failed=1
      continue
    elif [[ "$trimmed" =~ msg: ]]; then
      in_failed=1
      continue
    fi

    if (( in_failed )); then
      # Remove leading spaces from indented lines (ansible message blocks)
      if [[ "$trimmed" =~ ^[[:space:]]+(.*) ]]; then
        error_message+="${BASH_REMATCH[1]}\n"
      else
        error_message+="$trimmed\n"
      fi
    fi
  done

  # Print collected output if there was a failure during the run
  if [[ -n "$error_message" ]]; then
    printf "---%s" "$NL"
    printf "%s" "$task_current"
    printf "Error(s):%s" "$NL"
    printf "%s" "$error_message" | sed -e 's/^    //' -e '/^[[:space:]]*$/d'
  fi
}

main "$@"
