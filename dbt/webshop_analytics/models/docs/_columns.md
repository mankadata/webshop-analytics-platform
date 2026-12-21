{% docs col_order_id %}
Order identifier from the shop database. In staging one order can have several
rows (one per status change); from the intermediate layer on, one row per order.
{% enddocs %}

{% docs col_loaded_at %}
Lineage column: when the row was loaded into the raw layer by the ingestion job.
Used by `dbt source freshness`.
{% enddocs %}