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

# aspects-dbt lives in /app, wherever the caller runs this from
cd /app

# A clone made by clone-aspects-dbt (in the image or below) has a source file
# saying which repository, branch and subdirectory it holds. An aspects-dbt
# folder without it is mounted by the operator (a git checkout, shallow or
# not, or a folder of a larger repository) and is never deleted.
CLONE_SCRIPT="/usr/local/bin/clone-aspects-dbt"
if [ ! -f "${CLONE_SCRIPT}" ]; then
  echo "${CLONE_SCRIPT} is missing: rebuild the aspects image (tutor images build aspects)" >&2
  exit 1
fi
SOURCE_FILE="$(bash "${CLONE_SCRIPT}" --source-file)"
wanted_source="$(bash "${CLONE_SCRIPT}" --source)"

if [ -d "aspects-dbt" ] && [ ! -f "${SOURCE_FILE}" ]; then
  if [ ! -f "aspects-dbt/dbt_project.yml" ]; then
    echo "The mounted aspects-dbt folder has no dbt_project.yml" >&2
    exit 1
  fi
  echo "Using mounted aspects-dbt"
elif [ -f "${SOURCE_FILE}" ] && [ "$(cat "${SOURCE_FILE}")" = "${wanted_source}" ]; then
  echo "Using existing clone (${wanted_source})"
else
  # Missing, or a clone of another repository, branch or subdirectory
  echo "Installing aspects-dbt"
  bash "${CLONE_SCRIPT}"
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