#!/usr/bin/env bash
# Print where the built images got platform-plugin-aspects, aspects-dbt and
# xapi-db-load from, so the integration logs show which code is under test.
# Run after `tutor images build`.
set -euo pipefail

openedx_image=$(tutor config printvalue DOCKER_IMAGE_OPENEDX)
aspects_image=$(tutor config printvalue DOCKER_IMAGE_ASPECTS)
# The direct_url.json of a package says the folder or URL it was installed from.
direct_url='import sys, importlib.metadata as m; print(m.distribution(sys.argv[1]).read_text("direct_url.json"))'

echo "Tutor mounts:"
tutor mounts list
echo "platform-plugin-aspects in ${openedx_image}:"
docker run --rm --entrypoint python "${openedx_image}" -c "${direct_url}" platform-plugin-aspects
echo "xapi-db-load in ${aspects_image}:"
docker run --rm --entrypoint python "${aspects_image}" -c "${direct_url}" xapi-db-load
echo "aspects-dbt in ${aspects_image} (repository branch subdirectory):"
docker run --rm --entrypoint cat "${aspects_image}" /app/aspects-dbt/.aspects-dbt-source
