-- ============================================================================
-- FinSight Financial Intelligence Platform — Hardened Verification Suite
-- Database Name : finsight_db
-- Version       : 1.4.0 (Phase 3.0.5 / Phase 3.1: Permanent Installation & Verification)
-- Description   : Automated read-only catalog audit and persona validation:
--                 1. Table existence and row count verification
--                 2. Composite foreign key and referential constraint audit
--                 2B. Referential actions audit (ON UPDATE / ON DELETE RESTRICT)
--                 3. Composite unique keys and index audit
--                 4. Check constraints & accounting invariant audit
--                 5. Active trigger catalog audit (immutability + reversal triggers)
--                 6. Transaction-to-holding account consistency audit
--                 7. Transaction accounting sign & net formula compliance audit
--                 8. Persona-specific financial queries (Student, Business, Tech)
--                 9. Effective transaction status view & reversal audit
--                 10. Schema migrations version tracking ledger audit
-- ============================================================================

USE `finsight_db`;

SELECT '==================================================' AS '';
SELECT '  FINSIGHT HARDENED DATABASE AUDIT & VERIFICATION' AS '';
SELECT '==================================================' AS '';

-- ----------------------------------------------------------------------------
-- 1. Table Existence & Row Count Audit
-- ----------------------------------------------------------------------------
SELECT '--- 1. TABLE EXISTENCE & ROW COUNT AUDIT ---' AS section;

SELECT 
    table_name AS 'Table Name', 
    table_rows AS 'Estimated Rows',
    create_time AS 'Created Time'
FROM information_schema.tables
WHERE table_schema = 'finsight_db'
ORDER BY table_name;

-- ----------------------------------------------------------------------------
-- 2. Foreign Key Constraints Audit (Including Composite FKs)
-- ----------------------------------------------------------------------------
SELECT '--- 2. FOREIGN KEY CONSTRAINTS AUDIT ---' AS section;

SELECT 
    constraint_name AS 'Constraint Name',
    table_name AS 'Child Table',
    column_name AS 'Child Column',
    referenced_table_name AS 'Parent Table',
    referenced_column_name AS 'Parent Column'
FROM information_schema.key_column_usage
WHERE table_schema = 'finsight_db'
  AND referenced_table_name IS NOT NULL
ORDER BY table_name, constraint_name, ordinal_position;

-- ----------------------------------------------------------------------------
-- 2B. Referential Actions Audit (ON UPDATE / ON DELETE RESTRICT Verification)
-- ----------------------------------------------------------------------------
SELECT '--- 2B. REFERENTIAL ACTIONS AUDIT ---' AS section;

SELECT 
    constraint_name AS 'Constraint Name',
    table_name AS 'Child Table',
    referenced_table_name AS 'Parent Table',
    update_rule AS 'On Update Rule',
    delete_rule AS 'On Delete Rule'
FROM information_schema.referential_constraints
WHERE constraint_schema = 'finsight_db'
ORDER BY table_name, constraint_name;

-- ----------------------------------------------------------------------------
-- 3. Composite Unique Constraints & Indexes Audit
-- ----------------------------------------------------------------------------
SELECT '--- 3. UNIQUE KEYS & INDEXES AUDIT ---' AS section;

SELECT 
    table_name AS 'Table',
    index_name AS 'Index Name',
    non_unique AS 'Non-Unique (0=Unique)',
    column_name AS 'Column',
    seq_in_index AS 'Seq'
FROM information_schema.statistics
WHERE table_schema = 'finsight_db'
ORDER BY table_name, index_name, seq_in_index;

-- ----------------------------------------------------------------------------
-- 4. Check Constraints Audit
-- ----------------------------------------------------------------------------
SELECT '--- 4. CHECK CONSTRAINTS AUDIT ---' AS section;

SELECT 
    constraint_name AS 'Constraint Name',
    check_clause AS 'Check Clause'
FROM information_schema.check_constraints
WHERE constraint_schema = 'finsight_db'
ORDER BY constraint_name;

-- ----------------------------------------------------------------------------
-- 5. Active Database Triggers Audit
-- ----------------------------------------------------------------------------
SELECT '--- 5. ACTIVE DATABASE TRIGGERS AUDIT ---' AS section;

SELECT 
    trigger_name AS 'Trigger Name',
    event_manipulation AS 'Event',
    event_object_table AS 'Table',
    action_timing AS 'Timing'
FROM information_schema.triggers
WHERE trigger_schema = 'finsight_db'
ORDER BY event_object_table, trigger_name;

-- ----------------------------------------------------------------------------
-- 6. Transaction-to-Holding Account Consistency Audit
-- ----------------------------------------------------------------------------
SELECT '--- 6. TRANSACTION-TO-HOLDING ACCOUNT CONSISTENCY AUDIT ---' AS section;

SELECT 
    t.id AS txn_id,
    t.user_id,
    t.account_id AS txn_account_id,
    t.holding_id,
    h.account_id AS holding_account_id,
    h.asset_name,
    CASE 
        WHEN t.account_id = h.account_id THEN 'PASS: Consistent Account'
        ELSE 'FAIL: Account Mismatch'
    END AS consistency_status
FROM transactions t
JOIN portfolio_holdings h ON t.holding_id = h.id
ORDER BY t.id;

-- ----------------------------------------------------------------------------
-- 7. Transaction Accounting Sign & Net Formula Compliance Audit
-- ----------------------------------------------------------------------------
SELECT '--- 7. TRANSACTION ACCOUNTING NET FORMULA AUDIT ---' AS section;

SELECT 
    t.id AS txn_id,
    t.transaction_type,
    t.gross_amount,
    t.fee_amount,
    t.tax_amount,
    t.net_amount,
    CASE 
        WHEN t.transaction_type IN ('buy', 'withdrawal', 'fee') THEN
            CASE WHEN t.net_amount = -(t.gross_amount + t.fee_amount + t.tax_amount)
                 THEN 'PASS: Valid Outflow Formula'
                 ELSE 'FAIL: Formula Mismatch' END
        WHEN t.transaction_type IN ('deposit', 'sell', 'dividend', 'interest') THEN
            CASE WHEN t.net_amount = (t.gross_amount - t.fee_amount - t.tax_amount)
                 THEN 'PASS: Valid Inflow Formula'
                 ELSE 'FAIL: Formula Mismatch' END
        WHEN t.transaction_type = 'reversal' THEN
            'PASS: Reversal Verified by Trigger'
        ELSE 'UNKNOWN'
    END AS accounting_status
FROM transactions t
ORDER BY t.id;

-- ----------------------------------------------------------------------------
-- 8. Persona-Specific Financial Queries
-- ----------------------------------------------------------------------------
SELECT '--- 8A. STUDENT PERSONA PORTFOLIO & SAVINGS AUDIT ---' AS section;

SELECT 
    u.id AS user_id,
    u.name AS student_name,
    u.email,
    p.education_level,
    p.monthly_income,
    p.monthly_expenses,
    p.monthly_savings,
    COUNT(h.id) AS total_holdings,
    COALESCE(SUM(h.invested_amount), 0.00) AS total_invested,
    COALESCE(SUM(h.current_value), 0.00) AS total_portfolio_value,
    COALESCE(SUM(h.current_value) - SUM(h.invested_amount), 0.00) AS total_unrealized_pnl,
    ROUND(((SUM(h.current_value) - SUM(h.invested_amount)) / SUM(h.invested_amount)) * 100, 2) AS return_pct
FROM users u
JOIN user_profiles p ON u.id = p.user_id
LEFT JOIN portfolio_holdings h ON u.id = h.user_id AND h.is_active = TRUE
WHERE u.user_type = 'student'
GROUP BY u.id, u.name, u.email, p.education_level, p.monthly_income, p.monthly_expenses, p.monthly_savings;

SELECT 
    g.title AS goal_title,
    g.category,
    g.current_amount,
    g.target_amount,
    ROUND((g.current_amount / g.target_amount) * 100, 1) AS progress_pct,
    g.priority,
    g.status
FROM financial_goals g
JOIN users u ON g.user_id = u.id
WHERE u.user_type = 'student';

SELECT '--- 8B. BUSINESS PERSONA TREASURY & RUNWAY AUDIT ---' AS section;

SELECT 
    u.name AS entity_name,
    b.business_size,
    b.annual_revenue,
    b.monthly_operating_expenses AS monthly_burn,
    b.cash_reserves,
    b.short_term_liabilities,
    b.long_term_liabilities,
    ROUND(b.cash_reserves / b.monthly_operating_expenses, 2) AS calculated_runway_months,
    b.portfolio_beta,
    b.sharpe_ratio,
    COALESCE(SUM(h.current_value), 0.00) AS treasury_holdings_value
FROM users u
JOIN business_financial_details b ON u.id = b.user_id
LEFT JOIN portfolio_holdings h ON u.id = h.user_id AND h.is_active = TRUE
WHERE u.user_type = 'business'
GROUP BY u.name, b.business_size, b.annual_revenue, b.monthly_operating_expenses, b.cash_reserves, b.short_term_liabilities, b.long_term_liabilities, b.portfolio_beta, b.sharpe_ratio;

SELECT 
    h.ticker_symbol,
    h.asset_name,
    h.asset_type,
    h.sector,
    h.quantity,
    h.purchase_price,
    h.current_price,
    h.invested_amount,
    h.current_value,
    (h.current_value - h.invested_amount) AS profit_loss,
    ROUND(((h.current_value - h.invested_amount) / h.invested_amount) * 100, 2) AS return_pct
FROM portfolio_holdings h
JOIN users u ON h.user_id = u.id
WHERE u.user_type = 'business'
ORDER BY h.current_value DESC;

SELECT '--- 8C. TECH ENTERPRISE EXPENDITURE & VALUATION AUDIT ---' AS section;

SELECT 
    u.name AS enterprise_name,
    t.tech_industry,
    t.annual_tech_budget,
    t.monthly_tech_expenditure,
    t.cloud_infrastructure_spend AS cloud_spend,
    t.software_licensing_spend AS saas_spend,
    t.hardware_spend,
    t.cybersecurity_spend,
    t.cost_loss_exposure,
    COALESCE(SUM(h.current_value), 0.00) AS total_enterprise_assets_value
FROM users u
JOIN technology_expenditure t ON u.id = t.user_id
LEFT JOIN portfolio_holdings h ON u.id = h.user_id AND h.is_active = TRUE
WHERE u.user_type = 'tech'
GROUP BY u.name, t.tech_industry, t.annual_tech_budget, t.monthly_tech_expenditure, t.cloud_infrastructure_spend, t.software_licensing_spend, t.hardware_spend, t.cybersecurity_spend, t.cost_loss_exposure;

-- ----------------------------------------------------------------------------
-- 9. Immutable Ledger & Effective Status Audit
-- ----------------------------------------------------------------------------
SELECT '--- 9. EFFECTIVE TRANSACTION STATUS & REVERSAL AUDIT ---' AS section;

SELECT 
    t.id AS txn_id,
    t.user_id,
    t.account_id,
    t.transaction_type,
    t.transaction_status AS recorded_status,
    CASE 
        WHEN rev.id IS NOT NULL THEN 'reversed'
        ELSE t.transaction_status
    END AS effective_status,
    t.gross_amount,
    t.fee_amount,
    t.tax_amount,
    t.net_amount,
    t.reversal_of_transaction_id,
    rev.id AS reversed_by_txn_id,
    t.reference_number
FROM transactions t
LEFT JOIN transactions rev ON rev.reversal_of_transaction_id = t.id
ORDER BY t.id;

-- Net cash offset check for reversed transactions
SELECT 
    orig.id AS original_txn_id,
    orig.reference_number AS original_ref,
    orig.gross_amount AS original_gross,
    orig.fee_amount AS original_fee,
    orig.tax_amount AS original_tax,
    orig.net_amount AS original_net,
    rev.id AS reversal_txn_id,
    rev.reference_number AS reversal_ref,
    rev.gross_amount AS reversal_gross,
    rev.fee_amount AS reversal_fee,
    rev.tax_amount AS reversal_tax,
    rev.net_amount AS reversal_net,
    (orig.net_amount + rev.net_amount) AS net_cash_impact,
    CASE 
        WHEN (orig.net_amount + rev.net_amount) = 0.00 
         AND orig.gross_amount = rev.gross_amount
         AND orig.fee_amount = rev.fee_amount
         AND orig.tax_amount = rev.tax_amount
        THEN 'PASS: Exact Mirror & 0.00 Offset'
        ELSE 'FAIL: Mismatch'
    END AS offset_status
FROM transactions orig
JOIN transactions rev ON rev.reversal_of_transaction_id = orig.id;

-- ----------------------------------------------------------------------------
-- 10. Schema Migrations Ledger Audit
-- ----------------------------------------------------------------------------
SELECT '--- 10. SCHEMA MIGRATIONS LEDGER AUDIT ---' AS section;

SELECT 
    version AS 'Version',
    name AS 'Migration Name',
    status AS 'Status',
    applied_at AS 'Applied At'
FROM schema_migrations
ORDER BY version ASC;
