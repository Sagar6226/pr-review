# PR Review: a Claude Code skill

[![test](https://github.com/Sagar6226/pr-review/actions/workflows/test.yml/badge.svg)](https://github.com/Sagar6226/pr-review/actions/workflows/test.yml)

Reviews your branch **before** you open the PR. It finds the problems your change introduces, proves each one from the code, and offers to fix them.

Built for backend and GenAI services: Python and FastAPI, SQL databases and caches, LLM calls, RAG and agents. Other languages, such as Node.js, get the core checks.

```
/pr-review
```

For a review of the whole repo instead of one branch, use [python-prod-readiness-review](https://github.com/Sagar6226/python-prod-readiness-review).

## Install

You need Claude Code, `git` and `bash` (on Windows, Git Bash).

**For all your projects:**

```bash
git clone https://github.com/Sagar6226/pr-review.git
mkdir -p ~/.claude/skills
cp -r pr-review/.claude/skills/pr-review ~/.claude/skills/
```

**For one project, shared with your team:** copy the same folder into that project's `.claude/skills/` and commit it.

To update, run `git pull` in the clone and copy the folder again. If you have both copies, Claude Code uses the one in `~/.claude/skills/`.

## Use

Run it inside Claude Code, on the branch you want reviewed:

| Command | What it does |
| --- | --- |
| `/pr-review` | Reviews the branch and picks the base branch itself |
| `/pr-review main` | Compares with `main` |
| `/pr-review <ticket text>` | Also checks the change against the requirements |
| `/pr-review main <ticket text>` | Both |

It runs only when you call it. It is told to change nothing until you say yes, and Claude's edit tools are switched off during the review.

## How it works

1. **Collects the change.** A script finds the base branch and lists everything that changed, including uncommitted and new files. Long diffs are split into batches so nothing is cut off.
2. **Loads only the rules it needs.** See the table below.
3. **Tests each finding.** It must come from this change, have a clear trigger and a wrong result, survive a second look at the code, and be fixable in this PR.
4. **Reports, then offers to fix** the blocking items.

| Rule file | Loaded when |
| --- | --- |
| `SKILL.md` | Always: correctness, access control, secrets, error handling, breaking API changes, tests, documentation and more |
| `rules/python.md` | A `.py` file changed |
| `rules/data.md` | The changed files use a database, cache or migration |
| `rules/genai.md` | The changed files call a model, retrieve documents or run agents |

## What you get back

- **Must fix:** 🔴 blocker and 🟠 high findings, each with file, line, impact and fix
- **Suggestions:** 🟡 medium and 🔵 low, seven at most
- **Requirement gaps:** when you pass ticket text
- **Pre-existing:** serious older problems, kept apart from yours
- **What's good:** up to three decisions worth keeping
- **Coverage:** what was reviewed, what was not, and which tests were run

There is no score and no approval. A person still decides.

An invented example of one finding:

> ### 🔴 BLOCKER [Vulnerability] Invoice lookup ignores the tenant
> `app/api/invoices.py:42`
>
> **Problem:** the query filters by `invoice_id` only, so any signed-in user can read another tenant's invoice.
>
> **Impact:** client data leaks between tenants.
>
> **Fix:** add `Invoice.tenant_id == user.tenant_id` to the filter, and return 404 when nothing matches.

## Set rules for your own repo

Add a `REVIEW.md` at the root of the project being reviewed. It is read from the base branch, so a PR cannot loosen its own review. Where it conflicts with the skill, it wins. The first 5,000 characters are used.

```markdown
# Review instructions
- Every query on client data must filter by tenant_id. A missing filter is a BLOCKER.
- Errors use the ApiError envelope in app/core/errors.py.
- Do not review evals/results/ or app/static/.
```

## Change or add rules

- **Edit a rule:** change the matching file in `.claude/skills/pr-review/rules/`.
- **Add a stack:** add a rule file, then add a line to the `RULES` part of `scripts/scope.sh` that says when to load it.

After changing the script, run `bash tests/test_scope.sh`.

Keep each rule specific. "Wrong join key that drops or duplicates rows" is useful; "incorrect joins" is not.

## Limits

- **Base branch:** found automatically only if it is `development`, `develop`, `main` or `master` on `origin`. Otherwise, pass it.
- **Not reviewed:** lock files, generated files, binaries and data files with very long diffs. The script lists them as skipped (the first 30, then a count and the command that shows the rest).
- **Very large PRs:** past 8 batches, it recommends splitting the PR.
- **Not covered yet:** Docker, CI and deployment checks, and Node.js-specific rules.

## Status

The script is tested automatically on Linux, macOS and Windows (Git Bash) whenever this repo changes. It was also run on 292 merged changes from two public Python backends, on Linux. Every changed file was either included or listed as skipped.

These tests cover the script, not the review itself. Review quality has not been measured. Before relying on it, try it on past PRs where you already know the bugs.

## Files

| Path | What it is |
| --- | --- |
| `.claude/skills/pr-review/SKILL.md` | The review instructions |
| `.claude/skills/pr-review/scripts/scope.sh` | Collects the change and picks the rule files |
| `.claude/skills/pr-review/rules/` | Python, data and GenAI rules |
| `.claude/skills/pr-review/.gitattributes` | Keeps the script working on Windows checkouts |
| `tests/test_scope.sh` | Checks the script |
| `.github/workflows/test.yml` | Runs those checks on Linux, macOS and Windows |
