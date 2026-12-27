#!/usr/bin/env bash
# Scopes a pre-PR review: picks the base, lists what changed, names the rule files to load, prints the diff.
# Usage: scope.sh [base-branch]      Changes nothing except refreshing origin's refs.
set -u
export GIT_TERMINAL_PROMPT=0 MSYS_NO_PATHCONV=1
LIMIT=24000      # diff size per result; Claude Code shows ~30,000 characters of command output inline
BIG_DATA=20000   # data files with a longer diff than this are skipped and listed

stop() { echo "STOP: $1"; exit 0; }
g() { git -c core.quotePath=false -c color.ui=false "$@"; }
d() { g diff --no-ext-diff "$@"; }   # ignore a custom diff tool in the user's git config
list() { local max=$1 all=$2; shift 2; printf '  %s\n' "${@:1:$max}"; [ $# -le "$max" ] || echo "  ... and $(($# - max)) more; full list: $all"; }

ROOT=$(git rev-parse --show-toplevel 2>/dev/null) || stop "not inside a git repository."
cd "$ROOT" || stop "cannot open $ROOT."
g fetch --quiet origin 2>/dev/null || echo "NOTE: could not fetch origin; comparing with the last fetched refs."

# Base: the one given, or the long-lived branch with the fewest commits between it and HEAD.
BASE=""
if [ -n "${1:-}" ]; then
  case "$1" in -*) stop "'$1' is not a branch name." ;; esac
  for r in "origin/$1" "$1"; do
    git rev-parse -q --verify "$r^{commit}" >/dev/null 2>&1 && { BASE=$r; break; }
  done
  [ -n "$BASE" ] || stop "base branch '$1' not found."
else
  fewest=""
  for b in development develop main master; do
    git rev-parse -q --verify "origin/$b^{commit}" >/dev/null 2>&1 || continue
    n=$(git rev-list --count "origin/$b..HEAD")
    if [ -z "$fewest" ] || [ "$n" -lt "$fewest" ]; then fewest=$n; BASE="origin/$b"; fi
  done
  [ -n "$BASE" ] || stop "none of development, develop, main or master exists on origin. Pass the base branch."
fi
MB=$(git merge-base "$BASE" HEAD 2>/dev/null) || stop "no common commit with $BASE (shallow clone?)."

is_noise() {
  case "/$1" in
    *.lock|*-lock.json|*-lock.yaml|*.min.js|*.min.css|*.map|*.snap) return 0 ;;
    */node_modules/*|*/dist/*|*/snapshots/*|*/__snapshots__/*|*/__pycache__/*) return 0 ;;
  esac
  return 1
}
is_data() { case "$1" in *.json|*.jsonl|*.jsonlines|*.csv|*.tsv|*.txt|*.xml|*.svg|*.ipynb|*.html) return 0 ;; esac; return 1; }

# Changed files with diff sizes. Compares the merge-base with the working tree, so uncommitted edits count.
sizes=$(d "$MB" | LC_ALL=C awk '/^diff --git /{if(n)print s; n=1; s=0}{s+=length($0)+1}END{if(n)print s}')
KEEP=(); OLD=(); BYTES=(); SKIPPED=(); lines=0; i=0
while IFS= read -r -d '' rec; do
  add=${rec%%$'\t'*}; rest=${rec#*$'\t'}; del=${rest%%$'\t'*}; path=${rest#*$'\t'}; old=""
  if [ -z "$path" ]; then IFS= read -r -d '' old; IFS= read -r -d '' path; fi   # rename: old and new follow
  i=$((i+1)); size=$(sed -n "${i}p" <<<"$sizes"); size=${size:-0}
  if is_noise "$path"; then SKIPPED+=("$path (generated or lock file)")
  elif [ "$add" = "-" ]; then SKIPPED+=("$path (binary)")
  elif is_data "$path" && [ "$size" -gt "$BIG_DATA" ]; then SKIPPED+=("$path (large data file)")
  else KEEP+=("$path"); OLD+=("$old"); BYTES+=("$size"); lines=$((lines+add+del)); fi
done < <(d --numstat -z "$MB")

UNTRACKED=()
while IFS= read -r -d '' path; do is_noise "$path" || UNTRACKED+=("$path"); done < <(g ls-files --others --exclude-standard -z)

[ $((${#KEEP[@]} + ${#SKIPPED[@]} + ${#UNTRACKED[@]})) -gt 0 ] || stop "no changes against $BASE, committed or not."

# Rule files, chosen from the changed files' paths, imports and calls.
LIVE=()
for f in ${KEEP[@]+"${KEEP[@]}"} ${UNTRACKED[@]+"${UNTRACKED[@]}"}; do [ -f "$f" ] && LIVE+=("$f"); done
paths=$(printf '%s\n' ${KEEP[@]+"${KEEP[@]}"} ${UNTRACKED[@]+"${UNTRACKED[@]}"})
CODE=()
for f in ${LIVE[@]+"${LIVE[@]}"}; do case "$f" in *.py|*.ts|*.js|*.mjs|*.cjs|*.sql) CODE+=("$f") ;; esac; done
path_has() { grep -qiE "$1" <<<"$paths"; }
code_has() { [ ${#CODE[@]} -gt 0 ] && grep -qE "$1" -- "${CODE[@]}"; }
imports() { code_has "(^[[:space:]]*(from|import)[[:space:]]|[[:space:]]from[[:space:]]+['\"]|require\()[^#]*\b($1)"; }

RULES=""
path_has '\.py$' && RULES="$RULES rules/python.md"
if path_has '(^|/)(migrations?|alembic|repositor(y|ies))/|\.sql$|schema\.prisma$' ||
   imports 'sqlalchemy|sqlmodel|alembic|asyncpg|psycopg|pyodbc|aioodbc|pymssql|aiosqlite|redis|pymongo|motor|prisma|typeorm|sequelize|knex|mssql|ioredis|mongoose|azure\.cosmos' ||
   code_has '\b(SELECT .+ FROM|INSERT INTO|DELETE FROM|UPDATE .+ SET)\b|\b(session|cursor)\.(exec|execute|query|commit|scalars?)\('
then RULES="$RULES rules/data.md"; fi
if path_has '(^|/)(prompts?|agents?)/|\.(prompty|prompt)$' ||
   imports 'openai|azure[./]ai|azure[./]search|langchain|langgraph|llama_index|semantic_kernel|autogen|agent_framework|crewai|anthropic|litellm|mcp|fastmcp|modelcontextprotocol|tiktoken|ragas|deepeval|langfuse' ||
   code_has 'chat\.completions|embeddings\.create|responses\.(create|parse)\('
then RULES="$RULES rules/genai.md"; fi

ncommits=$(git rev-list --count "$MB..HEAD")
[ -n "$(git status --porcelain --untracked-files=no)" ] && dirty=yes || dirty=no
echo "BASE: $BASE   MERGE-BASE: ${MB:0:12}   BRANCH: $(git rev-parse --abbrev-ref HEAD)"
echo "COMMITS: $ncommits   UNCOMMITTED EDITS: $dirty   FILES TO REVIEW: ${#KEEP[@]} ($lines changed lines) + ${#UNTRACKED[@]} untracked"
g log --format='  %h %s' "$MB..HEAD" | cut -c1-120 | head -20
echo "RULES:${RULES:- none}"
if [ ${#SKIPPED[@]} -gt 0 ]; then echo "SKIPPED (${#SKIPPED[@]}):"; list 30 "git diff --name-only ${MB:0:12}" "${SKIPPED[@]}"; fi
if [ ${#UNTRACKED[@]} -gt 0 ]; then echo "UNTRACKED (${#UNTRACKED[@]}):"; list 50 "git ls-files --others --exclude-standard" "${UNTRACKED[@]}"; fi
if review=$(git show "$BASE:REVIEW.md" 2>/dev/null); then echo "--- REVIEW.md from $BASE ---"; printf '%s\n' "${review:0:5000}"; echo "--- end of REVIEW.md ---"; fi

[ ${#KEEP[@]} -gt 0 ] || exit 0
total=0; for b in "${BYTES[@]}"; do total=$((total+b)); done
if [ "$total" -le "$LIMIT" ]; then
  renamed=(); for f in "${OLD[@]}"; do [ -n "$f" ] && renamed+=("$f"); done   # both names, or git shows a rename as a new file
  echo "DIFF:"; d "$MB" -- "${KEEP[@]}" ${renamed[@]+"${renamed[@]}"}; exit 0
fi
echo "DIFF IN BATCHES ($total characters): run  git diff --no-ext-diff ${MB:0:12} -- <paths>  for each batch."
n=0; sum=0; batch=""
flush() { [ -n "$batch" ] && { n=$((n+1)); echo "BATCH $n ($sum characters):$batch"; }; sum=0; batch=""; }
for i in "${!KEEP[@]}"; do
  [ $((sum + BYTES[i])) -gt "$LIMIT" ] && flush
  sum=$((sum + BYTES[i])); batch="$batch $(printf '%q' "${KEEP[i]}")"
  [ -n "${OLD[i]}" ] && batch="$batch $(printf '%q' "${OLD[i]}")"
done
flush
