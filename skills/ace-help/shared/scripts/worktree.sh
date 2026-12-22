#!/usr/bin/env bash
# Opens a clean working directory (in place or a temporary git worktree) and closes temporary worktrees.
# Usage:
#   worktree.sh open --default [--remote origin] [--no-fetch]
#   worktree.sh open --branch BRANCH [--remote origin] [--fetch-ref REF] [--no-fetch]
#   worktree.sh archive BRANCH [--remote origin]
#   worktree.sh close PATH
# Prints JSON:
#   open:           {"path":"...","temporary":true|false,"branch":"...","detached":true|false}
#   archive:        {"archived":true|false,"archive_branch":"...","sha":"...","local_archive_branch":"..."}
#   close:          {"removed":"..."}
# Needs git and bash.
# Exit 0 on success, 2 on bad input, 1 on git failure.
set -euo pipefail

usage() {
  sed -n '2,/^set -euo/p' "$0" | sed '$d'
}

die_usage() {
  echo "error: $1" >&2
  usage >&2
  exit 2
}

json_escape() {
  printf '%s' "$1" | awk '
    BEGIN { ORS = "" }
    {
      gsub(/\\/, "\\\\")
      gsub(/"/, "\\\"")
      gsub(/\t/, "\\t")
      gsub(/\r/, "\\r")
      if (NR > 1) printf "\\n"
      printf "%s", $0
    }
  '
}

repo_root=$(git rev-parse --show-toplevel 2>/dev/null) || die_usage "not inside a git repository"

resolve_default_branch() {
  local remote=$1
  local sym
  sym=$(git symbolic-ref --short "refs/remotes/${remote}/HEAD" 2>/dev/null || true)
  if [ -n "$sym" ]; then
    printf '%s' "${sym#"${remote}/"}"
    return
  fi
  local cand
  for cand in main master; do
    if git rev-parse -q --verify "refs/remotes/${remote}/${cand}" >/dev/null 2>&1 \
      || git rev-parse -q --verify "refs/heads/${cand}" >/dev/null 2>&1; then
      printf '%s' "$cand"
      return
    fi
  done
  die_usage "could not detect default branch"
}

branch_checked_out_anywhere() {
  local target_ref="refs/heads/$1"
  git worktree list --porcelain | awk -v ref="$target_ref" '
    $1 == "branch" && $2 == ref { found = 1 }
    END { exit(found ? 0 : 1) }
  '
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
    mode=""
    branch=""
    remote="origin"
    fetch_ref=""
    no_fetch=0
    while [ "$#" -gt 0 ]; do
      case "$1" in
        --default) mode="default"; shift ;;
        --branch) [ "$#" -ge 2 ] || die_usage "missing value for --branch"; mode="branch"; branch=$2; shift 2 ;;
        --remote) [ "$#" -ge 2 ] || die_usage "missing value for --remote"; remote=$2; shift 2 ;;
        --fetch-ref) [ "$#" -ge 2 ] || die_usage "missing value for --fetch-ref"; fetch_ref=$2; shift 2 ;;
        --no-fetch) no_fetch=1; shift ;;
        -h|--help) usage; exit 0 ;;
        *) die_usage "unknown option '$1'" ;;
      esac
    done
    [ -n "$mode" ] || die_usage "specify --default or --branch BRANCH"

    has_remote=0
    if git remote get-url "$remote" >/dev/null 2>&1; then
      has_remote=1
    fi

    if [ "$mode" = "default" ]; then
      branch=$(resolve_default_branch "$remote")
    fi

    # Resolve the commit to open.
    remote_ref="refs/remotes/${remote}/${branch}"
    target_ref=""
    if [ "$no_fetch" -eq 0 ] && [ "$has_remote" -eq 1 ]; then
      if [ -n "$fetch_ref" ]; then
        # A fork's branch may not exist on this remote, so this fetch may fail.
        git fetch -q "$remote" "+refs/heads/${branch}:${remote_ref}" >/dev/null 2>&1 || true
        git fetch -q "$remote" "$fetch_ref" >/dev/null
        target_ref=$(git rev-parse "FETCH_HEAD^{commit}")
      else
        git fetch -q "$remote" "+refs/heads/${branch}:${remote_ref}" >/dev/null
        target_ref=$remote_ref
      fi
    elif git rev-parse -q --verify "${remote_ref}^{commit}" >/dev/null 2>&1; then
      target_ref=$remote_ref
    elif git rev-parse -q --verify "refs/heads/${branch}^{commit}" >/dev/null 2>&1; then
      target_ref="refs/heads/${branch}"
    else
      die_usage "branch '$branch' not found locally or on '$remote'"
    fi
    target_sha=$(git rev-parse "${target_ref}^{commit}")

    # own=1 when the target is this repo's own branch, not a fork's ref that shares its name.
    # Only then may a local branch of that name move to the target.
    own=0
    remote_sha=$(git rev-parse -q --verify "${remote_ref}^{commit}" 2>/dev/null || true)
    if [ -z "$fetch_ref" ]; then
      own=1
    elif [ -n "$remote_sha" ] && [ "$remote_sha" = "$target_sha" ]; then
      own=1
      target_ref=$remote_ref # same commit; starting from the remote branch sets an upstream
    fi

    current_branch=$(git symbolic-ref --short HEAD 2>/dev/null || true)
    dirty=$(git status --porcelain)

    # Work in place when already on the target branch with a clean tree and no diverging history.
    if [ "$current_branch" = "$branch" ] && [ -z "$dirty" ]; then
      in_place=0
      if [ "$(git rev-parse HEAD)" = "$target_sha" ]; then
        in_place=1
      elif [ "$mode" = "branch" ] && [ "$own" -eq 1 ] && git merge-base --is-ancestor "$target_sha" HEAD; then
        in_place=1 # only unpushed local commits on top
      elif [ "$own" -eq 1 ] && git merge-base --is-ancestor HEAD "$target_sha"; then
        git merge -q --ff-only "$target_sha" >/dev/null
        in_place=1
      fi
      if [ "$in_place" -eq 1 ]; then
        printf '{"path":"%s","temporary":false,"branch":"%s","detached":false}\n' \
          "$(json_escape "$repo_root")" "$(json_escape "$branch")"
        exit 0
      fi
    fi

    # Otherwise open a temporary worktree so the caller's workspace stays untouched.
    # Never reset a local branch: reuse it when it matches, fast-forward it only when it is
    # this repo's branch and has no commits the target lacks, else detach.
    wt_dir=$(mktemp -d "${TMPDIR:-/tmp}/ace-wt-XXXXXX")
    detached=true
    if [ "$mode" = "branch" ] && ! branch_checked_out_anywhere "$branch"; then
      local_sha=$(git rev-parse -q --verify "refs/heads/${branch}^{commit}" 2>/dev/null || true)
      if [ -z "$local_sha" ]; then
        git worktree add -q -b "$branch" "$wt_dir" "$target_ref"
        detached=false
      elif [ "$local_sha" = "$target_sha" ]; then
        git worktree add -q "$wt_dir" "$branch"
        detached=false
      elif [ "$own" -eq 1 ] && git merge-base --is-ancestor "$local_sha" "$target_sha"; then
        git worktree add -q -B "$branch" "$wt_dir" "$target_ref"
        detached=false
      fi
    fi
    if [ "$detached" = true ]; then
      git worktree add -q --detach "$wt_dir" "$target_ref"
    fi

    wt_real=$(cd "$wt_dir" && pwd -P)
    printf '{"path":"%s","temporary":true,"branch":"%s","detached":%s}\n' \
      "$(json_escape "$wt_real")" "$(json_escape "$branch")" "$detached"
    ;;
  archive)
    [ "$#" -ge 1 ] || die_usage "archive requires BRANCH"
    branch=$1; shift
    remote="origin"
    while [ "$#" -gt 0 ]; do
      case "$1" in
        --remote) [ "$#" -ge 2 ] || die_usage "missing value for --remote"; remote=$2; shift 2 ;;
        -h|--help) usage; exit 0 ;;
        *) die_usage "unknown option '$1'" ;;
      esac
    done
    git check-ref-format --branch "$branch" >/dev/null 2>&1 || die_usage "invalid branch name '$branch'"
    stamp=$(date -u +%Y%m%dT%H%M%SZ)
    # Rename a local branch of an earlier try, also when a kept worktree has it checked out.
    local_archive=""
    if git rev-parse -q --verify "refs/heads/${branch}" >/dev/null; then
      local_archive="${branch}-old-${stamp}"
      if git rev-parse -q --verify "refs/heads/${local_archive}" >/dev/null; then local_archive="${local_archive}-$$"; fi
      git branch -m "$branch" "$local_archive"
    fi
    remote_sha=$(git ls-remote --heads "$remote" "refs/heads/${branch}" | awk 'NR == 1 { print $1 }')
    if [ -z "$remote_sha" ]; then
      printf '{"archived":false,"archive_branch":"","sha":"","local_archive_branch":"%s"}\n' "$(json_escape "$local_archive")"
      exit 0
    fi
    archive_branch="${branch}-old-${stamp}"
    if [ -n "$(git ls-remote --heads "$remote" "refs/heads/${archive_branch}")" ]; then
      archive_branch="${archive_branch}-$$"
      [ -z "$(git ls-remote --heads "$remote" "refs/heads/${archive_branch}")" ] || die_usage "archive branch '$archive_branch' already exists"
    fi
    git fetch -q "$remote" "refs/heads/${branch}" >/dev/null
    fetched_sha=$(git rev-parse "FETCH_HEAD^{commit}")
    [ "$fetched_sha" = "$remote_sha" ] || die_usage "remote branch '$branch' moved during archive"
    git push -q "$remote" "${remote_sha}:refs/heads/${archive_branch}" >/dev/null
    archive_sha=$(git ls-remote --heads "$remote" "refs/heads/${archive_branch}" | awk 'NR == 1 { print $1 }')
    [ "$archive_sha" = "$remote_sha" ] || die_usage "archive verification failed for '$archive_branch'"
    git push -q "$remote" --force-with-lease="refs/heads/${branch}:${remote_sha}" ":refs/heads/${branch}" >/dev/null
    printf '{"archived":true,"archive_branch":"%s","sha":"%s","local_archive_branch":"%s"}\n' \
      "$(json_escape "$archive_branch")" "$(json_escape "$remote_sha")" "$(json_escape "$local_archive")"
    ;;
  close)
    [ "$#" -eq 1 ] || die_usage "close requires PATH"
    target=$1
    [ -d "$target" ] || die_usage "worktree path '$target' does not exist"
    target_real=$(cd "$target" && pwd -P)
    # The main worktree is the first one listed, also when this runs inside a temporary worktree.
    main_wt=$(git worktree list --porcelain | sed -n '1s/^worktree //p')
    main_real=$(cd "$main_wt" && pwd -P)
    [ "$target_real" != "$main_real" ] || die_usage "refusing to remove the main worktree"

    # Verify the path is a registered secondary worktree before removing.
    registered=0
    while IFS= read -r line; do
      case "$line" in
        "worktree "*)
          wt_path=${line#worktree }
          if [ -d "$wt_path" ]; then
            wt_path_real=$(cd "$wt_path" && pwd -P)
            if [ "$wt_path_real" = "$target_real" ]; then
              registered=1
              break
            fi
          fi
          ;;
      esac
    done < <(git worktree list --porcelain)

    [ "$registered" -eq 1 ] || die_usage "'$target' is not a registered git worktree"
    git -C "$main_real" worktree remove --force "$target_real" >/dev/null
    printf '{"removed":"%s"}\n' "$(json_escape "$target_real")"
    ;;
  *)
    die_usage "unknown subcommand '$cmd'"
    ;;
esac
