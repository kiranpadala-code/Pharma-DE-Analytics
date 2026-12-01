SELECT
    rx_id,
    hcp_sk,
    account_sk,
    product_id,
    territory_id,
    TO_NUMBER(TO_CHAR(period_month, 'YYYYMMDD')) AS date_key,
    period_month,
    trx_count,
    nrx_count,
    refill_count,
    trx_change_vs_prior_month,
    market_trx,
    market_share_pct,
    days_supply_avg,
    channel,
    payer_type,
    formulary_status_at_time
FROM {{ ref('int_xponent__enriched') }}
