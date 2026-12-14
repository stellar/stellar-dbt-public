{% macro config_setting_columns(include_legacy_names=false, include_windows=true) %}
    {#- config_setting_id (XDR ConfigSettingID) -> the stg_config_settings columns it owns. stellar-etl pads every
        column outside a row's own id with 0, so a column is only real on its owner's rows. -#}
    {% set columns_by_id = {
        0: ['contract_max_size_bytes'],
        1: ['ledger_max_instructions', 'tx_max_instructions', 'fee_rate_per_instructions_increment', 'tx_memory_limit'],
        2: ['ledger_max_write_ledger_entries', 'ledger_max_write_bytes', 'tx_max_write_ledger_entries', 'tx_max_write_bytes',
            'fee_write_ledger_entry', 'ledger_max_disk_read_entries', 'ledger_max_disk_read_bytes', 'tx_max_disk_read_entries',
            'tx_max_disk_read_bytes', 'fee_disk_read_ledger_entry', 'fee_disk_read_1kb', 'soroban_state_target_size_bytes',
            'rent_fee_1kb_soroban_state_size_low', 'rent_fee_1kb_soroban_state_size_high', 'soroban_state_rent_fee_growth_factor'],
        3: ['fee_historical_1kb'],
        4: ['tx_max_contract_events_size_bytes', 'fee_contract_events_1kb'],
        5: ['ledger_max_txs_size_bytes', 'tx_max_size_bytes', 'fee_tx_size_1kb'],
        6: ['contract_cost_params_cpu_insns'],
        7: ['contract_cost_params_mem_bytes'],
        8: ['contract_data_key_size_bytes'],
        9: ['contract_data_entry_size_bytes'],
        10: ['max_entry_ttl', 'min_temporary_ttl', 'min_persistent_ttl', 'persistent_rent_rate_denominator', 'temp_rent_rate_denominator',
             'max_entries_to_archive', 'eviction_scan_size', 'starting_eviction_scan_level', 'live_soroban_state_size_window_sample_size',
             'live_soroban_state_size_window_sample_period'],
        11: ['ledger_max_tx_count'],
        12: ['live_soroban_state_size_window'],
        14: ['ledger_max_dependent_tx_clusters'],
        15: ['fee_write_1kb', 'tx_max_footprint_entries'],
        16: ['ledger_target_close_time_milliseconds', 'nomination_timeout_initial_milliseconds', 'nomination_timeout_increment_milliseconds',
             'ballot_timeout_initial_milliseconds', 'ballot_timeout_increment_milliseconds'],
        17: ['frozen_ledger_keys'],
        19: ['freeze_bypass_txs']
    } %}

    {#- Pre-protocol 23 names, filled from the same XDR field as their new name. -#}
    {% set legacy_names_by_id = {
        2: ['ledger_max_read_ledger_entries', 'ledger_max_read_bytes', 'tx_max_read_ledger_entries', 'tx_max_read_bytes',
            'fee_read_ledger_entry', 'fee_read_1kb', 'bucket_list_target_size_bytes', 'write_fee_1kb_bucket_list_low',
            'write_fee_1kb_bucket_list_high', 'bucket_list_write_fee_growth_factor'],
        10: ['bucket_list_size_window_sample_size'],
        12: ['bucket_list_size_window']
    } %}

    {% if include_legacy_names %}
        {% for config_setting_id, cols in legacy_names_by_id.items() %}
            {% do columns_by_id.update({config_setting_id: columns_by_id[config_setting_id] + cols}) %}
        {% endfor %}
    {% endif %}

    {#- The size window (id 12) only refreshes at upgrades in raw. -#}
    {% if not include_windows %}
        {% do columns_by_id.pop(12) %}
    {% endif %}

    {% do return(columns_by_id) %}
{% endmacro %}
