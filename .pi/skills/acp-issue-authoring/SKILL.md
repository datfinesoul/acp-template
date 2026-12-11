---
name: acp-issue-authoring
description: "Optional. Write and publish a GitHub issue in separate, approved steps. USE WHEN: the user asks to write, draft, or publish an issue. Do not use for issue comments or pull requests."
metadata:
  status: optional
---

# Issue authoring

## Purpose

Write a GitHub issue that states the user's problem correctly. Publish it only after a separate approval. Publish it once. Check the published result.

Use this skill only when the user asks for an issue. This skill is optional. A project can remove it. If you remove it, also remove its line in `AGENTS.md` and its row in `docs/README.md`.

Follow "Shared updates" in `AGENTS.md` for the content style. This skill defines the steps.

## Boundaries

- Approval of a draft is not approval to publish.
- Approval of an approach is not approval to publish.
- Do not invent requirements. Do not prescribe a solution unless the user asks for one.
- Do not create an issue again after a partial failure.
- Keep organization names, project IDs, and board conventions out of this skill. A project can add them in its own skill.
- If an action fails because of permissions or authorization, stop and report it.

## Procedure

1. **Establish the content.** Use the user's request and inspected evidence. Define the problem, the scope, and completion criteria that a reader can observe. Mark each assumption.
2. **Draft the issue.** Show the full title and body in the reply. Do not write a file unless the user asks for a folder. Do not publish.
3. **Review the content.** Revise the draft until the user approves the content.
4. **Check the destination.** Show the repository, labels, assignees, milestone, and project. Check that each one exists. Example: `gh label list --repo <owner>/<repo>`.
5. **Get publication approval.** Ask a separate question: "Publish this issue now?" Do not continue without a yes to that question.
6. **Publish once.** Write the approved body to a temporary file. Run `gh issue create --repo <owner>/<repo> --title <title> --body-file <file>`. Add the approved labels, assignees, and milestone in the same command. Record the issue URL at once.
7. **Complete the remaining steps.** Example: add the issue to a project. Use the recorded URL. Do not run `gh issue create` again.
8. **Handle a partial failure.** If a step after step 6 fails, report the issue URL, the steps that succeeded, and the failed step with its error. Do not create a second issue. Ask the user how to continue.
9. **Read back the result.** Run `gh issue view <url> --json title,body,labels,assignees,milestone,projectItems`. Compare each field with the approved version. Report each difference.

## Report

Give the issue URL first. Then give the read-back result for each field. State each difference and each failed step.
