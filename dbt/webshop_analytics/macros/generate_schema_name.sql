{#
  Use the custom schema name exactly as configured (staging, intermediate, marts).
  By default dbt prefixes it with the target schema: analytics_staging, analytics_marts, ...
  One developer, one database: clean names are safe here. In a team, keep the prefix in dev.
#}
{% macro generate_schema_name(custom_schema_name, node) -%}
    {%- if custom_schema_name is none -%}
        {{ target.schema }}
    {%- else -%}
        {{ custom_schema_name | trim }}
    {%- endif -%}
{%- endmacro %}