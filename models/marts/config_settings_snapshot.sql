{% set meta_config = {
    "tags": ["network_stats"]
} %}

{{ config(
    meta=meta_config,
    **meta_config,
    )
}}

{% set columns = adapter.get_columns_in_relation(ref('stg_config_settings')) %}

-- config_setting_id (XDR ConfigSettingID) that owns each setting. Other ids pad these columns with 0, so a
-- setting is read only from its own id's rows, and a 0 there is a real value.
{% set settings_by_group = {
    0: ['contract_max_size_bytes'],
    1: ['ledger_max_instructions', 'tx_max_instructions', 'fee_rate_per_instructions_increment', 'tx_memory_limit'],
    2: ['ledger_max_read_ledger_entries', 'ledger_max_read_bytes', 'ledger_max_write_ledger_entries', 'ledger_max_write_bytes',
        'tx_max_read_ledger_entries', 'tx_max_read_bytes', 'tx_max_write_ledger_entries', 'tx_max_write_bytes', 'fee_read_ledger_entry',
        'fee_write_ledger_entry', 'fee_read_1kb', 'bucket_list_target_size_bytes', 'write_fee_1kb_bucket_list_low',
        'write_fee_1kb_bucket_list_high', 'bucket_list_write_fee_growth_factor', 'ledger_max_disk_read_entries',
        'ledger_max_disk_read_bytes', 'tx_max_disk_read_entries', 'tx_max_disk_read_bytes', 'fee_disk_read_ledger_entry',
        'fee_disk_read_1kb', 'soroban_state_target_size_bytes', 'rent_fee_1kb_soroban_state_size_low',
        'rent_fee_1kb_soroban_state_size_high', 'soroban_state_rent_fee_growth_factor'],
    3: ['fee_historical_1kb'],
    4: ['tx_max_contract_events_size_bytes', 'fee_contract_events_1kb'],
    5: ['ledger_max_txs_size_bytes', 'tx_max_size_bytes', 'fee_tx_size_1kb'],
    8: ['contract_data_key_size_bytes'],
    9: ['contract_data_entry_size_bytes'],
    10: ['max_entry_ttl', 'min_temporary_ttl', 'min_persistent_ttl', 'persistent_rent_rate_denominator', 'temp_rent_rate_denominator',
         'max_entries_to_archive', 'bucket_list_size_window_sample_size', 'eviction_scan_size', 'starting_eviction_scan_level',
         'live_soroban_state_size_window_sample_size', 'live_soroban_state_size_window_sample_period'],
    11: ['ledger_max_tx_count'],
    14: ['ledger_max_dependent_tx_clusters'],
    15: ['fee_write_1kb', 'tx_max_footprint_entries'],
    16: ['ledger_target_close_time_milliseconds', 'nomination_timeout_initial_milliseconds', 'nomination_timeout_increment_milliseconds',
         'ballot_timeout_initial_milliseconds', 'ballot_timeout_increment_milliseconds']
} %}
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
                "config_settings_snapshot: column '" ~ col.name ~ "' is in neither settings_by_group nor excluded_cols"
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
            group by 1, 2, 3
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
