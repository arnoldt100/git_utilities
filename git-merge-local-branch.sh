#!/usr/bin/env bash
set -euo pipefail

usage() {
  cat <<EOF
Usage: $(basename "$0") -t <target-branch> [options]

Merge a local target branch into the current working branch without fast-forwarding (--no-ff).

Options:
  -t, --target <branch>   Local target branch to merge into current branch (required)
  -y, --yes               Skip the interactive confirmation prompt
  -d, --dry-run           Preview the Git commands without making changes
  -h, --help              Show this help message and exit

Example:
  $(basename "$0") -t main
  $(basename "$0") --target develop --yes
  $(basename "$0") --target main --dry-run
EOF
}

validate_environment() {
  local target_branch="$1"

  # Ensure we are inside a Git repository
  if ! git rev-parse --is-inside-work-tree >/dev/null 2>&1; then
    echo "Error: Not inside a Git repository." >&2
    exit 1
  fi

  # Ensure we are not in a detached HEAD state
  local current_branch
  current_branch=$(git branch --show-current)
  if [[ -z "$current_branch" ]]; then
    echo "Error: You are in a detached HEAD state. Switch to a branch first." >&2
    exit 1
  fi

  # Ensure current and target branches are different
  if [[ "$current_branch" == "$target_branch" ]]; then
    echo "Error: Current branch and target branch are both '$current_branch'." >&2
    exit 1
  fi

  # Ensure the target branch exists locally
  if ! git show-ref --verify --quiet "refs/heads/$target_branch"; then
    echo "Error: Local branch '$target_branch' does not exist." >&2
    exit 1
  fi

  # Ensure there are no uncommitted changes
  if [[ -n $(git status --porcelain) ]]; then
    echo "Error: Working tree has uncommitted changes. Commit or stash them before merging." >&2
    exit 1
  fi
}

confirm_action() {
  local current_branch="$1"
  local target_branch="$2"

  echo "Pending Action:"
  echo "  Merge '$target_branch' into current branch '$current_branch' (--no-ff)"
  echo ""
  read -r -p "Do you want to proceed? [y/N]: " response
  case "$response" in
  [yY][eE][sS] | [yY])
    return 0
    ;;
  *)
    echo "Operation canceled."
    exit 0
    ;;
  esac
}

main() {
  local target_branch=""
  local dry_run=false
  local skip_confirm=false

  # Parse short and long command-line arguments
  while [[ $# -gt 0 ]]; do
    case "$1" in
    -t | --target)
      if [[ -z "${2:-}" || "$2" == -* ]]; then
        echo "Error: Option '$1' requires a branch name argument." >&2
        usage
        exit 1
      fi
      target_branch="$2"
      shift 2
      ;;
    -y | --yes)
      skip_confirm=true
      shift
      ;;
    -d | --dry-run)
      dry_run=true
      shift
      ;;
    -h | --help)
      usage
      exit 0
      ;;
    *)
      echo "Error: Unknown option '$1'" >&2
      usage
      exit 1
      ;;
    esac
  done

  if [[ -z "$target_branch" ]]; then
    echo "Error: Target branch is required (-t / --target)." >&2
    usage
    exit 1
  fi

  validate_environment "$target_branch"

  local current_branch
  current_branch=$(git branch --show-current)

  if [[ "$dry_run" == true ]]; then
    echo "[Dry Run] Checks passed. Would execute on '$current_branch':"
    echo "  git merge --no-ff $target_branch"
    exit 0
  fi

  if [[ "$skip_confirm" == false ]]; then
    confirm_action "$current_branch" "$target_branch"
  fi

  echo "Merging '$target_branch' into '$current_branch' (--no-ff)..."
  if git merge --no-ff "$target_branch"; then
    echo "Success: Merged '$target_branch' into '$current_branch'."
  else
    echo "Merge conflict detected. Resolve conflicts manually and run 'git commit'." >&2
    exit 1
  fi
}

main "$@"
