{{ config(materialized='view') }}

with
    raw_table as (
        select *
        from {{ source('crypto_stellar', 'claimable_balances') }}
    )

    , claimable_balance as (
        select
            balance_id
            , balance_id_strkey
            , claimants
            , raw_table.asset_type
            , raw_table.asset_code
            , raw_table.asset_issuer
            , asset_id
            , asset_amount
            , sponsor
            , flags
            , last_modified_ledger
            , ledger_entry_change
            , deleted
            , batch_id
            , batch_run_date
            , closed_at
            , closed_at_ms
            , ledger_sequence
            , batch_insert_ts
            , '{{ var("airflow_start_timestamp") }}' as airflow_start_ts
        from raw_table
    )

select *
from claimable_balance
