#!/usr/bin/env bash

# Renders the Claude Code status line from the session JSON on stdin.

RESET=$'\033[0m'
DIM=$'\033[2m'
GREEN=$'\033[32m'
YELLOW=$'\033[33m'
RED=$'\033[31m'
BLUE=$'\033[34m'
MAGENTA=$'\033[35m'
CYAN=$'\033[36m'

GLYPH_MODEL='󰚩'
GLYPH_FIVE_HOUR='󰥔'
GLYPH_SEVEN_DAY='󰸗'
GLYPH_BRANCH=''
GLYPH_WORKTREE='󰙅'

BAR_WIDTH=10
BAR_FULL='█'
BAR_TRACK='─'
# Indexed by eighths of a cell to fill; index 0 is unused.
BAR_PARTIAL=('' '▏' '▎' '▍' '▌' '▋' '▊' '▉')

input=$(cat)

# Thresholds are shared by the context bar and the rate-limit segments.
color_for() {
	local pct=$1
	if ((pct < 50)); then
		printf '%s' "$GREEN"
	elif ((pct < 80)); then
		printf '%s' "$YELLOW"
	else
		printf '%s' "$RED"
	fi
}

# Fill resolves to eighths of a cell so low percentages still register. Emits its own colors
# because the track is dim while the fill carries the threshold color.
bar_for() {
	local pct=$1
	local eighths=$((pct * BAR_WIDTH * 8 / 100))
	((eighths > BAR_WIDTH * 8)) && eighths=$((BAR_WIDTH * 8))
	local full=$((eighths / 8)) rest=$((eighths % 8))
	local used=$full fill='' track='' i
	for ((i = 0; i < full; i++)); do
		fill+=$BAR_FULL
	done
	if ((rest > 0)); then
		fill+=${BAR_PARTIAL[rest]}
		used=$((used + 1))
	fi
	for ((i = used; i < BAR_WIDTH; i++)); do
		track+=$BAR_TRACK
	done
	printf '%s%s%s%s%s%s' "$(color_for "$pct")" "$fill" "$RESET" "$DIM" "$track" "$RESET"
}

format_tokens() {
	local n=$1
	if ((n >= 1000)); then
		printf '%dk' $(((n + 500) / 1000))
	else
		printf '%d' "$n"
	fi
}

# `resets_at` is Unix epoch seconds; render the distance to it, coarsest unit first.
format_until() {
	local target=$1 delta days hours minutes
	delta=$((target - $(date +%s)))
	((delta < 0)) && delta=0
	days=$((delta / 86400))
	hours=$((delta % 86400 / 3600))
	minutes=$((delta % 3600 / 60))
	if ((days > 0)); then
		printf '%dd' "$days"
	elif ((hours > 0)); then
		printf '%dh%02dm' "$hours" "$minutes"
	else
		printf '%dm' "$minutes"
	fi
}

model_segment() {
	local model effort
	model=$(jq -r '.model.display_name // empty' <<<"$input")
	[[ -n $model ]] || return 0
	printf '%s%s %s%s' "$MAGENTA" "$GLYPH_MODEL" "$model" "$RESET"

	# Absent for models that do not support effort levels.
	effort=$(jq -r '.effort.level // empty' <<<"$input")
	[[ -n $effort ]] || return 0
	printf ' %s%s%s' "$DIM" "$effort" "$RESET"
}

context_segment() {
	local pct used size color
	pct=$(jq -r '(.context_window.used_percentage // 0) | floor' <<<"$input")
	used=$(jq -r '.context_window.total_input_tokens // 0' <<<"$input")
	size=$(jq -r '.context_window.context_window_size // 0' <<<"$input")
	((size > 0)) || return 0
	color=$(color_for "$pct")
	printf '%s %s%d%%%s %s(%s/%s)%s' \
		"$(bar_for "$pct")" "$color" "$pct" "$RESET" \
		"$DIM" "$(format_tokens "$used")" "$(format_tokens "$size")" "$RESET"
}

# Absent for non-subscription plans and until the first API response of a session; each window
# can also be absent on its own, so a missing one drops its segment rather than reporting 0%.
rate_limit_segment() {
	local window=$1 glyph=$2 label=$3 pct resets color
	pct=$(jq -r --arg w "$window" '.rate_limits[$w].used_percentage // empty' <<<"$input")
	[[ -n $pct ]] || return 0
	pct=${pct%%.*}
	color=$(color_for "$pct")
	printf '%s%s %s %d%%%s' "$color" "$glyph" "$label" "$pct" "$RESET"

	resets=$(jq -r --arg w "$window" '.rate_limits[$w].resets_at // empty' <<<"$input")
	[[ -n $resets ]] || return 0
	printf ' %s·%s%s' "$DIM" "$(format_until "$resets")" "$RESET"
}

dir=$(jq -r '.workspace.current_dir // .cwd // empty' <<<"$input")

# Shortens every component but the last to its first character: ~/Workspace/nix-config → ~/W/nix-config.
directory_segment() {
	[[ -n $dir ]] || return 0
	local path=$dir short='' part
	[[ $path == "$HOME" || $path == "$HOME"/* ]] && path="~${path#"$HOME"}"
	IFS=/ read -ra parts <<<"$path"
	for part in "${parts[@]:0:${#parts[@]}-1}"; do
		short+="${part:0:1}/"
	done
	short+=${parts[-1]}
	printf '%s%s%s' "$BLUE" "$short" "$RESET"
}

# Without optional locks, so parallel sessions never contend for a worktree's index.lock.
git_segment() {
	[[ -n $dir ]] || return 0
	local status git_dir common_dir
	status=$(git -C "$dir" --no-optional-locks status --porcelain=v2 --branch 2>/dev/null) || return 0
	{
		read -r git_dir
		read -r common_dir
	} < <(git -C "$dir" rev-parse --path-format=absolute --git-dir --git-common-dir)

	local line head='' oid='' ahead=0 behind=0 staged=0 modified=0 untracked=0 conflicted=0 xy
	while IFS= read -r line; do
		case $line in
		'# branch.head '*) head=${line#'# branch.head '} ;;
		'# branch.oid '*) oid=${line#'# branch.oid '} ;;
		'# branch.ab '*) read -r _ _ ahead behind <<<"$line" ;;
		[12]' '*)
			xy=${line:2:2}
			[[ ${xy:0:1} != . ]] && staged=$((staged + 1))
			[[ ${xy:1:1} != . ]] && modified=$((modified + 1))
			;;
		'u '*) conflicted=$((conflicted + 1)) ;;
		'? '*) untracked=$((untracked + 1)) ;;
		esac
	done <<<"$status"
	ahead=${ahead#+}
	behind=${behind#-}
	[[ $head == '(detached)' ]] && head=${oid:0:7}

	[[ $git_dir != "$common_dir" ]] && printf '%s%s%s ' "$CYAN" "$GLYPH_WORKTREE" "$RESET"
	printf '%s%s %s%s' "$MAGENTA" "$GLYPH_BRANCH" "$head" "$RESET"
	((ahead > 0)) && printf ' %s⇡%d%s' "$CYAN" "$ahead" "$RESET"
	((behind > 0)) && printf ' %s⇣%d%s' "$CYAN" "$behind" "$RESET"
	((conflicted > 0)) && printf ' %s!%d%s' "$RED" "$conflicted" "$RESET"
	((staged > 0)) && printf ' %s+%d%s' "$GREEN" "$staged" "$RESET"
	((modified > 0)) && printf ' %s~%d%s' "$YELLOW" "$modified" "$RESET"
	((untracked > 0)) && printf ' %s?%d%s' "$DIM" "$untracked" "$RESET"
	return 0
}

join_segments() {
	local line='' segment
	for segment in "$@"; do
		[[ -n $segment ]] || continue
		[[ -n $line ]] && line+='  '
		line+=$segment
	done
	printf '%s\n' "$line"
}

join_segments \
	"$(model_segment)" \
	"$(context_segment)" \
	"$(rate_limit_segment five_hour "$GLYPH_FIVE_HOUR" 5h)" \
	"$(rate_limit_segment seven_day "$GLYPH_SEVEN_DAY" 7d)"
join_segments \
	"$(directory_segment)" \
	"$(git_segment)"
