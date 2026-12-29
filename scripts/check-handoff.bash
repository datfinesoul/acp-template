#!/usr/bin/env bash
#
# Audit one or more handoff checkpoint files for structural completeness.
# The audit checks the checkpoint text only. It does not run the validation
# commands that the checkpoint records.
#
# Usage:
#   scripts/check-handoff.bash <handoff-file> [<handoff-file> ...]
#
# Exit status: 0 when every file passes, 1 when a check failed,
#              2 on usage error.

set -uo pipefail

fail_count=0

usage() {
  printf 'Usage: %s <handoff-file> [<handoff-file> ...]\n' "$0" >&2
}

report_fail() { # file message fix
  fail_count=$((fail_count + 1))
  printf '[fail] %s: %s\n' "$1" "$2"
  printf '       fix: %s\n' "$3"
}

expected_sections=(
  "Start here"
  "Scope, decisions, and authorization"
  "Instructions and key paths"
  "Completed work and current state"
  "Worktrees and artifacts"
  "Validation and evidence"
  "Remaining work and next steps"
)

check_file() {
  local file=$1
  local failures_before=$fail_count
  local base
  base=$(basename -- "$file")

  if [[ ! -f "$file" ]]; then
    report_fail "$file" "file not found" "pass the path of a written handoff file"
    return 1
  fi
  if [[ ! -s "$file" ]]; then
    report_fail "$file" "file is empty" "write the complete checkpoint before the audit"
    return 1
  fi

  local headings=()
  declare -A section_lines=()
  local current_section=""
  local last_text=""
  local last_text_line=0
  local line_number=0
  local line lower_line

  while IFS= read -r line || [[ -n "$line" ]]; do
    line_number=$((line_number + 1))
    line=${line%$'\r'}

    if [[ "$line" =~ ^##[[:space:]] ]]; then
      current_section=${line#'##'}
      current_section=${current_section#"${current_section%%[![:space:]]*}"}
      current_section=${current_section%"${current_section##*[![:space:]]}"}
      headings+=("$current_section")
      section_lines["$current_section"]=0
      continue
    fi
    [[ "$line" =~ ^# ]] && continue
    [[ "$line" =~ ^[[:space:]]*$ ]] && continue

    if [[ -n "$current_section" ]]; then
      section_lines["$current_section"]=$(( ${section_lines["$current_section"]:-0} + 1 ))
    fi

    lower_line=${line,,}
    case "$lower_line" in
      *"[truncated"*) ;;
      *) last_text=$line; last_text_line=$line_number ;;
    esac
  done < "$file"

  local first_line=""
  IFS= read -r first_line < "$file" || true
  first_line=${first_line%$'\r'}
  if [[ ! "$first_line" =~ ^#\ Handoff:\ [^[:space:]] ]]; then
    report_fail "$file" "first line is not a '# Handoff: <topic>' title" "start the file with '# Handoff: <topic>'"
  fi

  local section_problem=""
  if (( ${#headings[@]} != ${#expected_sections[@]} )); then
    section_problem="found ${#headings[@]} level-2 sections, expected ${#expected_sections[@]}"
  else
    local index
    for index in "${!expected_sections[@]}"; do
      if [[ "${headings[$index]}" != "${expected_sections[$index]}" ]]; then
        section_problem="section $((index + 1)) is '${headings[$index]}', expected '${expected_sections[$index]}'"
        break
      fi
    done
  fi
  if [[ -n "$section_problem" ]]; then
    report_fail "$file" "$section_problem" "use the required sections in the required order"
  fi

  local section_name
  for section_name in "${expected_sections[@]}"; do
    if (( ${section_lines["$section_name"]:-0} == 0 )); then
      report_fail "$file" "section '$section_name' has no content" "write the facts for '$section_name', or 'None known' or 'Not checked'"
    fi
  done

  local marker_line=""
  marker_line=$(grep -n -i -m 1 '\[truncated' -- "$file" 2>/dev/null | cut -d: -f1 || true)
  if [[ -n "$marker_line" ]]; then
    report_fail "$file" "literal truncation marker at line $marker_line" "rewrite the complete file without a truncation marker"
  fi

  local placeholder_line=""
  placeholder_line=$(grep -n -F -m 1 '<handoff path>' -- "$file" 2>/dev/null | cut -d: -f1 || true)
  if [[ -n "$placeholder_line" ]]; then
    report_fail "$file" "unreplaced placeholder at line $placeholder_line" "replace '<handoff path>' with the actual file path"
  fi

  if [[ -n "$last_text" ]]; then
    local trimmed_text=${last_text%"${last_text##*[![:space:]]}"}
    local last_char=${trimmed_text: -1}
    case "$last_char" in
      '.'|'!'|'?'|':'|';'|','|')'|']'|'}'|'`'|'"'|"'"|'*'|'|')
        ;;
      *)
        report_fail "$file" "file ends mid-sentence at line $last_text_line" "complete the final sentence or step so the file ends with terminal punctuation"
        ;;
    esac
  fi

  if [[ "$base" =~ ^([0-9]{4}-[0-9]{2}-[0-9]{2})-([0-9]{4})Z-(.+)\.md$ ]]; then
    local filename_stamp="${BASH_REMATCH[1]}-${BASH_REMATCH[2]}"
    local body_stamp_raw=""
    body_stamp_raw=$(head -n 20 -- "$file" 2>/dev/null | grep -oE '[0-9]{4}-[0-9]{2}-[0-9]{2}T[0-9]{2}:[0-9]{2}(:[0-9]{2}[Zz]?)?' | head -n 1 || true)
    if [[ -z "$body_stamp_raw" ]]; then
      report_fail "$file" "no checkpoint timestamp in the first 20 lines" "record 'Checkpoint time: YYYY-MM-DDTHH:MM:SSZ' near the top"
    else
      local body_date=${body_stamp_raw%%T*}
      local body_time=${body_stamp_raw#*T}
      local body_stamp="${body_date}-${body_time:0:2}${body_time:3:2}"
      if [[ "$body_stamp" != "$filename_stamp" ]]; then
        report_fail "$file" "filename time $filename_stamp differs from checkpoint time $body_stamp" "rename the file or fix the checkpoint time so both values match"
      fi
    fi
  else
    report_fail "$file" "filename does not match YYYY-MM-DD-HHMMZ-<topic>.md" "rename the file to the dated handoff pattern"
  fi

  if (( fail_count == failures_before )); then
    printf '[ok]   %s: handoff audit passed\n' "$file"
    return 0
  fi
  return 1
}

if (( $# == 0 )); then
  usage
  exit 2
fi

for arg in "$@"; do
  case "$arg" in
    -h|--help) usage; exit 0 ;;
  esac
done

status=0
for file in "$@"; do
  check_file "$file" || status=1
done

if (( status == 0 )); then
  printf 'Result: all handoff files passed the audit\n'
else
  printf 'Result: handoff audit failed (%d failure(s))\n' "$fail_count" >&2
fi
exit "$status"
