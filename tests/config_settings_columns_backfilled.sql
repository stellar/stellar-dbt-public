-- A column NULL on only some rows of a config_setting_id came from a newer stellar-etl and was never
-- re-exported into older ledgers. Arrays are skipped: BigQuery stores a NULL array as [].
{{ config(
    severity="error"
    , tags=["singular_test_daily"]
    , enabled=(target.name == "prod" and var("is_singular_airflow_task") == "true")
    , meta={"exception_scope": {"entity_columns": ["config_setting_id"], "allows_day_scope": false}}
    )
}}

{% set columns = adapter.get_columns_in_relation(ref('stg_config_settings')) | rejectattr('mode', 'equalto', 'REPEATED') | list %}

with
    null_counts as (
        {% for col in columns %}
            select
                config_setting_id
                , '{{ col.name }}' as column_name
                , countif({{ col.name }} is null) as null_rows
                , count(*) as total_rows
            from {{ ref('stg_config_settings') }}
            group by config_setting_id
            {% if not loop.last %}
                union all
            {% endif %}
        {% endfor %}
    )

select *
from null_counts
where
    null_counts.null_rows between 1 and null_counts.total_rows - 1
    {{ exclude_test_exceptions(
        ref('public_test_exceptions')
        , entity_columns={'config_setting_id': 'null_counts.config_setting_id'}
    ) }}
