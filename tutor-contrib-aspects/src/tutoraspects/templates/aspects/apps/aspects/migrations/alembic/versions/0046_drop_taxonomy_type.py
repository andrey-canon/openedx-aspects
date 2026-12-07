from alembic import op

revision = "0046"
down_revision = "0045"
branch_labels = None
depends_on = None
on_cluster = " ON CLUSTER '{{CLICKHOUSE_CLUSTER_NAME}}' " if "{{CLICKHOUSE_CLUSTER_NAME}}" else ""


# Negative case: aspects-dbt's dim_most_recent_taxonomies still selects taxonomy_type.
def upgrade():
    op.execute(
        f"""
        ALTER TABLE {{ ASPECTS_EVENT_SINK_DATABASE }}.taxonomy
        {on_cluster}
        DROP COLUMN IF EXISTS taxonomy_type;
        """
    )


def downgrade():
    op.execute(
        f"""
        ALTER TABLE {{ ASPECTS_EVENT_SINK_DATABASE }}.taxonomy
        {on_cluster}
        ADD COLUMN IF NOT EXISTS taxonomy_type LowCardinality(String) DEFAULT 'tags';
        """
    )
