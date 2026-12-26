#!/usr/bin/env bash

# git post-checkout hook: allows a fresh worktree's .envrc when another worktree of the same repo
# already has an identical one allowed. Git does not tell the hook which worktree it forked from.

# A null previous HEAD marks a fresh checkout (worktree add, clone); plain checkouts are skipped.
[[ $1 =~ ^0+$ ]] || exit 0
[[ -f .envrc ]] || exit 0

self=$(pwd -P)

while IFS= read -r line; do
	[[ $line == worktree\ * ]] || continue
	worktree=${line#worktree }
	[[ $worktree != "$self" ]] || continue
	cmp -s .envrc "$worktree/.envrc" || continue

	# direnv's AllowStatus: 0 is allowed, 1 not allowed, 2 denied.
	allowed=$(cd "$worktree" && direnv status --json | jq -r '.state.foundRC.allowed // empty')
	if [[ $allowed == 0 ]]; then
		direnv allow .
		exit 0
	fi
done < <(git worktree list --porcelain)
