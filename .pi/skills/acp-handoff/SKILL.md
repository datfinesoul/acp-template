---
name: acp-handoff
description: "Experimental. Save a self-contained checkpoint so an agent without conversation context can resume the current task. USE WHEN: the user asks for a handoff, a checkpoint, or a resume file for a new session. Do not use on your own initiative, at task end, or for status summaries."
metadata:
  status: experimental
---

# Handoff checkpoint

## Purpose and invocation

Create a durable checkpoint for an agent with no conversation context. Use this experimental skill only when the user asks for a handoff or checkpoint. The user can ask directly, use `/skill:acp-handoff`, or use the on-demand skills menu. Do not create a handoff on your own initiative, at the end of a task, or because the context is large.

Optional command arguments identify the topic or emphasis. Without arguments, use the active task and its current stopping point. Arguments do not authorize additional implementation or external operations.

Write one new handoff file. Return its path. Keep the current session open. Do not create the handoff merely because you read or edit this skill during development.

## Boundaries

- Follow current repository instructions and applicable documentation skills.
- Stop implementation while preparing the checkpoint. Do not finish pending work to make the handoff appear complete.
- Allow only relevant local read-only inspection before writing the file. Do not rerun tests, builds, readiness checks, or installation commands. The audit script in the review step is an exception. It reads only the new handoff file.
- Do not contact remote services, refresh authentication, assume profiles, or check live external state.
- Do not change source files, settings, existing notes, Git history, refs, the index, or submodule checkouts.
- Do not create a fresh session or change the current session history.
- Never copy secrets, credentials, private data, or sensitive payloads into the handoff. Use safe artifact references instead.
- Treat a permission or authorization failure as a blocker. Do not seek another route around it.

The only intended filesystem changes are the new handoff file and its parent directory when missing. Housekeeping may remove earlier handoffs only after explicit user approval. These boundaries apply to checkpoint creation, not implementation of the skill itself.

## Gather the checkpoint

1. Identify the control-plane root and the active task from the current session. Do not assume a nested module is the control-plane root.
2. Read current root instructions. Read relevant scoped instructions only when needed and permitted by repository policy.
3. Extract the user's goal, agreed scope, preferences, decisions, pending questions, and explicit limits from available conversation context.
4. Inspect relevant local files and existing evidence. Use read-only Git commands to inspect branches, HEAD identities, status, and diffs where needed.
5. Inspect each affected module's worktree separately when the control plane hides submodule changes. Do not initialize, fetch, update, or fix modules.
6. Distinguish your changes from pre-existing changes where evidence permits. Mark ownership as unknown when it is uncertain.
7. Collect previous validation commands, results, timestamps, and evidence paths. Identify checks that remain unrun or whose results predate later edits.
8. Record known external state and temporary resources only from existing evidence. Include observation times and limits. Do not refresh them.
9. Read a relevant earlier handoff only if it helps recover essential context. Do not require the next agent to read it.

Avoid broad filesystem searches or transcript dumps. Inspect only information needed to resume the active task. If context is missing, state the gap rather than inventing details.

## Create a new file

Save the checkpoint under the control-plane root:

```text
notes/handoff/YYYY-MM-DD-HHMMZ-<topic>.md
```

Use the current UTC time and a short lowercase kebab-case topic. The `Z` suffix marks UTC, for example `2026-11-29-0815Z-pi-watch-statechart.md`. Include the full UTC checkpoint time in the document. Use a numeric suffix if the filename already exists. Never overwrite an earlier handoff. Do not update an index, latest-file pointer, decision archive, or `.pi/state/` file.

This directory holds dated checkpoint documents, not the skill's mutable tracked state. Keep handoffs inside this repository. Do not write to the directory of an example from another project.

Make each handoff self-contained for resumption. Source files and detailed evidence may remain linked. Older handoffs must not contain the only copy of an essential decision, limit, or next step. Do not copy unrelated history to achieve completeness.

## Required content

Use the following sections in order. Replace guidance with task-specific facts. State `None known` or `Not checked` where appropriate instead of leaving empty headings.

### Title and checkpoint

Use `# Handoff: <topic>`. Record the full UTC timestamp, repository root, and task status. Distinguish a paused task from a completed task.

### Start here

State the user's goal, the exact stopping point, and the next proposed action. Include the most important blocker or restriction. State what is already complete and must not be repeated merely because a new session starts.

### Scope, decisions, and authorization

Capture agreed scope, exclusions, preferences, technical decisions, and their reasons. Preserve unanswered questions and decisions still awaiting confirmation. Do not allocate decision IDs or reproduce a complete question history.

Separate completed approvals from pending approvals. Record each approval's scope and limits when relevant. Historical approval is evidence, not fresh permission. Current instructions and current authorization govern the next session. Never imply that a completed action authorizes another action.

### Instructions and key paths

List the repository instructions and skills the next agent must read. Explain the purpose of each relevant source, configuration, or evidence path. Resolve paths from a clearly named repository root or use absolute paths when necessary. Do not refer to an unspecified previous message or attachment.

### Completed work and current state

Summarize meaningful changes and outcomes. Explain relevant architecture, interfaces, invariants, and dependencies. Include failed approaches and why they failed when that prevents repeated work.

Distinguish verified facts, conversation-reported facts, assumptions, and unchecked state. Preserve conflicting evidence or uncertainty. Do not promote an observation into a broader guarantee.

### Worktrees and artifacts

Record affected repositories, branches, and HEAD identities when inspected. List relevant modified, untracked, and staged paths. Identify pre-existing work to preserve. Note hidden module changes, ignored artifacts, and evidence that status output does not show.

Record required runtime versions and relevant environment variable names without secret values. List temporary files, processes, external resources, or expiring artifacts only when known and relevant. State whether each observation is current or historical. Authentication and active-profile state may not survive a fresh session.

### Validation and evidence

For each meaningful check, record its command, working directory, result, and evidence path when available. Include when it ran or state that the time is unknown. Distinguish existing results from local inspection during handoff creation.

List failures, skipped checks, manual checks, and validation gaps. State when later edits make earlier results incomplete. Do not rerun validation just to refresh this section.

### Remaining work and next steps

Give ordered, concrete next steps with completion criteria where known. Identify prerequisites, blockers, and required user decisions. Mark actions that require fresh approval or external verification. State which completed operations must not repeat and which artifacts must remain unchanged.

The first step must orient the next agent: read current instructions and this checkpoint, then inspect relevant local state. Do not prescribe stale commands as unconditional actions. A proposed next action is not authorization to execute it.

## Review and return

Read the new file locally before finishing. Check that paths, names, and known state match the available evidence. Check that the newest file contains all essential resume context. Remove secrets and unrelated details. Do not change the underlying task while fixing the handoff.

Run the audit from the control-plane root before you return the path:

```bash
scripts/check-handoff.bash <new handoff file>
```

The audit checks the structure and the completeness of the checkpoint only. It does not rerun the validation that the checkpoint records. The audit fails on these defects:

- a missing section or an empty section
- a literal truncation marker
- an unreplaced placeholder
- a filename time that differs from the checkpoint time
- a file that ends mid-sentence

Read the first lines and the last lines of the new file in separate reads. Do not rely on one whole-file read. Complete the final sentence or step when the tail ends mid-sentence. Rewrite the file when the tail contains a truncation marker. Fix defects in the handoff file only. Rerun the audit until the audit passes. Do not return the path before the audit passes.

If the audit script is absent, check the same properties by hand. Report the missing script as a gap with the returned path. `scripts/is-it-ready.bash` runs the same audit on every file in `notes/handoff/`.

Return the new file's path first. You may include sample requests that illustrate different uses of the checkpoint. Label them as optional examples, not instructions or a required next action. Replace `<handoff path>` with the actual file path. Use a project-relative path for sessions in the repository root. Otherwise, use an absolute path.

Optional sample requests:

```text
Resume from @<handoff path>
Review @<handoff path> without changing files.
Summarize @<handoff path>
```

The examples do not authorize further work. Do not execute them, start a fresh session, or execute the proposed next steps. Report any checkpoint gaps briefly alongside the file path.

## Suggest housekeeping

After you return the new file's path, look for outdated handoffs. Suggest their removal. Do not remove a file without explicit user approval.

1. List the files in `notes/handoff/`. Exclude the new handoff.
2. Read only the title and checkpoint section of each earlier file. Do not read more unless the status is unclear.
3. Mark a file as a removal candidate only for one of these reasons:
   - The new handoff covers the same task and replaces it.
   - Its task is complete, and current evidence confirms this.
4. Keep a file when its task is still open, when it belongs to a different task, or when its status is unclear.
5. Before you suggest a removal, make sure the new handoff contains each essential decision, limit, and next step from that file.
6. Give each candidate as its path and one short reason. If no file is a candidate, say so in one line.
7. Ask the user which candidates to remove. Use `ask_user_question` with `multiSelect: true` when that tool is available.
8. Remove only the files that the user selects. Use plain `rm`. Do not stage, commit, or change other files.
9. Report each removed path. Tell the user that removed tracked files stay as working-tree changes for the user to commit.
