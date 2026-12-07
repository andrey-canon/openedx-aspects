#!/usr/bin/env bash
# Print where the built images got platform-plugin-aspects, aspects-dbt and
# xapi-db-load from, so the integration logs show which code is under test,
# and fail when one of them doesn't come from its monorepo folder.
# Run after `tutor images build`, with the openedx image the job built.
#
# Usage: .ci/show-package-sources.sh openedx|openedx-dev
set -euo pipefail

case "${1:-}" in
  openedx) openedx_image=$(tutor config printvalue DOCKER_IMAGE_OPENEDX) ;;
  openedx-dev) openedx_image=$(tutor config printvalue DOCKER_IMAGE_OPENEDX_DEV) ;;
  *) echo "usage: $0 openedx|openedx-dev" >&2; exit 1 ;;
esac
aspects_image=$(tutor config printvalue DOCKER_IMAGE_ASPECTS)
dbt_repository=$(tutor config printvalue DBT_REPOSITORY)
dbt_branch=$(tutor config printvalue DBT_BRANCH)
# The checked-out commit: the integration jobs check out the PR head.
commit_under_test=$(git rev-parse HEAD)
# The direct_url.json of a package says the folder or URL it was installed from.
direct_url='import sys, importlib.metadata as m; print(m.distribution(sys.argv[1]).read_text("direct_url.json"))'

platform_plugin_source=$(docker run --rm --entrypoint python "${openedx_image}" -c "${direct_url}" platform-plugin-aspects)
xapi_source=$(docker run --rm --entrypoint python "${aspects_image}" -c "${direct_url}" xapi-db-load)
dbt_source=$(docker run --rm --entrypoint cat "${aspects_image}" /app/aspects-dbt/.aspects-dbt-source)
# aspects-dbt was cloned by branch during the build: the branch must still be
# at the commit under test, or a push gave it another commit.
dbt_branch_tip=$(git ls-remote "${dbt_repository}" "refs/heads/${dbt_branch}" | cut -f1)

# require_source <package> <where it was installed from> <text that must be in it>...
require_source() {
  local package=$1 source=$2
  shift 2
  echo "${package}: ${source}"
  for expected in "$@"; do
    if [[ "${source}" != *"${expected}"* ]]; then
      echo "::error::${package} does not match ${expected}"
      exit 1
    fi
  done
}

require_source "platform-plugin-aspects in ${openedx_image}" "${platform_plugin_source}" \
  "/mnt/platform-plugin-aspects"
require_source "xapi-db-load in ${aspects_image}" "${xapi_source}" \
  "\"commit_id\":\"${commit_under_test}\"" "\"subdirectory\":\"xapi-db-load\""
require_source "aspects-dbt in ${aspects_image} (repository branch subdirectory)" "${dbt_source}" \
  "${dbt_repository} ${dbt_branch} aspects-dbt"
echo "aspects-dbt branch ${dbt_branch}: ${dbt_branch_tip}"
if [ "${dbt_branch_tip}" != "${commit_under_test}" ]; then
  echo "::error::${dbt_branch} is at ${dbt_branch_tip:-nothing}, not at the commit under test ${commit_under_test}. Run the workflow again on the branch's last commit."
  exit 1
fi
