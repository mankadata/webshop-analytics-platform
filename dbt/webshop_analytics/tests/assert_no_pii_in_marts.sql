-- Governance test: personal data must never reach the marts (privacy by design, DQ16).
-- Reads the dbt project graph: every marts model and column tagged / flagged as PII
-- is returned as a failing row. Passes when the list is empty.

{% set pii_columns = [] %}
{% if execute %}
    {% for node in graph.nodes.values()
         if node.resource_type == 'model' and node.fqn[1] == 'marts' %}
        {% if 'pii' in node.tags %}
            {% do pii_columns.append(node.name ~ ' (model)') %}
        {% endif %}
        {% for column in node.columns.values() %}
            {% if column.meta.get('pii') or 'pii' in column.tags %}
                {% do pii_columns.append(node.name ~ '.' ~ column.name) %}
            {% endif %}
        {% endfor %}
    {% endfor %}
{% endif %}

select pii_column
from (
    select cast(null as text) as pii_column
    {% for item in pii_columns %}
    union all select '{{ item }}'
    {% endfor %}
) as found
where pii_column is not null