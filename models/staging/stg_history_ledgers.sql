{{ config(materialized='view') }}

with
    raw_table as (
        select *
        from {{ source('crypto_stellar', 'history_ledgers') }}
    )

    , history_ledgers as (
        select
            sequence
            , ledger_hash
            , previous_ledger_hash
            , transaction_count
            , operation_count as ledger_operation_count
            , closed_at
            , closed_at_ms
            , id as ledger_id
            , node_id
            , total_coins
            , fee_pool
            , base_fee
            , base_reserve
            , max_tx_set_size
            , protocol_version
            , ledger_header
            , successful_transaction_count
            , failed_transaction_count
            , tx_set_operation_count
            , signature
            , soroban_fee_write_1kb
            , batch_id
            , batch_run_date
            , batch_insert_ts
            , total_byte_size_of_bucket_list
            , evicted_ledger_keys_type
            , evicted_ledger_keys_hash
            , '{{ var("airflow_start_timestamp") }}' as airflow_start_ts
        from raw_table
    )

select *
from history_ledgers
