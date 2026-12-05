#!/usr/bin/env bash
# Clones DBT_REPOSITORY at DBT_BRANCH and keeps only the dbt project at
# DBT_SUBDIRECTORY (empty: the repository root) as /app/aspects-dbt, with a source
# file that records which repository, branch and subdirectory it holds.
# With --source, only prints that record, and with --source-file, the path of
# the file that holds it, so callers can compare them.

set -eo pipefail

source_record="${DBT_REPOSITORY} ${DBT_BRANCH} ${DBT_SUBDIRECTORY}"
target="/app/aspects-dbt"
source_file_name=".aspects-dbt-source"
if [ "$1" = "--source" ]; then
  echo "${source_record}"
  exit 0
fi
if [ "$1" = "--source-file" ]; then
  echo "${target}/${source_file_name}"
  exit 0
fi

project="/tmp/dbt-repository/${DBT_SUBDIRECTORY}"

rm -rf /tmp/dbt-repository
echo "git clone --depth 1 -b ${DBT_BRANCH} ${DBT_REPOSITORY} (subdirectory: '${DBT_SUBDIRECTORY}')"
git clone --depth 1 -b "${DBT_BRANCH}" "${DBT_REPOSITORY}" /tmp/dbt-repository
if [ ! -f "${project}/dbt_project.yml" ]; then
  echo "DBT_SUBDIRECTORY '${DBT_SUBDIRECTORY}' is not a dbt project in ${DBT_REPOSITORY}" >&2
  exit 1
fi

# The record goes in before the move, so a rename cut halfway is never taken
# for a mounted folder. A move across filesystems copies, and a copy cut
# halfway can still carry the record.
echo "${source_record}" > "${project}/${source_file_name}"
rm -rf "${target}"
mv "${project}" "${target}"
rm -rf /tmp/dbt-repository
