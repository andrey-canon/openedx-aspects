#!/usr/bin/env bash
# Open the pin pull requests of new release tags of aspects-dbt,
# platform-plugin-aspects and xapi-db-load: one for each major of
# tutor-contrib-aspects that uses the released line. The release workflow runs
# it after a release.
#
# The latest major of tutor-contrib-aspects lives on main-poc; an old one on its
# maintenance branch release/tutor-contrib-aspects/v<major>, or, until it needs
# one, only in its tags. A major takes a tag when it pins the same major of that
# package, so a backport reaches every major of tutor-contrib-aspects that uses
# it. A release on main-poc is also pinned on main-poc itself, new majors
# included. An old major with no maintenance branch gets one here, cut from its
# latest tag, with the commit that lets it release (the one that added this
# script) cherry-picked on top.
#
# Usage: .ci/open-pin-pull-requests.sh <package> <tag> [...]
# Run from tutor-contrib-aspects, in a checkout with every branch and tag, with
# GH_TOKEN set. Environment: RELEASE_BRANCH, the branch released from;
# RELEASE_COMMIT, the released commit; RUN_URL, the release run.
set -euo pipefail

main_branch=main-poc
maintenance_prefix=release/tutor-contrib-aspects/v
tag_prefix=tutor-contrib-aspects-v

# pinned_version <ref> <package>: the version of <package> pinned at <ref>.
pinned_version() {
  case "$2" in
    aspects-dbt)
      git show "$1:./src/tutoraspects/plugin.py" |
        grep -oP '"DBT_BRANCH", "aspects-dbt-v\K\d+\.\d+\.\d+' ;;
    platform-plugin-aspects)
      git show "$1:./src/tutoraspects/patches/openedx-dockerfile-post-python-requirements" |
        grep -oP '@platform-plugin-aspects-v\K\d+\.\d+\.\d+(?=#subdirectory=platform-plugin-aspects)' ;;
    xapi-db-load)
      git show "$1:./src/tutoraspects/plugin.py" |
        grep -oP '@xapi-db-load-v\K\d+\.\d+\.\d+(?=#subdirectory=xapi-db-load)' ;;
  esac
}

released=("$@")
if [ ${#released[@]} -eq 0 ] || [ $((${#released[@]} % 2)) -ne 0 ]; then
  echo "usage: $0 <package> <tag> [...]" >&2
  exit 1
fi

# The majors of tutor-contrib-aspects: main-poc has the latest, each older one
# its maintenance branch or its latest tag.
# bases: branch names; refs: what each one is read from.
bases=("${main_branch}")
if [ "${RELEASE_BRANCH}" = "${main_branch}" ]; then refs=("${RELEASE_COMMIT}"); else refs=("origin/${main_branch}"); fi
majors=$(git tag -l "${tag_prefix}*" | sed -E "s/^${tag_prefix}([0-9]+)\..*/\1/" | sort -n -u)
latest_major=$(tail -n 1 <<<"${majors}")
for major in ${majors}; do
  if [ "${major}" = "${latest_major}" ]; then continue; fi
  base=${maintenance_prefix}${major}
  bases+=("${base}")
  if git rev-parse --quiet --verify "refs/remotes/origin/${base}" >/dev/null; then
    refs+=("origin/${base}")
  else
    refs+=("$(git tag -l "${tag_prefix}${major}.*" | sort -V | tail -n 1)")
  fi
done

git config user.name "github-actions"
git config user.email "actions@users.noreply.github.com"
opened=0
for i in "${!bases[@]}"; do
  base=${bases[i]} ref=${refs[i]}

  pins=()
  for ((j = 0; j < ${#released[@]}; j += 2)); do
    package=${released[j]} tag=${released[j + 1]}
    version=${tag#"${package}-v"}
    if ! pinned=$(pinned_version "${ref}" "${package}"); then
      # main-poc must pin every package; an old major may predate the pin.
      if [ "${base}" = "${main_branch}" ]; then
        echo "could not read the ${package} pin of ${base}" >&2
        exit 1
      fi
      continue
    fi
    if [ "${pinned}" = "${version}" ]; then continue; fi
    if [ "${base}" != "${RELEASE_BRANCH}" ] && [ "${pinned%%.*}" != "${version%%.*}" ]; then continue; fi
    pins+=("${package}" "${pinned}" "${tag}")
  done
  if [ ${#pins[@]} -eq 0 ]; then
    echo "${base} (${ref}) uses none of the released lines."
    continue
  fi

  # An old major used only through its tag gets its maintenance branch now.
  if [ "${ref}" != "origin/${base}" ] && [ "${base}" != "${main_branch}" ]; then
    support=$(git log --diff-filter=A --format=%H -1 "origin/${main_branch}" -- .ci/open-pin-pull-requests.sh)
    git switch --quiet --force -C "${base}" "${ref}"
    git cherry-pick "${support}"
    git push --quiet origin "${base}"
    echo "Created ${base} from ${ref}."
    ref=origin/${base}
    git fetch --quiet origin "${base}"
  fi

  branch="pins/${base}/${RELEASE_COMMIT}"
  git switch --quiet --force -C "${branch}" "${ref}"
  message=$(mktemp)
  .ci/pin-release-tags.sh "${pins[@]}" > "${message}"
  echo "${base}:"
  cat "${message}"
  git commit --quiet -a -F "${message}"
  # A re-run makes the same commit again: it replaces the branch, and the pull
  # request is only opened if it is not open yet.
  git push --quiet --force origin "${branch}"
  opened=$((opened + 1))
  if [ -n "$(gh pr list --head "${branch}" --state open --json number --jq '.[].number')" ]; then
    echo "The pin pull request of ${branch} is already open."
    continue
  fi
  gh pr create --base "${base}" --head "${branch}" \
    --title "$(head -n 1 "${message}")" \
    --body "Pins the release tags of ${RUN_URL} in tutor-contrib-aspects ${base}. Merging it releases tutor-contrib-aspects from ${base}."
done

if [ "${opened}" -eq 0 ]; then
  echo "::notice::No major of tutor-contrib-aspects uses the released lines: no pin pull request."
fi
