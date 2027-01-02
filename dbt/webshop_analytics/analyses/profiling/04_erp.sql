-- Profiling 04: ERP
-- Hungarian export: semicolons, Hungarian column names, decimal comma, dates like
-- 2026.11.05. and the Windows-1250 encoding. Every value arrives as text.


-- 1. Encoding: are the Hungarian letters readable after the load?
select nev as supplier_name, orszag as country
from raw_erp.suppliers
where nev ~ '[őűŐŰáéíóöúü]'
limit 5;


-- 2. Number formats: every digit becomes 9, so only the shape remains
select regexp_replace(netto, '[0-9]', '9', 'g') as net_amount_shape, count(*) as invoices
from raw_erp.invoices
group by 1
order by invoices desc
limit 10;


-- 3. Date formats
select regexp_replace(kelt, '[0-9]', '9', 'g') as invoice_date_shape, count(*) as invoices
from raw_erp.invoices
group by 1
order by invoices desc;


-- 4. The VAT rate written in several ways
select afa_kulcs as vat_rate_raw, count(*) as invoices
from raw_erp.invoices
group by 1
order by invoices desc;


-- 5. Document types: invoices and credit notes
select bizonylat_tipus as document_type, count(*) as documents
from raw_erp.invoices
group by 1
order by documents desc;


-- 6. VAT arithmetic: net + VAT = gross, and VAT = net x rate
--    The Hungarian numbers are parsed here only for the check: spaces removed,
--    decimal comma replaced by a point. HUF amounts are whole forints, so the
--    expected VAT is rounded to 0 decimals for HUF and to 2 decimals for EUR.
--    Differences of a few cents or forints are rounding on the invoice lines,
--    not errors: they are documented, and nothing is fixed.
with parsed as (
    select
        penznem                                                   as currency,
        replace(replace(netto, ' ', ''), ',', '.')::numeric       as net,
        replace(replace(afa_osszeg, ' ', ''), ',', '.')::numeric  as vat,
        replace(replace(brutto, ' ', ''), ',', '.')::numeric      as gross,
        replace(replace(replace(afa_kulcs, '%', ''), ' ', ''), ',', '.')::numeric as rate
    from raw_erp.invoices
),

checked as (
    select
        *,
        round(net * rate / 100, case when currency = 'HUF' then 0 else 2 end) as expected_vat
    from parsed
)

select
    currency,
    count(*)                                               as invoices,
    count(*) filter (where net + vat <> gross)             as net_plus_vat_not_gross,
    max(abs(net + vat - gross))                            as max_difference_gross,
    count(*) filter (where vat <> expected_vat)            as vat_not_net_times_rate,
    max(abs(vat - expected_vat))                           as max_difference_vat
from checked
group by currency
order by currency;


-- 7. Stock movements: the sign of the quantity per movement type
--    BEV = receipt, ELAD = sale, VISSZ = customer return, LELT = stock count
select
    mozgasnem                                                          as movement_type,
    count(*)                                                           as movements,
    count(*) filter (where replace(mennyiseg, ' ', '')::numeric > 0)  as positive,
    count(*) filter (where replace(mennyiseg, ' ', '')::numeric < 0)  as negative
from raw_erp.stock_movements
group by 1
order by movements desc;
