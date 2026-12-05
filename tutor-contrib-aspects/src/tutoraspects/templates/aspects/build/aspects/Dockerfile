FROM python:3.12

WORKDIR /app

COPY --from=ghcr.io/astral-sh/uv:0.10.8 /uv /uvx /bin/
ENV PATH="/root/.local/bin/:$PATH"
COPY ./requirements.txt /app/requirements.txt

RUN uv pip install -r /app/requirements.txt --system
# Also used by bootstrap.sh at runtime, so it lives outside /app, which k8s
# replaces with an empty volume.
COPY ./clone-aspects-dbt.sh /usr/local/bin/clone-aspects-dbt
RUN DBT_REPOSITORY="{{ DBT_REPOSITORY }}" DBT_BRANCH="{{ DBT_BRANCH }}" \
    DBT_SUBDIRECTORY="{{ DBT_SUBDIRECTORY }}" bash /usr/local/bin/clone-aspects-dbt

WORKDIR /app/aspects-dbt
RUN uv pip install -r requirements.txt --system
RUN dbt deps

WORKDIR /app
