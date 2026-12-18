{#
    Overrides dbt-core's get_merge_sql for this package's models.

    A model that sets `merge_if_newer_column` in its meta (e.g. "closed_at") only updates a matched row when the
    incoming value of that column is >= the stored one:

        when matched and DBT_INTERNAL_SOURCE.closed_at >= DBT_INTERNAL_DEST.closed_at then update set ...

    Re-running an old batch window then leaves newer state alone instead of merging a stale row over it.
    A stale row for a key that is already stored still counts as matched, so it is neither updated nor inserted.

    dbt-bigquery accepts no custom incremental_strategy, so this hooks the merge SQL instead.
    Models without the config fall through to the adapter's merge unchanged.
#}
{% macro get_merge_sql(target, source, unique_key, dest_columns, incremental_predicates=none) -%}
    {%- set merge_sql = adapter.dispatch('get_merge_sql', 'dbt')(target, source, unique_key, dest_columns, incremental_predicates) -%}
    {%- set newer_column = config.meta_get('merge_if_newer_column') -%}
    {%- if not newer_column -%}
        {{ return(merge_sql) }}
    {%- endif -%}

    {%- set matched_clause = 'when matched then update set' -%}
    {%- if merge_sql.count(matched_clause) != 1 -%}
        {{ exceptions.raise_compiler_error(
            "merge_if_newer_column needs a unique_key and exactly one '" ~ matched_clause ~ "' in the merge SQL; found "
            ~ merge_sql.count(matched_clause) ~ " in " ~ this
        ) }}
    {%- endif -%}

    {%- set guarded_clause = 'when matched and DBT_INTERNAL_SOURCE.' ~ newer_column
        ~ ' >= DBT_INTERNAL_DEST.' ~ newer_column ~ ' then update set' -%}
    {{ return(merge_sql.replace(matched_clause, guarded_clause)) }}
{%- endmacro %}
