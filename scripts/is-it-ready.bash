#!/usr/bin/env bash
#
# Check the ACP super-repo skeleton.
# Runs deterministic checks only and prints a suggested fix for every failure.
#
# The checks encode the template baseline. Projects customize this script as
# they grow. When the project intentionally changes a file that a check
# validates, update the check. Do not revert a project file to satisfy a
# stale check.
#
# Usage:
#   scripts/is-it-ready.bash
#
# Exit status: 0 when nothing failed, 1 when a check failed, 2 on usage error.

set -uo pipefail

script_directory=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)
root=$(cd -- "$script_directory/.." && pwd)
gitmodules="$root/.gitmodules"
project_settings="$root/.pi/settings.json"
gitignore="$root/.gitignore"
docs_directory="$root/docs"
docs_readme="$root/docs/README.md"
root_readme="$root/README.md"

agents_file="$root/AGENTS.md"

for arg in "$@"; do
  case "$arg" in
    -h|--help) sed -n '3,9p' "$0"; exit 0 ;;
    *) printf 'Unknown option: %s\n' "$arg" >&2; exit 2 ;;
  esac
done

fail_count=0
warn_count=0
pass_count=0

section() { printf '\n== %s\n' "$1"; }

report() { # kind message [fix]
  local kind=$1 message=$2 fix=${3:-}
  case "$kind" in
    ok) pass_count=$((pass_count + 1)); printf '  [ok]   %s\n' "$message" ;;
    warn)
      warn_count=$((warn_count + 1))
      printf '  [warn] %s\n' "$message"
      [[ -n "$fix" ]] && printf '         fix: %s\n' "$fix"
      ;;
    fail)
      fail_count=$((fail_count + 1))
      printf '  [fail] %s\n' "$message"
      [[ -n "$fix" ]] && printf '         fix: %s\n' "$fix"
      ;;
  esac
}

section "Environment"
if command -v git >/dev/null 2>&1; then
  report ok "git found"
else
  report fail "git not found" "install Git"
fi
if command -v node >/dev/null 2>&1; then
  report ok "node found ($(node -p 'process.versions.node' 2>/dev/null || printf 'unknown'))"
else
  report fail "node not found" "install Node.js"
fi

section "Super-repo files"
required_files=(
  AGENTS.md
  .gitignore
  .gitmodules
  .pi/settings.json
  scripts/check-handoff.bash
  scripts/is-it-ready.bash
  scripts/update-submodules.bash
)
for file in "${required_files[@]}"; do
  if [[ -f "$root/$file" ]]; then
    report ok "$file present"
  else
    report fail "$file missing" "restore $file"
  fi
done

# Scripts in scripts/ are run directly, so each one must be executable.
while IFS= read -r script_file; do
  [[ -z "$script_file" ]] && continue
  relative_script=${script_file#"$root"/}
  if [[ -x "$script_file" ]]; then
    report ok "$relative_script is executable"
  else
    report fail "$relative_script is not executable" "run: chmod +x $relative_script"
  fi
done < <(find "$root/scripts" -maxdepth 1 -type f \( -name '*.bash' -o -name '*.sh' \) -print 2>/dev/null | sort)

if [[ -f "$root_readme" ]]; then
  report ok "root README.md present"
  if [[ -f "$docs_readme" ]]; then
    report warn "docs/README.md is temporary; remove it now that root README.md exists" "rm docs/README.md"
  fi
elif [[ -f "$docs_readme" ]]; then
  report ok "bootstrap docs/README.md present (root README.md not created yet)"
else
  report fail "no README.md at the repository root or docs/README.md" "create docs/README.md for bootstrap, or README.md at the root"
fi

if [[ -d "$docs_directory" ]]; then
  extra_docs=$(find "$docs_directory" -mindepth 1 -maxdepth 1 ! -name README.md -print -quit 2>/dev/null || true)
  if [[ -n "$extra_docs" ]]; then
    report fail "docs/ contains files other than README.md: $extra_docs" "keep docs/README.md only; move other files elsewhere"
  else
    report ok "docs/ contains only README.md"
  fi
else
  if [[ -f "$root_readme" ]]; then
    report ok "docs/ removed (root README.md present)"
  else
    report fail "docs/ missing" "create docs/README.md for bootstrap"
  fi
fi

if [[ -f "$project_settings" ]]; then
  if node -e 'JSON.parse(require("fs").readFileSync(process.argv[1], "utf8"))' "$project_settings" 2>/dev/null; then
    report ok ".pi/settings.json is valid JSON"
  else
    report fail ".pi/settings.json is not valid JSON" "fix the JSON syntax in .pi/settings.json"
  fi
  if node -e '
    const fs = require("fs");
    const settings = JSON.parse(fs.readFileSync(process.argv[1], "utf8"));
    if (settings.enableSkillCommands !== true) process.exit(1);
    const expected = ["read", "bash", "edit", "write", "grep", "find", "ls"];
    if (!Array.isArray(settings.defaultTools) || expected.some((tool) => !settings.defaultTools.includes(tool))) process.exit(2);
  ' "$project_settings" 2>/dev/null; then
    report ok ".pi/settings.json has the baseline keys"
  else
    report fail ".pi/settings.json is missing baseline keys" "restore the keys, or update this check to match the intended project settings"
  fi
fi

for entry in ".pi/npm/" ".pi/git/" ".env"; do
  if grep -qxF "$entry" "$gitignore" 2>/dev/null; then
    report ok ".gitignore ignores $entry"
  else
    report fail ".gitignore does not ignore $entry" "add '$entry' to .gitignore"
  fi
done

section "Template or project"
# The origin remote separates the template from a project. A project must mark
# AGENTS.md as a project one time. See "Start a project from this template" in
# AGENTS.md. The markers include the leading list dash, so that the quoted
# instructions in that section do not match.
template_origin="git@github.com:datfinesoul/acp-template.git"
template_marker="- This repository is the ACP template."
project_marker="- This repository is a project made from the ACP template."
unconverted_marker="- This repository does not define"
project_bullet="- This repository is a project made from the ACP template. It keeps the baseline rules and adds the rules that this project needs."
if [[ ! -f "$agents_file" ]]; then
  report fail "AGENTS.md missing" "restore AGENTS.md"
elif origin_url=$(git -C "$root" remote get-url origin 2>/dev/null) && [[ -n "$origin_url" ]]; then
  if [[ "$origin_url" == "$template_origin" ]]; then
    if grep -qF -- "$template_marker" "$agents_file" && ! grep -qF -- "$project_marker" "$agents_file"; then
      report ok "AGENTS.md marks this repository as the ACP template"
    else
      report fail "AGENTS.md does not mark this repository as the ACP template" "restore one bullet that starts with: ${template_marker}"
    fi
  else
    agents_ok=1
    grep -qF -- "$project_marker" "$agents_file" || agents_ok=0
    grep -qF -- "$template_marker" "$agents_file" && agents_ok=0
    grep -qF -- "$unconverted_marker" "$agents_file" && agents_ok=0
    if (( agents_ok )); then
      report ok "AGENTS.md marks this repository as a project"
    else
      report fail "AGENTS.md still describes this repository as the template" "use this bullet: ${project_bullet} Then start the unconverted bullet with 'The template does not define'. See 'Start a project from this template' in AGENTS.md."
    fi
  fi
else
  report warn "no origin remote; the script cannot tell the template from a project" "add an origin remote, then run the script again"
fi

section "Skills"
required_skills=(acp-submodule-workflow acp-ste100 acp-repo-template)
for skill in "${required_skills[@]}"; do
  if [[ -f "$root/.pi/skills/$skill/SKILL.md" ]]; then
    report ok "skill $skill present"
  else
    report fail "skill $skill missing" "add .pi/skills/$skill/SKILL.md"
  fi
done

skill_count=0
while IFS= read -r skill_file; do
  [[ -z "$skill_file" ]] && continue
  skill_directory=$(basename "$(dirname "$skill_file")")
  case "$skill_directory" in
    acp-*) ;;
    *) continue ;;
  esac
  skill_count=$((skill_count + 1))
  declared_name=$(sed -n 's/^name:[[:space:]]*//p' "$skill_file" | head -n 1 | tr -d '\r' | sed -E 's/^["'\''](.*)["'\'']$/\1/')
  if [[ "$declared_name" == "$skill_directory" ]]; then
    report ok "$skill_directory has matching frontmatter name"
  else
    report fail "$skill_directory has frontmatter name '${declared_name:-missing}'" "set name: $skill_directory in $skill_file"
  fi
  declared_description=$(awk 'NR == 1 && $0 != "---" { exit } NR > 1 && $0 == "---" { exit } NR > 1 && /^description:[[:space:]]*[^[:space:]]/ { print "yes"; exit }' "$skill_file")
  if [[ "$declared_description" == "yes" ]]; then
    report ok "$skill_directory has a frontmatter description"
  else
    report fail "$skill_directory has no frontmatter description" "add a description: line to the frontmatter in $skill_file"
  fi
done < <(find "$root/.pi/skills" -mindepth 2 -maxdepth 2 -name SKILL.md -print 2>/dev/null | sort)

if (( skill_count == 0 )); then
  report fail "no ACP-owned skills found" "add .pi/skills/acp-*/SKILL.md"
fi

ste_lint="$root/.pi/skills/acp-ste100/scripts/ste-lint.py"
if [[ -f "$ste_lint" ]]; then
  if command -v python3 >/dev/null 2>&1; then
    if python3 "$ste_lint" --selftest >/dev/null 2>&1; then
      report ok "acp-ste100 linter self-test passes"
    else
      report fail "acp-ste100 linter self-test fails" "run: python3 $ste_lint --selftest"
    fi
  else
    report warn "python3 not found; acp-ste100 linter self-test skipped" "install Python 3"
  fi
fi

section "Markdown"
# Prose paragraphs stay on one line. Report a prose line that continues on
# the next line. Skip code fences, lists, tables, headings, quotes, HTML, and
# indented lines. Skip the vendored acp-ste100 skill. Skip blocks that a Pi
# extension manages between <!-- name:rule:start --> and <!-- name:rule:end -->
# markers, because the extension writes those lines.
wrapped_files=()
while IFS= read -r markdown_file; do
  [[ -z "$markdown_file" ]] && continue
  case "$markdown_file" in
    .pi/skills/acp-ste100/*) continue ;;
  esac
  [[ -f "$root/$markdown_file" ]] || continue
  wrapped_line=$(awk '
    function prose(line) {
      if (line ~ /^[[:space:]]*$/) return 0
      if (line ~ /^([[:space:]]|#|>|\||<|-|\*|\+|[0-9]+[.)][[:space:]])/) return 0
      return 1
    }
    /^[[:space:]]*(```|~~~)/ { fence = !fence; previous = 0; next }
    fence { next }
    NR == 1 && $0 == "---" { front = 1; next }
    front { if ($0 == "---") front = 0; next }
    /^<!-- [a-z-]+:[a-z-]+:start -->$/ { managed = 1; previous = 0; next }
    /^<!-- [a-z-]+:[a-z-]+:end -->$/ { managed = 0; previous = 0; next }
    managed { next }
    {
      current = prose($0)
      if (previous && current) { print NR - 1; found = 1; exit }
      previous = current
    }
    END { exit found ? 0 : 1 }
  ' "$root/$markdown_file")
  if [[ -n "$wrapped_line" ]]; then
    wrapped_files+=("$markdown_file:$wrapped_line")
  fi
done < <(git -C "$root" ls-files --cached --others --exclude-standard -- '*.md' 2>/dev/null)
if (( ${#wrapped_files[@]} == 0 )); then
  report ok "no hard-wrapped Markdown prose found"
else
  for wrapped_entry in "${wrapped_files[@]}"; do
    markdown_file=${wrapped_entry%:*}
    report warn "$markdown_file: prose may be hard-wrapped (first at line ${wrapped_entry##*:})" "join each prose paragraph into one line"
  done
fi

section "Submodules"
if [[ ! -f "$gitmodules" ]]; then
  report fail ".gitmodules missing" "restore .gitmodules"
else
  if ! git config --file "$gitmodules" --list >/dev/null 2>&1; then
    report fail ".gitmodules is not valid" "fix the syntax in .gitmodules"
  else
    report ok ".gitmodules is valid"
    submodule_keys=$(git config --file "$gitmodules" --name-only --get-regexp '^submodule\..*\.path$' || true)
    if [[ -z "$submodule_keys" ]]; then
      report ok "no submodules configured (template state)"
    else
    while IFS= read -r key; do
      [[ -z "$key" ]] && continue
      name=${key#submodule.}
      name=${name%.path}
      path=$(git config --file "$gitmodules" --get "$key" || true)
      absolute="$root/$path"
      if [[ "$path" == */* ]]; then
        report fail "$path is a nested submodule" "move the submodule to the repository root"
      else
        report ok "$path is at the repository root"
      fi
      if [[ -e "$absolute/.git" ]]; then
        report ok "$path is initialized"
        if [[ -n "$(git -C "$absolute" status --porcelain 2>/dev/null)" ]]; then
          report warn "$path has uncommitted changes (hidden by ignore = all)" "run: git -C $path status --short"
        else
          report ok "$path has no uncommitted changes"
        fi
        expected_url=$(git config --file "$gitmodules" --get "submodule.$name.url" || true)
        actual_url=$(git -C "$absolute" remote get-url origin 2>/dev/null || true)
        if [[ -z "$expected_url" ]]; then
          report fail "$path has no url in .gitmodules" "set submodule.$name.url in .gitmodules"
        elif [[ "$expected_url" == ./* || "$expected_url" == ../* ]]; then
          report warn "$path uses a relative url; origin check skipped" "compare: git -C $path remote get-url origin"
        elif [[ "$actual_url" == "$expected_url" ]]; then
          report ok "$path origin matches .gitmodules"
        else
          report fail "$path origin '${actual_url:-missing}' differs from .gitmodules '$expected_url'" "run: git submodule sync $path"
        fi
      else
        report fail "$path is not initialized" "run: git submodule update --init --recursive"
      fi
      ignore=$(git config --file "$gitmodules" --get "submodule.$name.ignore" || true)
      if [[ "$ignore" == "all" ]]; then
        report ok "$path uses ignore = all"
      else
        report fail "$path does not use ignore = all" "run: git config -f .gitmodules submodule.$name.ignore all"
      fi
      branch=$(git config --file "$gitmodules" --get "submodule.$name.branch" || true)
      if [[ -n "$branch" ]]; then
        report ok "$path tracks branch $branch"
      else
        report fail "$path has no tracking branch" "set submodule.$name.branch in .gitmodules"
      fi
    done <<< "$submodule_keys"
    fi
  fi
fi

section "Templates"
for file in templates/repository-settings.json templates/default-branch-ruleset.json; do
  if [[ ! -f "$root/$file" ]]; then
    report fail "$file missing" "restore $file"
  elif node -e 'JSON.parse(require("fs").readFileSync(process.argv[1], "utf8"))' "$root/$file" 2>/dev/null; then
    report ok "$file is valid JSON"
  else
    report fail "$file is not valid JSON" "fix the JSON syntax in $file"
  fi
done

section "Handoffs"
handoff_checker="$root/scripts/check-handoff.bash"
handoff_directory="$root/notes/handoff"
if [[ ! -x "$handoff_checker" ]]; then
  report fail "scripts/check-handoff.bash missing or not executable" "restore scripts/check-handoff.bash and run: chmod +x scripts/check-handoff.bash"
elif [[ ! -d "$handoff_directory" ]]; then
  report warn "no notes/handoff directory; handoff audit skipped" "create a handoff with the acp-handoff skill when a task pauses"
else
  handoff_count=0
  while IFS= read -r handoff_file; do
    [[ -z "$handoff_file" ]] && continue
    handoff_count=$((handoff_count + 1))
    relative_handoff=${handoff_file#"$root"/}
    audit_output=$($handoff_checker "$handoff_file" 2>&1)
    audit_status=$?
    if (( audit_status == 0 )); then
      report ok "$relative_handoff passes handoff audit"
    else
      first_fail=$(printf '%s\n' "$audit_output" | sed -n 's/^\[fail\] //p' | head -n 1 | sed 's/^[^:]*: //')
      report fail "$relative_handoff fails handoff audit: ${first_fail:-see checker output}" "scripts/check-handoff.bash $relative_handoff"
    fi
  done < <(find "$handoff_directory" -maxdepth 1 -type f -name '*.md' -print 2>/dev/null | sort)
  if (( handoff_count == 0 )); then
    report warn "notes/handoff/ has no .md files; handoff audit skipped" "create a handoff with the acp-handoff skill when a task pauses"
  fi
fi

section "Result"
printf '  %d ok, %d warn, %d fail\n' "$pass_count" "$warn_count" "$fail_count"
if (( fail_count == 0 )); then
  printf 'Result: ready\n'
  exit 0
fi
printf 'Result: attention required (exit status 1)\n' >&2
exit 1
