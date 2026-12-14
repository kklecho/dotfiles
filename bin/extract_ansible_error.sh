#!/usr/bin/env bash

# Script: extract_ansible_error.sh
# Purpose: Extracts task name and any error/warning/output information from ansible stdout per task.
# Dependencies: bash (>=4.0), sed
# Usage:
#   ./extract_ansible_error.sh < ansible_stdout.txt
#   ansible-playbook playbook.yml | ./extract_ansible_error.sh

set -euo pipefail

main() {
  local task_current="" task_name="" errors="" line trimmed

  while IFS= read -r line; do
    # Normalize carriage returns
    trimmed="${line//$'\r'/}"

    # Detect task header: 'TASK [name] ...'
    if [[ "$trimmed" =~ ^TASK\ \[\([^]]+\)\] ]]; then
      task_name="${BASH_REMATCH[1]}"
      errors=""
      task_current="Task: $task_name\n"
      continue
    fi

    # Detect failure-related lines (fatal, msg), warnings, or errors reported
    if [[ "$trimmed" =~ (fatal:|msg:|failed=[[:space:]]*1|msg=[^[:space:]]*[:\"']|"changed":[[:space:]]*0|warning:|ERROR|error\s*\[|Error[[:space:]]+[0-9]+)" ]]; then
      errors+="$trimmed\n"
      continue
    fi

    # Capture indented stdout/stderr blocks often attached after a failure
    if [[ -n "$errors" ]] && [[ "$trimmed" =~ ^[[:space:]] ]]; then
      errors+="$trimmed\n"
    fi
  done

  # If there was any collected error or non-clearly-successful output, print it
  if [[ -n "$errors" ]]; then
    printf "---%s" "$NL"
    printf "%s" "$task_current"
    printf "Details:%s" "$NL"
    printf "%s" "$errors" | sed -e 's/^    //' -e '/^[[:space:]]*$/d'
  fi
}

main "$@"
