#!/usr/bin/env bash

cmd=$(jq -r '.tool_input.command // empty')

deny() {
	echo "Blocked by op-guard: $1. Send op output to a file (-o), a variable (\$(op ...)) or a pipe, never to the terminal." >&2
	exit 2
}

grep -qP '(^|[^\w-])op\b' <<<"$cmd" || exit 0

grep -qE -- '--reveal\b' <<<"$cmd" && deny "--reveal prints secret values"
grep -qE -- '--no-masking\b' <<<"$cmd" && deny "--no-masking unmasks secrets in op run output"

# op read/inject print to stdout unless captured by $( ... ) or given -o/--out-file.
bare=$(sed -E 's/[$][(][[:space:]]*op\b/CAPTURED/g' <<<"$cmd")
grep -qP '(^|[^\w-])op\s+(read|inject)\b(?![^|;&]*\s(-o|--out-file)\b)(?![^;&]*\|)' <<<"$bare" &&
	deny "op read/inject without -o or capture prints secrets"

exit 0
