#!/usr/bin/env bash
# Writes comments, description blocks, review thread replies, and new pull requests on GitHub.
# Usage:
#   pr-write.sh open (--title TEXT | --title-file FILE) --body-file FILE [--repo OWNER/NAME] [--label LABEL]... [--draft|--ready] [--dry-run]
#   pr-write.sh comment NUMBER [--repo OWNER/NAME] [--marker NAME] --body-file FILE [--dry-run]
#   pr-write.sh edit-description NUMBER [--repo OWNER/NAME] --marker NAME --body-file FILE [--from-body FILE] [--dry-run]
#   pr-write.sh reply-thread THREAD_ID --body-file FILE [--resolve] [--dry-run]
# Use --body-file - to read the body from stdin.
# Needs gh (authenticated) and jq (plus git for open).
# Exit 0 on success, 2 on bad input, 1 on command failure.
set -euo pipefail

usage() {
  sed -n '2,/^set -euo/p' "$0" | sed '$d'
}

die_usage() {
  echo "error: $1" >&2
  usage >&2
  exit 2
}

validate_number() {
  case "$1" in
    ''|*[!0-9]*) die_usage "expected numeric pull request number, got '$1'" ;;
  esac
}

validate_repo() {
  case "$1" in
    ''|*/*/*) die_usage "invalid repo '$1'" ;;
    */*)
      printf '%s' "$1" | grep -Eq '^[A-Za-z0-9._-]+/[A-Za-z0-9._-]+$' || die_usage "invalid repo '$1'"
      ;;
    *) die_usage "invalid repo '$1'" ;;
  esac
}

validate_marker() {
  printf '%s' "$1" | grep -Eq '^[A-Za-z0-9:_,-]+$' || die_usage "invalid marker '$1'"
}

validate_thread_id() {
  printf '%s' "$1" | grep -Eq '^[A-Za-z0-9_=-]+$' || die_usage "invalid thread id '$1'"
}

validate_label() {
  local val=$1
  [ -n "$(printf '%s' "$val" | tr -d '[:space:]')" ] || die_usage "label cannot be empty"
  case "$val" in
    *$'\n'*|*$'\r'*|*$'\t'*) die_usage "invalid label '$val'" ;;
    -*) die_usage "invalid label '$val'" ;;
  esac
}

resolve_title() {
  local text=$1 file=$2 val=""
  if [ -n "$file" ]; then
    [ -r "$file" ] || die_usage "cannot read title file '$file'"
    val=$(tr -d '\r\n' < "$file")
  elif [ -n "$text" ]; then
    val=$text
  else
    die_usage "--title or --title-file is required"
  fi
  [ -n "$(printf '%s' "$val" | tr -d '[:space:]')" ] || die_usage "title cannot be empty"
  printf '%s' "$val"
}

resolve_draft_default() {
  local root config_path
  root=$(git rev-parse --show-toplevel 2>/dev/null || pwd)
  config_path="${root}/ace/config.json"
  if [ -f "$config_path" ]; then
    command -v jq >/dev/null 2>&1 || die_usage "jq is required to read '$config_path'"
    jq -e 'type == "object"' "$config_path" >/dev/null 2>&1 || die_usage "malformed JSON in '$config_path'"
    if jq -e '.pull_requests.draft == true' "$config_path" >/dev/null 2>&1; then
      printf '1'
      return
    fi
  fi
  printf '0'
}

tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT

resolve_body_file() {
  local src=$1
  [ -n "$src" ] || die_usage "--body-file is required"
  if [ "$src" = "-" ]; then
    cat > "$tmp/body.md"
    printf '%s' "$tmp/body.md"
  else
    [ -r "$src" ] || die_usage "cannot read body file '$src'"
    printf '%s' "$src"
  fi
}

resolve_repo() {
  local repo=$1 dry_run=$2
  if [ -n "$repo" ]; then
    validate_repo "$repo"
    printf '%s' "$repo"
  elif [ "$dry_run" -eq 1 ]; then
    printf '%s' "OWNER/REPO"
  else
    repo=$(gh repo view --json nameWithOwner --jq .nameWithOwner)
    validate_repo "$repo"
    printf '%s' "$repo"
  fi
}

print_cmd() {
  printf 'DRY-RUN:'
  local arg
  for arg in "$@"; do
    printf ' %q' "$arg"
  done
  printf '\n'
}

update_marked_block() {
  local current_file=$1 marker=$2 block_file=$3 out_file=$4
  local start_tag="<!-- ${marker} -->"
  local end_tag="<!-- /${marker} -->"
  awk -v start_tag="$start_tag" -v end_tag="$end_tag" -v block_file="$block_file" '
    BEGIN {
      has_block = 0
      block = ""
      while ((getline line < block_file) > 0) {
        sub(/\r$/, "", line)
        block = has_block ? (block "\n" line) : line
        has_block = 1
      }
      close(block_file)
      n = 0
      start_idx = 0
      end_idx = 0
    }
    {
      clean = $0
      sub(/\r$/, "", clean)
      n++
      lines[n] = clean
      if (start_idx == 0 && clean == start_tag) {
        start_idx = n
      } else if (start_idx > 0 && end_idx == 0 && clean == end_tag) {
        end_idx = n
      }
    }
    END {
      if (start_idx > 0 && end_idx > start_idx) {
        for (i = 1; i < start_idx; i++) print lines[i]
        print start_tag
        if (has_block) print block
        print end_tag
        for (i = end_idx + 1; i <= n; i++) print lines[i]
      } else {
        for (i = 1; i <= n; i++) print lines[i]
        if (n > 0) print ""
        print start_tag
        if (has_block) print block
        print end_tag
      }
    }
  ' "$current_file" > "$out_file"
}

[ "$#" -gt 0 ] || die_usage "missing subcommand"
cmd=$1
shift

case "$cmd" in
  -h|--help)
    usage
    exit 0
    ;;
  open)
    repo="" title_text="" title_file="" body_file="" draft_mode="" dry_run=0
    extra_labels=()
    while [ "$#" -gt 0 ]; do
      case "$1" in
        --repo) [ "$#" -ge 2 ] || die_usage "missing value for --repo"; repo=$2; shift 2 ;;
        --title) [ "$#" -ge 2 ] || die_usage "missing value for --title"; title_text=$2; shift 2 ;;
        --title-file) [ "$#" -ge 2 ] || die_usage "missing value for --title-file"; title_file=$2; shift 2 ;;
        --body-file) [ "$#" -ge 2 ] || die_usage "missing value for --body-file"; body_file=$2; shift 2 ;;
        --label) [ "$#" -ge 2 ] || die_usage "missing value for --label"; validate_label "$2"; extra_labels+=("$2"); shift 2 ;;
        --draft) draft_mode="draft"; shift ;;
        --ready) draft_mode="ready"; shift ;;
        --dry-run) dry_run=1; shift ;;
        -h|--help) usage; exit 0 ;;
        *) die_usage "unknown option '$1'" ;;
      esac
    done
    title=$(resolve_title "$title_text" "$title_file")
    body_path=$(resolve_body_file "$body_file")
    repo=$(resolve_repo "$repo" "$dry_run")
    is_draft=0
    case "$draft_mode" in
      draft) is_draft=1 ;;
      ready) is_draft=0 ;;
      "") is_draft=$(resolve_draft_default) ;;
    esac

    labels=(ace-created)
    for l in "${extra_labels[@]+"${extra_labels[@]}"}"; do
      seen=0
      for existing in "${labels[@]}"; do
        if [ "$existing" = "$l" ]; then seen=1; break; fi
      done
      if [ "$seen" -eq 0 ]; then labels+=("$l"); fi
    done

    create_args=(gh pr create --repo "$repo" --title "$title" --body-file "$body_path")
    for l in "${labels[@]}"; do
      create_args+=(--label "$l")
    done
    if [ "$is_draft" -eq 1 ]; then
      create_args+=(--draft)
    fi

    branch=$(git symbolic-ref --short HEAD 2>/dev/null || echo "BRANCH")
    if [ "$dry_run" -eq 1 ]; then
      for l in "${labels[@]}"; do
        print_cmd gh label create "$l" --repo "$repo"
      done
      print_cmd "${create_args[@]}"
      exit 0
    fi

    have=$(gh api --paginate "/repos/${repo}/labels?per_page=100" | jq -sr '(add // []) | .[].name')
    for l in "${labels[@]}"; do
      if ! grep -F -q -x -- "$l" <<< "$have"; then
        gh label create "$l" --repo "$repo" >/dev/null
      fi
    done

    pr_url=$("${create_args[@]}" | awk 'NF { line = $0 } END { print line }')
    printf 'PR: %s\nBranch: https://github.com/%s/tree/%s\n' "$pr_url" "$repo" "$branch"
    ;;
  comment)
    [ "$#" -gt 0 ] || die_usage "missing pull request number"
    number=$1; shift
    validate_number "$number"
    repo="" marker="" body_file="" dry_run=0
    while [ "$#" -gt 0 ]; do
      case "$1" in
        --repo) [ "$#" -ge 2 ] || die_usage "missing value for --repo"; repo=$2; shift 2 ;;
        --marker) [ "$#" -ge 2 ] || die_usage "missing value for --marker"; marker=$2; shift 2 ;;
        --body-file) [ "$#" -ge 2 ] || die_usage "missing value for --body-file"; body_file=$2; shift 2 ;;
        --dry-run) dry_run=1; shift ;;
        -h|--help) usage; exit 0 ;;
        *) die_usage "unknown option '$1'" ;;
      esac
    done
    body_path=$(resolve_body_file "$body_file")
    repo=$(resolve_repo "$repo" "$dry_run")
    if [ -n "$marker" ]; then
      validate_marker "$marker"
      needle="<!-- ${marker} -->"
      if [ "$dry_run" -eq 1 ]; then
        print_cmd gh api user --jq .login
        print_cmd gh api "repos/${repo}/issues/${number}/comments" --paginate
        print_cmd gh api -X PATCH "repos/${repo}/issues/comments/COMMENT_ID" -F "body=@${body_path}"
        print_cmd gh pr comment "$number" --repo "$repo" --body-file "$body_path"
        exit 0
      fi
      # App installation tokens (GitHub Actions GITHUB_TOKEN, claude-code-action, cloud agents) return 403 on /user.
      # Then we post as a bot, so match the marker on bot comments.
      # gh prints the error body to stdout, so drop it on failure.
      viewer=$(gh api user --jq .login 2>/dev/null) || viewer=""
      existing_id=$(gh api "repos/${repo}/issues/${number}/comments" --paginate \
        | jq -sr --arg viewer "$viewer" --arg needle "$needle" \
          '(add // []) | [.[] | select(((.user.login // "") == $viewer or ($viewer == "" and .user.type == "Bot"))
            and ((.body // "") | contains($needle))) | .id] | last // empty')
      if [ -n "$existing_id" ]; then
        if gh api -X PATCH "repos/${repo}/issues/comments/${existing_id}" -F "body=@${body_path}" --jq .html_url; then
          exit 0
        fi
      fi
    fi
    if [ "$dry_run" -eq 1 ]; then
      print_cmd gh pr comment "$number" --repo "$repo" --body-file "$body_path"
      exit 0
    fi
    gh pr comment "$number" --repo "$repo" --body-file "$body_path"
    ;;
  edit-description)
    [ "$#" -gt 0 ] || die_usage "missing pull request number"
    number=$1; shift
    validate_number "$number"
    repo="" marker="" body_file="" from_body="" dry_run=0
    while [ "$#" -gt 0 ]; do
      case "$1" in
        --repo) [ "$#" -ge 2 ] || die_usage "missing value for --repo"; repo=$2; shift 2 ;;
        --marker) [ "$#" -ge 2 ] || die_usage "missing value for --marker"; marker=$2; shift 2 ;;
        --body-file) [ "$#" -ge 2 ] || die_usage "missing value for --body-file"; body_file=$2; shift 2 ;;
        --from-body) [ "$#" -ge 2 ] || die_usage "missing value for --from-body"; from_body=$2; shift 2 ;;
        --dry-run) dry_run=1; shift ;;
        -h|--help) usage; exit 0 ;;
        *) die_usage "unknown option '$1'" ;;
      esac
    done
    [ -n "$marker" ] || die_usage "--marker is required"
    validate_marker "$marker"
    body_path=$(resolve_body_file "$body_file")
    repo=$(resolve_repo "$repo" "$dry_run")
    if [ -n "$from_body" ]; then
      [ -r "$from_body" ] || die_usage "cannot read --from-body file '$from_body'"
      cp "$from_body" "$tmp/current.md"
    elif [ "$dry_run" -eq 1 ]; then
      : > "$tmp/current.md"
    else
      gh pr view "$number" --repo "$repo" --json body --jq .body > "$tmp/current.md"
    fi
    update_marked_block "$tmp/current.md" "$marker" "$body_path" "$tmp/updated.md"
    if [ "$dry_run" -eq 1 ]; then
      if [ -n "$from_body" ]; then
        cat "$tmp/updated.md"
      else
        print_cmd gh pr edit "$number" --repo "$repo" --body-file "$tmp/updated.md"
      fi
      exit 0
    fi
    gh pr edit "$number" --repo "$repo" --body-file "$tmp/updated.md"
    ;;
  reply-thread)
    [ "$#" -gt 0 ] || die_usage "missing thread id"
    thread_id=$1; shift
    validate_thread_id "$thread_id"
    body_file="" resolve=0 dry_run=0
    while [ "$#" -gt 0 ]; do
      case "$1" in
        --body-file) [ "$#" -ge 2 ] || die_usage "missing value for --body-file"; body_file=$2; shift 2 ;;
        --resolve) resolve=1; shift ;;
        --dry-run) dry_run=1; shift ;;
        -h|--help) usage; exit 0 ;;
        *) die_usage "unknown option '$1'" ;;
      esac
    done
    body_path=$(resolve_body_file "$body_file")
    reply_query='mutation($threadId: ID!, $body: String!) { addPullRequestReviewThreadReply(input: {pullRequestReviewThreadId: $threadId, body: $body}) { comment { url } } }'
    resolve_query='mutation($threadId: ID!) { resolveReviewThread(input: {threadId: $threadId}) { thread { isResolved } } }'
    if [ "$dry_run" -eq 1 ]; then
      print_cmd gh api graphql -F "threadId=${thread_id}" -F "body=@${body_path}" -f "query=${reply_query}"
      if [ "$resolve" -eq 1 ]; then
        print_cmd gh api graphql -F "threadId=${thread_id}" -f "query=${resolve_query}"
      fi
      exit 0
    fi
    gh api graphql -F "threadId=${thread_id}" -F "body=@${body_path}" -f "query=${reply_query}" \
      --jq '.data.addPullRequestReviewThreadReply.comment.url'
    if [ "$resolve" -eq 1 ]; then
      gh api graphql -F "threadId=${thread_id}" -f "query=${resolve_query}" >/dev/null
    fi
    ;;
  *)
    die_usage "unknown subcommand '$cmd'"
    ;;
esac
