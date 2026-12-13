#!/bin/sh
# check.sh: mechanical checks for the skills that context-kit generates
# (architectures, decisions, plans). It only reads. Run it from inside the repository.
#
# Usage: check.sh [--skills-dir DIR] [--index-signal N] [--exclude PATH]...
#   --skills-dir DIR   the directory that holds the skills. Default: the first of
#                      .claude/skills and .agents/skills (from the repository top
#                      level) that contains decisions/SKILL.md
#   --index-signal N   warn when the decisions index has more than N rows (default 40)
#   --exclude PATH     leave PATH (relative to the repository top level) out of the
#                      repository-wide searches of checks 1 and 5. Repeatable. For
#                      test fixtures and sample data that name decision files of
#                      their own
#
# Output: one line per finding, "ERROR <path>:<line> <message>" or
# "WARN <path>:<line> <message>" (":<line>" is left out where it has no meaning),
# with paths relative to the repository top level, then a summary line.
# Exit status: 0 no ERROR (WARN never fails), 1 at least one ERROR,
# 2 bad usage or no skills directory found.
#
# Checks:
#   1. Decision file names cited anywhere in the repository exist in decisions/references/
#   2. Relative markdown links in each SKILL.md and references/*.md resolve
#   3. Each index table and its references/ directory agree
#   4. Fixed tokens: file names, frontmatter, the "> Superseded" marker
#   5. Nothing outside plans/ links to a plan (WARN)
#   6. Size signals (WARN)
#
# File names with spaces are not supported; they can only cause wrong findings.

set -u

# Byte-wise matching and sorting everywhere. Characters are counted explicitly
# where it matters (see check_row_length).
LC_ALL=C
export LC_ALL

tab=$(printf '\t')
decision_name_ere='[0-9]{8}_[a-z0-9]+(-[a-z0-9]+)*\.md'

die() {
	printf 'check.sh: %s\n' "$1" >&2
	exit 2
}

usage() {
	echo "usage: check.sh [--skills-dir DIR] [--index-signal N] [--exclude PATH]..."
}

# --- arguments and setup -----------------------------------------------------

skills_dir=
index_signal=40
excludes=
newline='
'
while [ $# -gt 0 ]; do
	case $1 in
	--skills-dir)
		[ $# -ge 2 ] || die "--skills-dir needs a directory"
		skills_dir=$2
		shift 2
		;;
	--index-signal)
		[ $# -ge 2 ] || die "--index-signal needs a number"
		index_signal=$2
		shift 2
		;;
	--exclude)
		[ $# -ge 2 ] || die "--exclude needs a path"
		excludes=$excludes$2$newline
		shift 2
		;;
	-h | --help)
		usage
		exit 0
		;;
	*)
		usage >&2
		exit 2
		;;
	esac
done
case $index_signal in
'' | *[!0-9]*) die "--index-signal needs a whole number, got '$index_signal'" ;;
esac

top=$(git rev-parse --show-toplevel 2>/dev/null) || die "not inside a git repository"
top=$(cd "$top" && pwd -P) || die "cannot enter the repository top level"

# Print the path of an existing directory relative to the top level, with
# symlinks resolved (git reports files under their real path). Fails when the
# directory does not exist or is outside the repository.
repo_path() {
	rp_abs=$(cd "$1" 2>/dev/null && pwd -P) || return 1
	case $rp_abs in
	"$top") echo . ;;
	"$top"/*) echo "${rp_abs#"$top"/}" ;;
	*) return 1 ;;
	esac
}

# The context-kit package itself may be installed inside the repository. Its
# examples cite decisions of no real project, so the repository-wide searches
# leave it out. Resolved before the cd below, because $0 may be relative.
package_dir=
case $0 in
*/*) package_dir=$(repo_path "${0%/*}/..") || package_dir= ;;
esac
[ "$package_dir" = . ] && package_dir=

if [ -n "$skills_dir" ]; then
	[ -f "$skills_dir/decisions/SKILL.md" ] || die "$skills_dir has no decisions/SKILL.md"
	skills_abs=$(cd "$skills_dir" && pwd)
	cd "$top" || exit 2
else
	cd "$top" || exit 2
	for candidate in .claude/skills .agents/skills; do
		if [ -f "$candidate/decisions/SKILL.md" ]; then
			skills_dir=$candidate
			break
		fi
	done
	[ -n "$skills_dir" ] || die "no skills directory found: neither .claude/skills nor .agents/skills contains decisions/SKILL.md (use --skills-dir)"
	skills_abs=$top/$skills_dir
fi

# Each skill by its real path relative to the top level ("" when absent).
# Older repositories name the first skill "architecture".
dec=$(repo_path "$skills_abs/decisions") || die "$skills_dir/decisions is outside the repository"
arch_name=architectures
[ ! -d "$skills_abs/architectures" ] && [ -d "$skills_abs/architecture" ] && arch_name=architecture
arch=$(repo_path "$skills_abs/$arch_name") || arch=
plans=$(repo_path "$skills_abs/plans") || plans=

# --- helpers -----------------------------------------------------------------

# Run git grep over tracked and untracked-but-not-ignored text files, printing
# "path:line:match" for each match of the extended regex $1.
grep_repo() {
	gr_pattern=$1
	set -- .
	[ -n "$package_dir" ] && set -- "$@" ":(exclude)$package_dir"
	gr_ifs=$IFS
	IFS=$newline
	for gr_path in $excludes; do
		set -- "$@" ":(exclude)$gr_path"
	done
	IFS=$gr_ifs
	git grep --untracked --no-color -I -n -o -E "$gr_pattern" -- "$@"
}

# Markdown documents of a skill: references/*.md other than _template.md.
reference_docs() {
	find "$1/references" -type f -name '*.md' ! -name _template.md 2>/dev/null | sort
}

first_nonempty_line() {
	awk 'NF { sub(/\r$/, ""); print; exit }' "$1"
}

line_count() {
	awk 'END { print NR }' "$1"
}

# Print "line<TAB>target<TAB>row" for each markdown link "](target)" of a file,
# where row is 1 when the line is a table row. Text in fenced code blocks and
# inline code spans is not a link and is skipped. A link title ("...") is dropped.
list_links() {
	awk '
		{ sub(/\r$/, "") }
		/^[ \t]*(```|~~~)/ { fenced = !fenced; next }
		fenced { next }
		{
			s = $0
			gsub(/`[^`]*`/, "", s)
			row = (s ~ /^[ \t]*\|/) ? 1 : 0
			while (match(s, /][(][^)]*[)]/)) {
				target = substr(s, RSTART + 2, RLENGTH - 3)
				s = substr(s, RSTART + RLENGTH)
				sub(/^[ \t]+/, "", target)
				sub(/[ \t].*$/, "", target)
				if (target != "") print FNR "\t" target "\t" row
			}
		}' "$1"
}

# The index table of a SKILL.md: table rows that link into references/.
# Prints "line<TAB>first cell" for each row.
index_rows() {
	awk -F'|' '
		/^[ \t]*(```|~~~)/ { fenced = !fenced; next }
		fenced { next }
		/^[ \t]*\|/ && /][(](\.\/)?references\// {
			cell = $2
			gsub(/^[ \t]+|[ \t]+$/, "", cell)
			print FNR "\t" cell
		}' "$1"
}

# The references/... targets linked from the index table of a SKILL.md.
index_targets() {
	list_links "$1" | awk -F'\t' '
		$3 == 1 {
			t = $2
			sub(/#.*/, "", t)
			sub(/^\.\//, "", t)
			if (t ~ /^references\//) print t
		}'
}

# --- per-file checks ---------------------------------------------------------

# Check 2 (and the index part of check 3): relative links resolve, relative to
# the directory of the file that contains them.
check_links() {
	cl_file=$1
	cl_dir=${cl_file%/*}
	list_links "$cl_file" | while IFS=$tab read -r cl_line cl_target cl_row; do
		case $cl_target in
		'#'* | *://* | mailto:* | /* | *'<'* | *yyyymmdd*) continue ;;
		esac
		cl_path=${cl_target%%#*}
		[ -e "$cl_dir/$cl_path" ] && continue
		case $cl_file:$cl_row:$cl_path in
		*/SKILL.md:1:references/* | */SKILL.md:1:./references/*)
			echo "ERROR $cl_file:$cl_line index row links to a missing file: $cl_path" ;;
		*)
			echo "ERROR $cl_file:$cl_line broken link: $cl_path" ;;
		esac
	done
}

# Check 4: SKILL.md frontmatter has name: equal to the directory name; a missing
# metadata.context-kit-baseline is only a WARN (skills older than context-kit).
# A description longer than 1024 characters is a WARN: agents that follow the
# Agent Skills limit cut it or reject the skill. Characters are counted the
# same way as for index rows (UTF-8 continuation bytes removed first).
check_skill_frontmatter() {
	tr -d '\200-\277' < "$1" | awk -v path="$1" -v want="$2" '
		{ sub(/\r$/, "") }
		NR == 1 { if ($0 != "---") exit; next }
		$0 == "---" { closed = 1; exit }
		/^name:/ {
			name = $0
			sub(/^name:[ \t]*/, "", name)
			gsub(/["\047]|[ \t]+$/, "", name)
			name_line = NR
		}
		in_description && /^[^ \t]/ { in_description = 0 }
		in_description {
			line = $0
			gsub(/^[ \t]+|[ \t]+$/, "", line)
			if (line != "") desc_len += length(line) + (desc_len ? 1 : 0)
		}
		/^description:/ {
			in_description = 1
			desc_line = NR
			line = $0
			sub(/^description:[ \t]*[>|]?[+-]?[ \t]*/, "", line)
			desc_len = length(line)
		}
		/^metadata:/ { in_metadata = 1; next }
		in_metadata && /^[^ \t]/ { in_metadata = 0 }
		in_metadata && /^[ \t]+context-kit-baseline:/ { has_baseline = 1 }
		END {
			if (!closed) { print "ERROR " path ":1 no YAML frontmatter"; exit }
			if (!name_line)
				print "ERROR " path ":1 frontmatter has no name:"
			else if (name != want)
				print "ERROR " path ":" name_line " name \"" name "\" differs from the directory name \"" want "\""
			if (!has_baseline)
				print "WARN " path ":1 frontmatter has no metadata.context-kit-baseline"
			if (desc_len > 1024)
				print "WARN " path ":" desc_line " description has " desc_len " characters (limit: 1024)"
		}'
}

# Check 4: an architectures reference starts with frontmatter holding
# last-verified: YYYY-MM-DD and paths: with at least one list entry.
check_arch_frontmatter() {
	awk -v path="$1" '
		{ sub(/\r$/, "") }
		NR == 1 { if ($0 != "---") exit; next }
		$0 == "---" { closed = 1; exit }
		/^last-verified:/ {
			lv_line = NR
			v = $0
			sub(/^last-verified:[ \t]*/, "", v)
			gsub(/["\047 \t]/, "", v)
			lv_ok = (v ~ /^[0-9][0-9][0-9][0-9]-[0-9][0-9]-[0-9][0-9]$/)
		}
		/^paths:/ {
			in_paths = 1
			paths_line = NR
			v = $0
			sub(/^paths:[ \t]*/, "", v)
			if (v ~ /^\[[ \t]*[^] \t]/) entries++
			next
		}
		in_paths && /^[ \t]*(#|$)/ { next }
		in_paths && /^[ \t]*-[ \t]+[^ \t#]/ { entries++; next }
		in_paths { in_paths = 0 }
		END {
			if (!closed) { print "ERROR " path ":1 no YAML frontmatter (last-verified, paths)"; exit }
			if (!lv_line)
				print "ERROR " path ":1 frontmatter has no last-verified:"
			else if (!lv_ok)
				print "ERROR " path ":" lv_line " last-verified is not a YYYY-MM-DD date"
			if (!paths_line)
				print "ERROR " path ":1 frontmatter has no paths:"
			else if (!entries)
				print "ERROR " path ":" paths_line " paths: has no entries"
		}' "$1"
}

# Check 4: file names. decisions: yyyymmdd_<kebab-case-slug>.md with a plausible
# date; plans: <kebab-case-slug>.md, and a date prefix is a WARN.
check_file_name() {
	printf '%s\n' "${2##*/}" | awk -v kind="$1" -v path="$2" '
		kind == "decisions" {
			if ($0 !~ /^[0-9][0-9][0-9][0-9][0-9][0-9][0-9][0-9]_[a-z0-9]+(-[a-z0-9]+)*\.md$/) {
				print "ERROR " path " file name is not yyyymmdd_<kebab-case-slug>.md"
				exit
			}
			month = substr($0, 5, 2) + 0
			day = substr($0, 7, 2) + 0
			if (month < 1 || month > 12 || day < 1 || day > 31)
				print "ERROR " path " file name starts with " substr($0, 1, 8) ", which is not a date"
		}
		kind == "plans" {
			if ($0 !~ /^[a-z0-9]+(-[a-z0-9]+)*\.md$/)
				print "ERROR " path " file name is not <kebab-case-slug>.md"
			else if ($0 ~ /^[0-9][0-9][0-9][0-9][0-9][0-9][0-9][0-9]/)
				print "WARN " path " file name starts with a date; plans carry no dates"
		}'
}

# Check 4: the first line "> Superseded by [X](X)" or
# "> Superseded (partial) by [X](X) — ..." links to a file in the same directory.
# Any word is accepted inside the parentheses: documents written before the
# baseline carry the qualifier in their own language.
check_superseded_marker() {
	sm_target=$(printf '%s\n' "$2" | awk '
		{
			s = $0
			if (sub(/^> Superseded by /, "", s)) full = 1
			else if (!sub(/^> Superseded \([^)]*\) by /, "", s)) exit
			if (!match(s, /^\[[^]]*][(][^)]*[)]/)) exit
			text = substr(s, 2, index(s, "]") - 2)
			start = index(s, "](") + 2
			target = substr(s, start, RLENGTH - start)
			rest = substr(s, RLENGTH + 1)
			if (text != target) exit
			if (full && rest !~ /^[ \t]*$/) exit
			if (!full && rest !~ /^ — [^ \t]/) exit
			print target
		}')
	if [ -z "$sm_target" ]; then
		echo "ERROR $1:1 malformed marker; expected '> Superseded by [X](X)' or '> Superseded (partial) by [X](X) — ...'"
		return
	fi
	case $sm_target in
	*/*) echo "ERROR $1:1 superseded marker must link to a file in the same directory: $sm_target" ;;
	*) [ -f "${1%/*}/$sm_target" ] || echo "ERROR $1:1 superseded marker links to a missing file: $sm_target" ;;
	esac
}

# --- per-skill checks --------------------------------------------------------

check_skill() {
	cs_name=$1
	cs_dir=$2
	if [ ! -f "$cs_dir/SKILL.md" ]; then
		echo "ERROR $cs_dir/SKILL.md missing"
		return
	fi
	check_skill_frontmatter "$cs_dir/SKILL.md" "$cs_name"
	check_links "$cs_dir/SKILL.md"
	check_row_length "$cs_dir/SKILL.md"
	cs_index=$(index_targets "$cs_dir/SKILL.md")

	reference_docs "$cs_dir" | while IFS= read -r cs_doc; do
		# Check 3: the document is in the index. A decision whose first line
		# marks it as superseded may be absent; fully superseded, it must be.
		cs_first=$(first_nonempty_line "$cs_doc")
		cs_listed=no
		printf '%s\n' "$cs_index" | grep -Fxq "${cs_doc#"$cs_dir"/}" && cs_listed=yes
		case $cs_name:$cs_first:$cs_listed in
		decisions:'> Superseded by '*:yes)
			echo "ERROR $cs_doc:1 superseded but still in the index of $cs_dir/SKILL.md" ;;
		decisions:'> Superseded'*) ;;
		*:no)
			echo "ERROR $cs_doc not in the index of $cs_dir/SKILL.md" ;;
		esac

		case $cs_name in
		decisions)
			check_file_name decisions "$cs_doc"
			case $cs_first in
			'> Superseded'*) check_superseded_marker "$cs_doc" "$cs_first" ;;
			esac
			# A fully superseded document is left as it was, so its size is not a signal.
			case $cs_first in
			'> Superseded by '*) ;;
			*) check_size "$cs_doc" 40 "decision document" ;;
			esac
			;;
		architecture | architectures)
			check_arch_frontmatter "$cs_doc"
			check_size "$cs_doc" 200 "structure document"
			;;
		plans)
			check_file_name plans "$cs_doc"
			;;
		esac

		# After the marker check, so that its message wins (see the summary).
		check_links "$cs_doc"
	done
}

# --- size signals (check 6) --------------------------------------------------

check_size() {
	sz_lines=$(line_count "$1")
	[ "$sz_lines" -gt "$2" ] &&
		echo "WARN $1 $3 has $sz_lines lines (signal: more than $2); check whether narrative or a second topic has mixed in"
}

check_index_size() {
	is_rows=$(index_rows "$dec/SKILL.md" | wc -l | tr -d ' ')
	[ "$is_rows" -gt "$index_signal" ] &&
		echo "WARN $dec/SKILL.md decisions index has $is_rows rows (signal: more than $index_signal); the recording criteria may be leaking"
}

# The first cell of an index row may not pass 100 characters.
# Characters, not bytes: in UTF-8 every character has exactly one byte that is
# not a continuation byte (octal 200-277). tr deletes the continuation bytes,
# leaving one byte per character, and awk in the C locale counts bytes. This
# gives the same count on macOS and Linux and needs no UTF-8 locale, whose name
# differs between systems and which minimal Linux images often lack (awk's
# length and wc -m count characters only under such a locale, and not in every awk).
check_row_length() {
	index_rows "$1" | tr -d '\200-\277' | awk -F'\t' -v path="$1" '
		length($2) > 100 {
			print "WARN " path ":" $1 " index row is " length($2) " characters long (signal: more than 100)"
		}'
	# An index in an older form has more than two columns. Its long cells are
	# not the first one, so the length signal above does not see them.
	awk -F'|' -v path="$1" '
		/^[ \t]*(```|~~~)/ { fenced = !fenced; next }
		fenced { next }
		/^[ \t]*\|/ && /][(](\.\/)?references\// && NF > 4 && !warned {
			print "WARN " path ":" FNR " index table has " NF - 2 " columns (current form: two); rows are not checked for length"
			warned = 1
		}' "$1"
}

# --- repository-wide checks --------------------------------------------------

# Check 1: every decision file name cited anywhere names an existing decision.
check_citations() {
	grep_repo "$decision_name_ere" | while IFS= read -r cc_hit; do
		cc_name=${cc_hit##*:}
		cc_rest=${cc_hit%:*}
		[ -f "$dec/references/$cc_name" ] ||
			echo "ERROR ${cc_rest%:*}:${cc_rest##*:} cites a decision that does not exist: $cc_name"
	done
}

# Check 5: plans are deleted when finished, so links to them from elsewhere break.
check_plan_links() {
	grep_repo 'plans/references/[A-Za-z0-9._-]+\.md' | while IFS= read -r pl_hit; do
		pl_target=${pl_hit##*:}
		pl_rest=${pl_hit%:*}
		pl_file=${pl_rest%:*}
		case $pl_file in "$plans"/*) continue ;; esac
		[ "${pl_target##*/}" = _template.md ] && continue
		echo "WARN $pl_file:${pl_rest##*:} links to a plan, which will be deleted when finished: $pl_target"
	done
}

run_checks() {
	if [ -n "$arch" ]; then
		check_skill "$arch_name" "$arch"
	else
		echo "ERROR $skills_dir/architectures missing"
	fi
	check_skill decisions "$dec"
	[ -n "$plans" ] && check_skill plans "$plans"
	check_citations
	[ -n "$plans" ] && check_plan_links
	check_index_size
}

# A missing decision cited by a link is found by both check 1 and check 2 on
# the same line; report it once (key: location and file name).
run_checks | awk -v skills="$(repo_path "$skills_abs")" '
	{
		n = split($NF, parts, "/")
		key = $2 " " parts[n]
		if (key in seen) next
		seen[key] = 1
		print
	}
	$1 == "ERROR" { errors++ }
	$1 == "WARN" { warnings++ }
	END {
		printf "check.sh: %d error(s), %d warning(s) in %s\n", errors, warnings, skills
		exit errors > 0
	}'
