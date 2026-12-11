-- stellar-etl fills every column on every row (zeros outside a row's own group), so a NULL next to values
-- elsewhere in the table marks a row exported before that column existed. Arrays are skipped: BigQuery stores a NULL array as [].
{{ config(
    severity="error"
    , tags=["singular_test_daily"]
    , enabled=(target.name == "prod" and var("is_singular_airflow_task") == "true")
    , meta={"exception_scope": {"entity_columns": ["config_setting_id", "column_name"], "allows_day_scope": false}}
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

    , with_table_fill as (
        select
            null_counts.*
            , sum(null_counts.total_rows - null_counts.null_rows) over (partition by null_counts.column_name) as filled_rows_in_table
        from null_counts
    )

select *
from with_table_fill
where
    with_table_fill.null_rows > 0
    and with_table_fill.filled_rows_in_table > 0
    {{ exclude_test_exceptions(
        ref('public_test_exceptions')
        , entity_columns={
            'config_setting_id': 'with_table_fill.config_setting_id'
            , 'column_name': 'with_table_fill.column_name'
        }
    ) }}
