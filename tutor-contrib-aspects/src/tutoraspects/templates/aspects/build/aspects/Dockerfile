FROM python:3.12

WORKDIR /app

COPY --from=ghcr.io/astral-sh/uv:0.10.8 /uv /uvx /bin/
ENV PATH="/root/.local/bin/:$PATH"
COPY ./requirements.txt /app/requirements.txt

RUN uv pip install -r /app/requirements.txt --system
# Clone DBT_REPOSITORY and keep only the dbt project at DBT_SUBDIRECTORY. The
# source file tells bootstrap.sh which clone the image holds.
RUN git clone --depth 1 -b {{ DBT_BRANCH }} {{ DBT_REPOSITORY }} /tmp/dbt-repository \
    && mv "/tmp/dbt-repository/{{ DBT_SUBDIRECTORY }}" aspects-dbt \
    && rm -rf /tmp/dbt-repository \
    && echo "{{ DBT_REPOSITORY }} {{ DBT_BRANCH }} {{ DBT_SUBDIRECTORY }}" > aspects-dbt/.aspects-dbt-source

WORKDIR /app/aspects-dbt
RUN uv pip install -r requirements.txt --system
RUN dbt deps

WORKDIR /app
