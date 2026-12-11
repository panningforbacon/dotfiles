# Working agreements

|  |  |
| --- | --- |
| **Status** | Charter v1.0 — **accepted** by PO, 2026-09-29 |
| **Roles from sprint 1 on** | **Tech lead and repo owner:** the stakeholder. Reviews, commits, pushes, merges. **Developer:** Claude. Writes and explains code in a chat session that sees only the Project files. **PO:** the stakeholder, for scope and priority. |

## 1. Per-story Definition of Done

A story is done when all of the following hold. Spikes and chores use the items marked with \*.

- [ ] Every acceptance criterion in the issue is checked off.\*
- [ ] `scripts/check` passes: `zsh -n` on every script and the full fixture test suite (CR-7).\*
- [ ] New parsers of system-command output have fixture tests (ADR-0004).
- [ ] The live sequence on the Mac passed (ADR-0004):
  1. `bin/provision --check` changes nothing and reports the expected `DIFF` lines;
  2. `bin/provision` converges;
  3. a second `bin/provision` makes no changes other than upstream releases (M3).
- [ ] Every new output line goes through `log` and follows §8.5 as amended by CR-18 (FR-15.4), or falls under the Homebrew or mise passthrough exception (CR-10, CR-28).
- [ ] No secrets or personal identifiers in code, fixtures or commit messages (NFR-3).\*
- [ ] Docs updated where behavior or a decision changed: README, `docs/architecture.md`, or an ADR (a new ADR if a decision was reversed).\*
- [ ] Merged to `main` through a pull request that closes the issue; `main` is runnable afterwards.\* A chore that changes no file in the repo, such as a live verification, is closed by hand instead (§4, "Other situations").

## 2. Branching

- **`main` is always runnable.** Nothing is committed to it directly.
- One short-lived branch per issue, named `<issue-number>-<short-slug>`, e.g. `7-logging-library`.
- Merge with **squash**, so each issue lands on `main` as one commit, and delete the branch afterwards.
- Consequence of squash merges: git never sees a feature branch as merged. Delete local branches with `git branch -D`, only after the PR page shows **Merged** (§4, step 8). Never keep working on a branch after it has been squash-merged; start a new branch from `main`.

### One-time repository settings

On GitHub, **Settings → General → Pull Requests**:

- Untick **Allow merge commits** and **Allow rebase merging**, so squash is the only merge button.
- Under **Allow squash merging**, set **Default commit message** to **Pull request title and description**. The squash commit on `main` then carries the PR title as its subject and `Closes #n` in its body.
- Tick **Automatically delete head branches**, so GitHub deletes the remote branch on merge.

These settings enforce the rules above; the rules still say what to do if the settings are ever lost.

Optionally, run `git config --global fetch.prune true` once, so every `fetch` and `pull` removes references to branches deleted on GitHub.

## 3. Commit messages

[Conventional Commits](https://www.conventionalcommits.org/) format:

```
<type>(<scope>): <summary in the imperative, under 72 characters>

<optional body: why, not what>

Refs #7
```

- **Types:** `feat` (new behavior), `fix`, `docs`, `test`, `refactor`, `chore`, `spike`.
- **Scope:** the module or library, e.g. `log`, `converge`, `preflight`, `bootstrap`.
- **Example:** `feat(log): add compact settings line with dot-padding`
- **No attribution lines,** such as `Co-Authored-By`, in commit messages or pull request descriptions.

Branch commits follow this format too, but only the **pull request title** survives on `main`: squash merging replaces your commits with one commit titled after the PR (§4, step 5).

## 4. Working an issue, start to close (by hand)

No automation: every step below is done in the GitHub web page or with plain `git` (DEC-32). The walkthrough for *creating* issues is in `docs/backlog/sprint-01.md`.

**The lifecycle of one issue**

| # | Where | What you do | What GitHub shows |
| --- | --- | --- | --- |
| 1 | Issue page | **Pick it.** Assign it to yourself (side panel → **Assignees**). One issue in progress at a time. | Your avatar on the issue, in the milestone list |
| 2 | Terminal | **Branch.** `git switch -c 7-logging-library` from an up-to-date `main`. | Nothing yet |
| 3 | Terminal | **Commit.** Each commit message ends with `Refs #7` (§3). | After pushing: each commit appears on issue #7's timeline |
| 4 | Terminal | **Push.** `git push -u origin 7-logging-library` | A yellow "Compare & pull request" banner on the repo page |
| 5 | Repo page | **Open a pull request.** Click the banner. **Title in commit format (§3)**, because it becomes the commit subject on `main`, e.g. `feat(log): add table-driven logging library`. Description: what changed, how you tested it, and a final line `Closes #7`. | The PR appears in the issue's side panel under **Development** |
| 6 | PR page | **Review.** Read the diff in the **Files changed** tab against §5's checklist. Tick the issue's acceptance-criteria checkboxes as you confirm each one. | Checkbox progress on the issue (for example "4 of 6") |
| 7 | PR page | **Merge.** Do not merge while a box in the description's live-sequence checklist is unticked (§5.3). Click **Squash and merge**, check that the proposed commit subject matches §3, then confirm. | The PR shows as merged; the remote branch is deleted; **issue #7 closes automatically**; the milestone's progress bar moves |
| 8 | Terminal | **Tidy up**, only after the PR page shows **Merged**: `git switch main && git pull --prune && git branch -D 7-logging-library`. `-D` is required: a squash merge rewrites your commits into one new commit, so git cannot tell the branch was merged, and `-d` refuses or passes by accident. `--prune` removes the stale `origin/…` reference to the branch GitHub already deleted. | — |

**Linking vs. closing**

- **Linking.** Writing `#7` anywhere in a commit message or pull request shows that commit or PR on issue #7's timeline. `Refs #7` is the deliberate form.
- **Closing.** A **closing keyword** (`Closes`, `Fixes` or `Resolves`, followed by `#7`) in a **pull request description** closes issue #7 when the pull request merges into `main`. The same keyword in a commit message pushed to `main` also closes it.
- **Rule:** commits say `Refs #n`; the pull request says `Closes #n`. The issue then closes exactly when its work lands, and never earlier.

**Other situations**

- **Spike finished.** Same flow; the pull request contains only the findings file and any fixtures.
- **Work turned out bigger than the issue.** Don't grow the issue. Finish what it asks, then open a new issue for the rest and mention the original (`Follow-up to #7`).
- **Found a bug while working on something else.** Open a new issue right away, label it, and leave it in the backlog. Don't fix it on the current branch.
- **Issue no longer needed.** Close it with **Close as not planned**, plus a one-line comment explaining why.
- **Chore with no repo change.** Record the results as a comment on the issue, tick its acceptance criteria, and close it as **Completed** with a link to that comment. No branch or pull request.
- **Discussion.** Use the issue's comment box for decisions made mid-story, so the reasoning stays attached to the work.

## 5. Code review in the development phase

1. The tech lead opens a development chat and names one issue.
2. The developer (Claude) replies in the session-start format (§5.1) and waits. After the tech lead answers, the developer writes the code with explanations, following the Project's `docs/` as the source of truth. A conflict with a doc is raised as a decision in that reply, never worked around.
3. The developer delivers the code in the delivery format (§5.2). The tech lead follows its procedure: creates the branch, places the files, runs `scripts/check` and the live sequence (§1), commits and pushes. What happens after the live sequence is in §5.3.
4. The tech lead opens a pull request (§4) with the title and description from §5.3, and reviews its diff on GitHub against this checklist:
   - Does it do only what the issue asks? No scope creep.
   - Does every system change sit inside an apply function (architecture §5)?
   - Do scripts use `#!/bin/zsh -f`, and do functions start with `emulate -L zsh` (ADR-0002)?
   - Do settings lines stay unevaluated, never passed to `eval` (ADR-0006)?
   - Is every output line produced through `log` (ADR-0009)?
   - Do comments explain *why*, not *what*?
5. Findings go back to the developer chat. The tech lead merges when the checklist and the DoD pass.
6. **After merging,** the tech lead uploads changed `docs/` files to the Project, so the next development chat sees current decisions. If §5.1 to §5.3 changed, the tech lead also copies them again into the Project instructions, whose copy is tagged with the version of this file it came from.

### 5.1 The first reply in an issue session

Before replying, the developer searches for every file the issue touches or depends on. The first reply has the parts below, in this order, and then stops. No code is written until the tech lead answers.

**In plain terms.** What the change does and how it works. No requirement IDs and no zsh, at most about 150 words. For a story, preferably a numbered walk-through of what the user sees during a run. If research found a blocker, one line says so.

1. **Evidence.** One bullet per source the plan rests on:
   - each repo file read, marked *complete*, *rebuilt* or *partial*. A file may be rebuilt from search chunks only when the chunks overlap with no gap. A partial file is named, with a request to paste it;
   - each doc section and requirement ID the plan relies on;
   - each fact checked in the container, with its result.
2. **Plan against the code.** One bullet per file: new or changed, which functions, and why, with requirement IDs. Then what is tested in the container and what only on the Mac. For a chore this part is the plan against the docs; for a spike, the probe plan. If decision 1 is a blocker, this part reads "Depends on decision 1."
3. **Decisions.** Numbered, so the tech lead can answer "1 A, 2 B". Each has the question, why it blocks the work, the options and a recommendation. A blocker is decision 1. If there are none, this part says "None." More than five decisions means the issue is too big, and the developer proposes a split.
4. **Not in this issue.** Optional. Anything found that the issue does not cover, as suggested follow-up issues.

The reply waits for the tech lead's answer, even when the decisions are "None."

### 5.2 The delivery reply

After the tech lead answers, the developer writes and verifies the code, then replies with the parts below, in this order.

1. **Delivered.** One line per file: its repo path, new or changed, and what changed. The complete files are attached.
2. **Verified here.** What ran in the container and its result. Which files were rebuilt from search chunks. What can be tested only on the Mac.
3. **Procedure.** One numbered list for the tech lead to run top to bottom, with exact commands for every step that depends on the issue:
   1. Create the branch: `git switch -c <issue-number>-<short-slug>` (§2).
   2. Place each attached file at its repo path.
   3. Review `git diff` for every rebuilt file. A changed line outside the planned change means the rebuild was wrong: stop and report it.
   4. Run `scripts/check`.
   5. Run the live sequence: `bin/provision --check`, `bin/provision`, a second `bin/provision`, and any check particular to the issue, each with its expected result.
   6. For each commit: `git add <paths>`, then `git diff --cached --stat` to confirm what is staged, then `git commit` with the message from part 4.
   7. `git push -u origin <branch>`.
4. **Commit messages.** One per logical change, in §3 format. A doc change labelled *this PR* in part 5 is its own `docs(...)` commit.
5. **Doc diffs.** Only if a doc needs changing. Each diff is labelled:
   - *this PR*: a correction to an ADR or `docs/architecture.md` that the change makes necessary;
   - *separate*: a change request or a new ADR, which goes through §6.
6. **Not in this issue.** Optional, as in §5.1.

The reply ends by asking for the live results. The pull request title and description come after them (§5.3). Review, merge and tidy-up follow §4.

### 5.3 After the live sequence

- **It passed.** The tech lead reports the results. The developer replies with the pull request title, in §3 format, and its description: what changed; how it was tested; the live sequence as a checklist, filled in from the reported results; related docs, if any; and `Closes #n` as the last line. The tech lead opens the pull request (§4, step 5).
- **It failed.** The tech lead pastes the output. The developer sends the changed files and a `fix(...)` commit message for the same branch. The tech lead runs the whole live sequence again. If the fix changes the plan, the developer first raises it as decisions in the §5.1 format.

## 6. How changes flow

| Change | Owner | How |
| --- | --- | --- |
| **What** we build (a PRD requirement) | PO | Add a CR to the change-request file with section, proposed text and reason. The PO approves or rejects it. Approved CRs are merged into the PRD in one commit that bumps its version and adds a changelog row. |
| **How** we build it (a technical decision) | Tech lead | Write a new ADR. A reversed decision gets a new ADR that supersedes the old one; the old ADR's status becomes "Superseded by ADR-NNNN". An accepted ADR is edited only in three cases: to record a decision it marked pending; to follow an approved CR whose change leaves the ADR's decision standing; or to correct an error, such as a wrong reference. Each edit adds a changelog row naming the case and the CR or error. Anything that changes the decision itself gets a new ADR. |
| **Order** of work | PO | Edit `docs/release-plan.md` and move issues between milestones. |
| **A story's details** | Tech lead | Edit the issue on GitHub. Acceptance criteria must still trace to FR IDs. |

If a development chat discovers that a requirement is wrong or impossible, it stops and raises a CR. It does not work around the requirement.

## 7. Sprint rhythm

- A sprint starts when the PO confirms its milestone's issues are ready.
- A sprint ends when its milestone is at 100% and the PO has run the result on the Mac.
- The next sprint's issues are written only then. They are refined from the candidate stories in the release plan, written as a new `docs/backlog/sprint-NN.md`, and created by hand, as in sprint 1.

## Changelog

| Version | Date | Change |
| --- | --- | --- |
| 0.1 | 2026-09-28 | First draft. |
| 0.2 | 2026-09-28 | §4 rewritten as a manual issue lifecycle (DEC-32); `gh` automation removed. |
| 1.0 | 2026-09-29 | No content changes; version aligned with the charter. |
| 1.1 | 2026-09-30 | Squash-merge consequences: branch cleanup uses `pull --prune` and `branch -D` after checking the PR is merged; one-time repo settings (squash only, auto-delete branches, squash message from PR title and description); PR titles use commit format. |
| 1.2 | 2026-09-30 | §6: an accepted ADR may be edited to record a decision it marked pending, with a changelog row (spike S-6). |
| 1.3 | 2026-12-06 | §6: an accepted ADR may also be edited to follow an approved CR that leaves its decision standing, or to correct an error (sprint 2 planning, D4). |
| 1.4 | 2026-12-06 | §5.1 to §5.3 added: the first reply in an issue session, the delivery reply, and what follows the live sequence. §5 steps 2, 3, 4 and 6 point to them. §3: no attribution lines. §4 step 7: no merge while a live-sequence box is unticked. |
| 1.5 | 2026-12-08 | §1: the output rule names mise's passthrough exception beside Homebrew's (CR-28). |
| 1.6 | 2026-12-10 | §1 and §4: a chore that changes no repo file closes by hand (issue 89, decision 4). |