#!/usr/bin/env bash

set -eo pipefail

if [ -z "${DBT_SSH_KEY+x}" ]
then
  mkdir -p /root/.ssh
  echo "${DBT_SSH_KEY}" | tr -d '\r' > /root/.ssh/id_rsa
  chmod 600 /root/.ssh/id_rsa
  eval `ssh-agent -s`

  ssh -o StrictHostKeyChecking=no git@github.com || true
  ssh-add /root/.ssh/id_rsa
fi

git config --global --add safe.directory '*'

# A clone made by the image or by this script has a source file saying which
# repository, branch and subdirectory it holds. An aspects-dbt folder without it
# is mounted by the operator: a full git checkout, or a folder of a larger
# repository with no .git of its own. A mounted folder is never deleted.
SOURCE_FILE="aspects-dbt/.aspects-dbt-source"
wanted_source="${DBT_REPOSITORY} ${DBT_BRANCH} ${DBT_SUBDIRECTORY}"

MOUNTED=false
if [ -d "aspects-dbt" ] && [ ! -f "${SOURCE_FILE}" ]; then
  if [ ! -d "aspects-dbt/.git" ] || [ ! -f "aspects-dbt/.git/shallow" ]; then
    MOUNTED=true
  fi
fi

if [ "$MOUNTED" = true ]; then
  echo "Using mounted aspects-dbt"
elif [ -f "${SOURCE_FILE}" ] && [ "$(cat "${SOURCE_FILE}")" = "${wanted_source}" ]; then
  echo "Using existing clone (${wanted_source})"
else
  # Missing, or a clone of another repository, branch or subdirectory
  rm -rf aspects-dbt /tmp/dbt-repository

  echo "Installing aspects-dbt"
  echo "git clone -b ${DBT_BRANCH} ${DBT_REPOSITORY} (subdirectory: '${DBT_SUBDIRECTORY}')"
  git clone -b "${DBT_BRANCH}" "${DBT_REPOSITORY}" /tmp/dbt-repository
  mv "/tmp/dbt-repository/${DBT_SUBDIRECTORY}" aspects-dbt
  rm -rf /tmp/dbt-repository
  echo "${wanted_source}" > "${SOURCE_FILE}"
fi

cd aspects-dbt

if [ -e "./requirements.txt" ]; then
  echo "Installing dbt python requirements"
  uv pip install -r ./requirements.txt --system
else
  echo "No requirements.txt file found; skipping"
fi

echo "Installing dbt dependencies"
dbt deps

mkdir -p "${DBT_STATE}"