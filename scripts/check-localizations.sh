#!/bin/sh
# Maintainer check, run from the repository's top level:
#   sh scripts/check-localizations.sh
# For every localization under skills/context-kit/baseline/ it confirms that
#   - its VERSION equals baseline/VERSION,
#   - it has the same files as en/,
#   - each file carries the same markings as its en/ counterpart, in the same order
#     (the comment markings and the names of the fill and adjust markings).
# A baseline change that is not mirrored in a localization fails here even when
# the version files agree.
base=skills/context-kit/baseline
[ -d "$base/en" ] || { echo "run from the repository's top level" >&2; exit 2; }
want=$(cat "$base/VERSION")
status=0

markings() {
	grep -oE '<!-- (id|if|variant):[^>]*-->|<!-- /(if|variant) -->|<!-- context-kit:workflow:(start|end) -->|\{\{(fill|adjust):[a-z-]+' "$1"
}

for dir in "$base"/*/; do
	lang=$(basename "$dir")
	[ "$lang" = en ] && continue
	have=$(cat "$dir/VERSION" 2>/dev/null)
	if [ "$have" != "$want" ]; then
		echo "FAIL $lang: VERSION is '$have', baseline is '$want'"
		status=1
	fi
	for file in $(cd "$base/en" && find . -type f | sort); do
		if [ ! -f "$dir/$file" ]; then
			echo "FAIL $lang: missing $file"
			status=1
			continue
		fi
		if [ "$(markings "$base/en/$file")" != "$(markings "$dir/$file")" ]; then
			echo "FAIL $lang: markings differ in $file"
			status=1
		fi
	done
	for file in $(cd "$dir" && find . -type f ! -name VERSION | sort); do
		[ -f "$base/en/$file" ] || { echo "FAIL $lang: $file has no counterpart in en/"; status=1; }
	done
done
[ "$status" -eq 0 ] && echo "localizations match baseline $want"
exit "$status"
