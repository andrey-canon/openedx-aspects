#!/usr/bin/env bash
# Pin new release tags of aspects-dbt, platform-plugin-aspects and xapi-db-load
# in tutor-contrib-aspects, and print the commit message of the pin. Its type
# carries the highest change level of the pinned packages (fix for a patch,
# feat for a minor, feat! for a major), so merging it releases
# tutor-contrib-aspects at that level. The release workflow runs it.
#
# Usage: .ci/pin-release-tags.sh <package> <previous version> <tag> [...]
# Run from tutor-contrib-aspects.
set -euo pipefail

plugin=src/tutoraspects/plugin.py
platform_plugin_patches=(
  src/tutoraspects/patches/openedx-dockerfile-post-python-requirements
  src/tutoraspects/patches/openedx-dev-dockerfile-post-python-requirements
)

# 1 patch, 2 minor, 3 major.
level=0
pinned=()
majors=()
while [ $# -gt 0 ]; do
  package=$1 previous=$2 tag=$3
  shift 3
  case "${package}" in
    aspects-dbt)
      files=("${plugin}")
      sed -i -E "s|\(\"DBT_BRANCH\", \"[^\"]*\"\)|(\"DBT_BRANCH\", \"${tag}\")|" "${files[@]}"
      expected="(\"DBT_BRANCH\", \"${tag}\")"
      ;;
    platform-plugin-aspects | xapi-db-load)
      if [ "${package}" = xapi-db-load ]; then files=("${plugin}"); else files=("${platform_plugin_patches[@]}"); fi
      sed -i -E "s|@[^\"#@ ]*#subdirectory=${package}|@${tag}#subdirectory=${package}|" "${files[@]}"
      expected="@${tag}#subdirectory=${package}"
      ;;
    *)
      echo "unknown package: ${package}" >&2
      exit 1
      ;;
  esac
  for file in "${files[@]}"; do
    if ! grep -qF "${expected}" "${file}"; then
      echo "could not pin ${tag} in ${file}" >&2
      exit 1
    fi
  done

  if [ -z "${previous}" ]; then
    echo "${tag} has no previous version to take the change level from" >&2
    exit 1
  fi
  version=${tag#"${package}-v"}
  IFS=. read -r previous_major previous_minor _ <<<"${previous}"
  IFS=. read -r major minor _ <<<"${version}"
  if [ "${major}" != "${previous_major}" ]; then
    package_level=3
    majors+=("${tag}")
  elif [ "${minor}" != "${previous_minor}" ]; then
    package_level=2
  else
    package_level=1
  fi
  if [ "${package_level}" -gt "${level}" ]; then level=${package_level}; fi
  pinned+=("${tag}")
done

if [ "${level}" -eq 0 ]; then
  echo "usage: $0 <package> <previous version> <tag> [...]" >&2
  exit 1
fi

# join a b c: "a, b, c".
join() {
  local IFS=,
  local joined="$*"
  echo "${joined//,/, }"
}

subject="pin $(join "${pinned[@]}")"
case "${level}" in
  3) printf 'feat!: %s\n\nBREAKING CHANGE: new major release of %s.\n' "${subject}" "$(join "${majors[@]}")" ;;
  2) printf 'feat: %s\n' "${subject}" ;;
  1) printf 'fix: %s\n' "${subject}" ;;
esac
