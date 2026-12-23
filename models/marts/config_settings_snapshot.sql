{% set meta_config = {
    "materialized": "table",
    "datadiff": {
        "unique_key": ["config_setting_name", "valid_from"],
        "exclude_columns": [],
        "min_match_percent": 98,
    },
    "tags": ["network_stats"]
} %}

{{ config(
    meta=meta_config,
    **meta_config,
    )
}}

{% set columns = adapter.get_columns_in_relation(ref('stg_config_settings')) %}

{% set settings_by_group = stellar_dbt_public.config_setting_columns(include_legacy_names=true) %}
{% set setting_group = {} %}
{% for group_id, cols in settings_by_group.items() %}
    {% for col in cols %}
        {% do setting_group.update({col: group_id}) %}
    {% endfor %}
{% endfor %}

{% set excluded_cols = [
    'config_setting_id',
    'contract_cost_params_cpu_insns',
    'contract_cost_params_mem_bytes',
    'deleted',
    'batch_id',
    'batch_run_date',
    'batch_insert_ts',
    'ledger_sequence',
    'last_modified_ledger',
    'ledger_entry_change',
    'auto_bump_ledgers',
    'bucket_list_size_window',
    'live_soroban_state_size_window',
    'closed_at',
    'closed_at_ms',
    'airflow_start_ts',
    'frozen_ledger_keys',
    'frozen_ledger_keys_to_freeze',
    'frozen_ledger_keys_to_unfreeze',
    'freeze_bypass_txs',
    'freeze_bypass_txs_to_add',
    'freeze_bypass_txs_to_remove'
] %}

{% set filtered_cols = [] %}
{% for col in columns %}
    {% if col.name not in excluded_cols %}
        {% if col.name not in setting_group %}
            {{ exceptions.raise_compiler_error(
                "config_settings_snapshot: column '" ~ col.name ~ "' is in neither config_setting_columns() nor excluded_cols"
            ) }}
        {% endif %}
        {% do filtered_cols.append(col) %}
    {% endif %}
{% endfor %}

with
    unpivoted as (

        {% for metric in filtered_cols %}
            select
                '{{ metric.name }}' as metric
                , {{ metric.name }} as val
                , closed_at as valid_from
            from {{ ref('stg_config_settings') }}
            where config_setting_id = {{ setting_group[metric.name] }}
            group by {{ metric.name }}, closed_at
            {% if not loop.last %}
                union all
            {% endif %}
        {% endfor %}
    )

    , windowed as (
        select
            metric as config_setting_name
            , val as setting_value
            , valid_from
            , lead(valid_from) over (partition by metric order by valid_from) as valid_to
        from unpivoted
    )

select
    *
    , valid_to is null as is_current_setting
from windowed
order by config_setting_name, valid_from
