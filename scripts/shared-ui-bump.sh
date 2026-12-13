#!/usr/bin/env bash
# Move both docs sites to a new shared-ui release: bump SHARED_UI_REF, regenerate the screenshot
# baselines against that release, and open (or update) the bump PR.
#
# The PR never merges by itself: its description lists the screenshots that changed, for a human
# to review. The required checks (check, browser-tests) gate the merge.
#
# Run by .github/workflows/shared-ui-bump.yml when shared-ui releases. By hand:
#   scripts/shared-ui-bump.sh v1.2.0 --dry-run   # everything except push and PR; restores files
#
# Needs gh (GH_TOKEN: contents + pull-requests write here), Docker, and installed node
# dependencies.
set -euo pipefail
cd "$(dirname "$0")/.."

version=${1:-}
dry_run=false
[[ ${2:-} == --dry-run ]] && dry_run=true

upstream=jellyrock/shared-ui
pin_file=shared/fetch-shared-ui.mjs
shots=tests/e2e/__screenshots__
pin_re="^const SHARED_UI_REF = '([^']+)';$"
copies=(user-docs/src/shared-ui dev-docs/src/shared-ui .shared-ui-repo)

[[ $version =~ ^v[0-9]+\.[0-9]+\.[0-9]+$ ]] || {
	echo "Version must look like v1.2.3, got '$version'" >&2
	exit 2
}
git ls-remote --exit-code --tags "https://github.com/$upstream.git" "refs/tags/$version" >/dev/null || {
	echo "$upstream has no $version" >&2
	exit 2
}
current=$(sed -nE "s/$pin_re/\1/p" "$pin_file")
[[ -n $current ]] || {
	echo "SHARED_UI_REF not found in $pin_file" >&2
	exit 1
}
if [[ $current == "$version" ]]; then
	echo "Already on $version"
	exit 0
fi
if [[ $(printf '%s\n' "${current#v}" "${version#v}" | sort -V | tail -1) != "${version#v}" ]]; then
	echo "$version is older than the pinned $current; nothing to do"
	exit 0
fi

IFS=. read -r cur_major cur_minor _ <<<"${current#v}"
IFS=. read -r new_major new_minor _ <<<"${version#v}"
if ((new_major != cur_major)); then
	update_type='major'
elif ((new_minor != cur_minor)); then
	update_type='minor'
else
	update_type='patch'
fi

tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT

# 1. Bump the pin and build both sites against the release itself, never a local sibling
# checkout or an earlier copy.
sed -i -E "s/$pin_re/const SHARED_UI_REF = '$version';/" "$pin_file"
rm -rf "${copies[@]}"
SHARED_UI_FROM_RELEASE=1 npm run build

# 2. Record the screenshots the sites now produce.
recorded=true
scripts/playwright-docker.sh playwright test --grep @visual --update-snapshots || recorded=false
mapfile -t changed < <(git status --porcelain -- "$shots" | awk '{print $2}')

{
	echo "Updates [shared-ui](https://github.com/$upstream) from \`$current\` to \`$version\` ([changes](https://github.com/$upstream/compare/$current...$version))."
	echo
	if ! $recorded; then
		echo "⚠️ **Recording the new screenshots failed.** See this PR's browser-tests check."
	elif ((${#changed[@]})); then
		echo "**${#changed[@]} screenshot baseline(s) updated:**"
		printf -- "- \`%s\`\n" "${changed[@]#"$shots"/}"
		echo
		echo "Compare the old and new PNGs in this PR's **Files changed** tab (GitHub shows image diffs), then merge."
	else
		echo "No screenshot changes: the sites look the same with this release."
	fi
	echo
	echo "Opened by \`scripts/shared-ui-bump.sh\` (README: shared-ui updates)."
} >"$tmp/body.md"

if $dry_run; then
	echo "--- dry run: would open this PR ---"
	cat "$tmp/body.md"
	# Put back only what this script changed; other local edits to these files survive.
	sed -i -E "s/$pin_re/const SHARED_UI_REF = '$current';/" "$pin_file"
	git checkout -- "$shots"
	rm -rf "${copies[@]}"
	echo "--- restored SHARED_UI_REF ($current) and $shots ---"
	exit 0
fi

branch="shared-ui/$version"
title="chore(deps): update shared-ui to $version"
git switch -C "$branch"
git add "$pin_file" "$shots"
git commit -q -m "$title"
git push -f origin "$branch"

pr=$(gh pr list --head "$branch" --state open --json number --jq '.[0].number // empty')
if [[ -n $pr ]]; then
	gh pr edit "$pr" --title "$title" --body-file "$tmp/body.md"
else
	gh pr create --base main --head "$branch" --title "$title" --body-file "$tmp/body.md" \
		--label dependencies --label "$update_type"
	pr=$(gh pr list --head "$branch" --state open --json number --jq '.[0].number')
fi
echo "PR #$pr"
