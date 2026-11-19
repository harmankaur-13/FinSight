-- ============================================================================
-- FinSight Financial Intelligence Platform — Safe, Dynamic Seed Data
-- Database Name : finsight_db
-- Version       : 1.3.0 (Phase 3.0.4: Atomic Transactions & Rollback Safety)
-- Description   : Realistic sample demonstration data covering all three personas:
--                 1. Student Learner (Aman Sharma - student.demo@finsight.local)
--                 2. Business Treasury (Nexus Ventures - business.demo@finsight.local)
--                 3. Tech / Enterprise (Apex Technologies Enterprise - enterprise.demo@finsight.local)
-- Safety Invariants:
--   - ATOMIC EXECUTION: Entire seed process runs in a single transaction with
--     SQLEXCEPTION rollback handler; zero partial records if any error occurs.
--   - DYNAMIC RESOLUTION: Never assumes user IDs 1, 2, 3 or hardcoded primary keys.
--   - STRICT NON-COLLISION: Aborts immediately if non-demo users share demo emails.
--   - NON-DESTRUCTIVE: Never truncates, drops, or overwrites existing records.
--   - IDEMPOTENT: Re-running succeeds safely without duplicating or mutating records.
--   - LEDGER & HOLDING CONSISTENCY: Transaction 6 references the correct trading
--     account matching holding 4; reversals mirror gross/fee/tax and offset net.
-- ============================================================================

USE `finsight_db`;

DROP PROCEDURE IF EXISTS `sp_seed_finsight_demo_data`;

DELIMITER $$

CREATE PROCEDURE `sp_seed_finsight_demo_data`()
proc_block: BEGIN
    -- User ID variables
    DECLARE v_stu_user_id BIGINT UNSIGNED;
    DECLARE v_biz_user_id BIGINT UNSIGNED;
    DECLARE v_tech_user_id BIGINT UNSIGNED;

    -- Financial Account ID variables
    DECLARE v_stu_acc_demat BIGINT UNSIGNED;
    DECLARE v_stu_acc_savings BIGINT UNSIGNED;
    DECLARE v_biz_acc_current BIGINT UNSIGNED;
    DECLARE v_biz_acc_trading BIGINT UNSIGNED;
    DECLARE v_tech_acc_custody BIGINT UNSIGNED;
    DECLARE v_tech_acc_crypto BIGINT UNSIGNED;

    -- Holding ID variables
    DECLARE v_h_nifty BIGINT UNSIGNED;
    DECLARE v_h_bbond BIGINT UNSIGNED;
    DECLARE v_h_btc_stu BIGINT UNSIGNED;

    DECLARE v_h_infy BIGINT UNSIGNED;
    DECLARE v_h_hdfc BIGINT UNSIGNED;
    DECLARE v_h_rel BIGINT UNSIGNED;
    DECLARE v_h_tcs BIGINT UNSIGNED;
    DECLARE v_h_icici_bond BIGINT UNSIGNED;
    DECLARE v_h_embassy BIGINT UNSIGNED;

    DECLARE v_h_nvda BIGINT UNSIGNED;
    DECLARE v_h_msft BIGINT UNSIGNED;
    DECLARE v_h_amzn BIGINT UNSIGNED;
    DECLARE v_h_googl BIGINT UNSIGNED;
    DECLARE v_h_techbond BIGINT UNSIGNED;
    DECLARE v_h_btc_eth BIGINT UNSIGNED;

    -- Transaction ID variables for reversal linking
    DECLARE v_txn_biz_withdrawal_id BIGINT UNSIGNED;

    -- Verification variables
    DECLARE v_conflict_count INT DEFAULT 0;
    DECLARE v_non_demo_count INT DEFAULT 0;
    DECLARE v_demo_user_count INT DEFAULT 0;
    DECLARE v_profile_count INT DEFAULT 0;
    DECLARE v_account_count INT DEFAULT 0;
    DECLARE v_holding_count INT DEFAULT 0;
    DECLARE v_txn_count INT DEFAULT 0;
    DECLARE v_goal_count INT DEFAULT 0;
    DECLARE v_alloc_count INT DEFAULT 0;
    DECLARE v_hist_count INT DEFAULT 0;
    DECLARE v_biz_count INT DEFAULT 0;
    DECLARE v_tech_count INT DEFAULT 0;
    DECLARE v_pref_count INT DEFAULT 0;

    -- ------------------------------------------------------------------------
    -- Atomic Transaction Error Handler: Rollback on any SQLEXCEPTION
    -- ------------------------------------------------------------------------
    DECLARE EXIT HANDLER FOR SQLEXCEPTION
    BEGIN
        ROLLBACK;
        RESIGNAL;
    END;

    -- Begin atomic transaction for all seed operations
    START TRANSACTION;

    -- ------------------------------------------------------------------------
    -- 1. Safety Pre-check: Detect conflicting non-demo email collisions
    -- ------------------------------------------------------------------------
    SELECT COUNT(*) INTO v_conflict_count
    FROM `users`
    WHERE `email` IN (
        'student.demo@finsight.local',
        'business.demo@finsight.local',
        'enterprise.demo@finsight.local'
    ) AND `is_demo` = FALSE;

    IF v_conflict_count > 0 THEN
        SIGNAL SQLSTATE '45000'
        SET MESSAGE_TEXT = 'Seed aborted: Real/non-demo user exists with a reserved demo email address.';
    END IF;

    -- ------------------------------------------------------------------------
    -- 2. Resolve or Insert Core Demo Users (Auto-increment IDs, never hardcoded)
    -- ------------------------------------------------------------------------
    -- 2.1 Student User
    SELECT `id` INTO v_stu_user_id
    FROM `users`
    WHERE `email` = 'student.demo@finsight.local';

    IF v_stu_user_id IS NULL THEN
        INSERT INTO `users` (
            `email`, `password_hash`, `name`, `user_type`, `is_demo`, `needs_onboarding`, `created_at`
        ) VALUES (
            'student.demo@finsight.local',
            '$2a$12$e8kLQvG5Yl1o2bJb7r2yMe7u6aD9fG1hI3jK5lM7nO9pQ1rS3tU5v',
            'Aman Sharma',
            'student',
            TRUE,
            FALSE,
            '2026-09-01 09:00:00'
        );
        SET v_stu_user_id = LAST_INSERT_ID();
    END IF;

    -- 2.2 Business User
    SELECT `id` INTO v_biz_user_id
    FROM `users`
    WHERE `email` = 'business.demo@finsight.local';

    IF v_biz_user_id IS NULL THEN
        INSERT INTO `users` (
            `email`, `password_hash`, `name`, `user_type`, `is_demo`, `needs_onboarding`, `created_at`
        ) VALUES (
            'business.demo@finsight.local',
            '$2a$12$w3xYZ1a2b3c4d5e6f7g8h9i0j1k2l3m4n5o6p7q8r9s0t1u2v3w4x',
            'Nexus Ventures',
            'business',
            TRUE,
            FALSE,
            '2026-09-01 09:30:00'
        );
        SET v_biz_user_id = LAST_INSERT_ID();
    END IF;

    -- 2.3 Tech Enterprise User
    SELECT `id` INTO v_tech_user_id
    FROM `users`
    WHERE `email` = 'enterprise.demo@finsight.local';

    IF v_tech_user_id IS NULL THEN
        INSERT INTO `users` (
            `email`, `password_hash`, `name`, `user_type`, `is_demo`, `needs_onboarding`, `created_at`
        ) VALUES (
            'enterprise.demo@finsight.local',
            '$2a$12$z9y8x7w6v5u4t3s2r1q0p9o8n7m6l5k4j3i2h1g0f9e8d7c6b5a4z',
            'Apex Technologies Enterprise',
            'tech',
            TRUE,
            FALSE,
            '2026-09-01 10:00:00'
        );
        SET v_tech_user_id = LAST_INSERT_ID();
    END IF;

    -- ------------------------------------------------------------------------
    -- 3. Resolve or Insert User Profiles
    -- ------------------------------------------------------------------------
    IF NOT EXISTS (SELECT 1 FROM `user_profiles` WHERE `user_id` = v_stu_user_id) THEN
        INSERT INTO `user_profiles` (
            `user_id`, `currency`, `country`, `financial_objective`, `risk_tolerance`,
            `investment_experience`, `investment_horizon`, `education_level`, `income_source`,
            `monthly_income`, `monthly_expenses`, `monthly_savings`, `existing_savings`,
            `knowledge_level`, `learning_goals`
        ) VALUES (
            v_stu_user_id, 'INR', 'India', 'Wealth creation & disciplined compounding', 'Moderate',
            'Beginner', '3-5 years', 'Undergraduate', 'Allowance & Freelance', 15000.00, 11500.00, 3500.00, 20000.00,
            'Beginner', 'Understand index funds, automated rebalancing, and build emergency liquidity.'
        );
    END IF;

    IF NOT EXISTS (SELECT 1 FROM `user_profiles` WHERE `user_id` = v_biz_user_id) THEN
        INSERT INTO `user_profiles` (
            `user_id`, `currency`, `country`, `financial_objective`, `risk_tolerance`,
            `investment_experience`, `investment_horizon`, `education_level`, `income_source`,
            `monthly_income`, `monthly_expenses`, `monthly_savings`, `existing_savings`,
            `knowledge_level`, `learning_goals`
        ) VALUES (
            v_biz_user_id, 'INR', 'India', 'Corporate treasury preservation & liquidity buffer', 'Moderate',
            'Advanced', '1-3 years', NULL, NULL, NULL, NULL, NULL, NULL,
            'Advanced', 'Optimize working capital liquidity and manage corporate debt obligations.'
        );
    END IF;

    IF NOT EXISTS (SELECT 1 FROM `user_profiles` WHERE `user_id` = v_tech_user_id) THEN
        INSERT INTO `user_profiles` (
            `user_id`, `currency`, `country`, `financial_objective`, `risk_tolerance`,
            `investment_experience`, `investment_horizon`, `education_level`, `income_source`,
            `monthly_income`, `monthly_expenses`, `monthly_savings`, `existing_savings`,
            `knowledge_level`, `learning_goals`
        ) VALUES (
            v_tech_user_id, 'INR', 'India', 'Enterprise capital expansion & risk stress-testing', 'Aggressive',
            'Advanced', '5+ years', NULL, NULL, NULL, NULL, NULL, NULL,
            'Advanced', 'Stress-test semiconductor and cloud holdings across market crunch scenarios.'
        );
    END IF;

    -- ------------------------------------------------------------------------
    -- 4. Resolve or Insert Financial Accounts
    -- ------------------------------------------------------------------------
    -- Student Accounts
    SELECT `id` INTO v_stu_acc_demat
    FROM `financial_accounts`
    WHERE `user_id` = v_stu_user_id AND `account_name` = 'Zerodha Student Demat';

    IF v_stu_acc_demat IS NULL THEN
        INSERT INTO `financial_accounts` (
            `user_id`, `account_name`, `account_type`, `institution_name`, `account_number_mask`, `currency`, `current_balance`, `is_active`
        ) VALUES (
            v_stu_user_id, 'Zerodha Student Demat', 'brokerage', 'Zerodha Broking Ltd', '******4821', 'INR', 1200.00, TRUE
        );
        SET v_stu_acc_demat = LAST_INSERT_ID();
    END IF;

    SELECT `id` INTO v_stu_acc_savings
    FROM `financial_accounts`
    WHERE `user_id` = v_stu_user_id AND `account_name` = 'HDFC Student Savings';

    IF v_stu_acc_savings IS NULL THEN
        INSERT INTO `financial_accounts` (
            `user_id`, `account_name`, `account_type`, `institution_name`, `account_number_mask`, `currency`, `current_balance`, `is_active`
        ) VALUES (
            v_stu_user_id, 'HDFC Student Savings', 'bank', 'HDFC Bank Ltd', '******9102', 'INR', 4200.00, TRUE
        );
        SET v_stu_acc_savings = LAST_INSERT_ID();
    END IF;

    -- Business Accounts
    SELECT `id` INTO v_biz_acc_current
    FROM `financial_accounts`
    WHERE `user_id` = v_biz_user_id AND `account_name` = 'ICICI Corporate Treasury Current';

    IF v_biz_acc_current IS NULL THEN
        INSERT INTO `financial_accounts` (
            `user_id`, `account_name`, `account_type`, `institution_name`, `account_number_mask`, `currency`, `current_balance`, `is_active`
        ) VALUES (
            v_biz_user_id, 'ICICI Corporate Treasury Current', 'bank', 'ICICI Bank Ltd', '******3319', 'INR', 450000.00, TRUE
        );
        SET v_biz_acc_current = LAST_INSERT_ID();
    END IF;

    SELECT `id` INTO v_biz_acc_trading
    FROM `financial_accounts`
    WHERE `user_id` = v_biz_user_id AND `account_name` = 'Kotak Institutional Trading';

    IF v_biz_acc_trading IS NULL THEN
        INSERT INTO `financial_accounts` (
            `user_id`, `account_name`, `account_type`, `institution_name`, `account_number_mask`, `currency`, `current_balance`, `is_active`
        ) VALUES (
            v_biz_user_id, 'Kotak Institutional Trading', 'brokerage', 'Kotak Securities Ltd', '******7741', 'INR', 75000.00, TRUE
        );
        SET v_biz_acc_trading = LAST_INSERT_ID();
    END IF;

    -- Tech Enterprise Accounts
    SELECT `id` INTO v_tech_acc_custody
    FROM `financial_accounts`
    WHERE `user_id` = v_tech_user_id AND `account_name` = 'BNY Mellon Global Treasury Custody';

    IF v_tech_acc_custody IS NULL THEN
        INSERT INTO `financial_accounts` (
            `user_id`, `account_name`, `account_type`, `institution_name`, `account_number_mask`, `currency`, `current_balance`, `is_active`
        ) VALUES (
            v_tech_user_id, 'BNY Mellon Global Treasury Custody', 'treasury', 'BNY Mellon', '******8820', 'INR', 2500000.00, TRUE
        );
        SET v_tech_acc_custody = LAST_INSERT_ID();
    END IF;

    SELECT `id` INTO v_tech_acc_crypto
    FROM `financial_accounts`
    WHERE `user_id` = v_tech_user_id AND `account_name` = 'Coinbase Institutional Cold Vault';

    IF v_tech_acc_crypto IS NULL THEN
        INSERT INTO `financial_accounts` (
            `user_id`, `account_name`, `account_type`, `institution_name`, `account_number_mask`, `currency`, `current_balance`, `is_active`
        ) VALUES (
            v_tech_user_id, 'Coinbase Institutional Cold Vault', 'crypto_wallet', 'Coinbase Custody Trust', '******0199', 'INR', 500000.00, TRUE
        );
        SET v_tech_acc_crypto = LAST_INSERT_ID();
    END IF;

    -- ------------------------------------------------------------------------
    -- 5. Resolve or Insert Portfolio Holdings
    -- ------------------------------------------------------------------------
    -- Student Holdings
    SELECT `id` INTO v_h_nifty
    FROM `portfolio_holdings`
    WHERE `user_id` = v_stu_user_id AND `account_id` = v_stu_acc_demat AND `ticker_symbol` = 'NIFTY50';

    IF v_h_nifty IS NULL THEN
        INSERT INTO `portfolio_holdings` (
            `user_id`, `account_id`, `asset_name`, `ticker_symbol`, `asset_type`, `sector`,
            `valuation_method`, `quantity`, `purchase_price`, `current_price`,
            `invested_amount`, `current_value`, `target_allocation_pct`, `liquidity_classification`, `is_active`
        ) VALUES (
            v_stu_user_id, v_stu_acc_demat, 'UTI Nifty 50 Index Fund', 'NIFTY50', 'Mutual Funds', 'Equities',
            'manual', NULL, NULL, NULL, 14000.00, 15240.00, 60.00, 'liquid', TRUE
        );
        SET v_h_nifty = LAST_INSERT_ID();
    END IF;

    SELECT `id` INTO v_h_bbond
    FROM `portfolio_holdings`
    WHERE `user_id` = v_stu_user_id AND `account_id` = v_stu_acc_demat AND `ticker_symbol` = 'BBOND2030';

    IF v_h_bbond IS NULL THEN
        INSERT INTO `portfolio_holdings` (
            `user_id`, `account_id`, `asset_name`, `ticker_symbol`, `asset_type`, `sector`,
            `valuation_method`, `quantity`, `purchase_price`, `current_price`,
            `invested_amount`, `current_value`, `target_allocation_pct`, `liquidity_classification`, `is_active`
        ) VALUES (
            v_stu_user_id, v_stu_acc_demat, 'Bharat Bond ETF April 2030', 'BBOND2030', 'Bonds', 'Fixed Income',
            'quantity_price', 6.000000, 1000.0000, 1060.0000, 6000.00, 6360.00, 25.00, 'liquid', TRUE
        );
        SET v_h_bbond = LAST_INSERT_ID();
    END IF;

    SELECT `id` INTO v_h_btc_stu
    FROM `portfolio_holdings`
    WHERE `user_id` = v_stu_user_id AND `account_id` = v_stu_acc_demat AND `ticker_symbol` = 'BTC';

    IF v_h_btc_stu IS NULL THEN
        INSERT INTO `portfolio_holdings` (
            `user_id`, `account_id`, `asset_name`, `ticker_symbol`, `asset_type`, `sector`,
            `valuation_method`, `quantity`, `purchase_price`, `current_price`,
            `invested_amount`, `current_value`, `target_allocation_pct`, `liquidity_classification`, `is_active`
        ) VALUES (
            v_stu_user_id, v_stu_acc_demat, 'Bitcoin Reserve Sleeve', 'BTC', 'Crypto', 'Digital Assets',
            'quantity_price', 0.000600, 5000000.0000, 6333333.3333, 3000.00, 3800.00, 15.00, 'liquid', TRUE
        );
        SET v_h_btc_stu = LAST_INSERT_ID();
    END IF;

    -- Business Holdings
    SELECT `id` INTO v_h_infy
    FROM `portfolio_holdings`
    WHERE `user_id` = v_biz_user_id AND `account_id` = v_biz_acc_trading AND `ticker_symbol` = 'INFY';

    IF v_h_infy IS NULL THEN
        INSERT INTO `portfolio_holdings` (
            `user_id`, `account_id`, `asset_name`, `ticker_symbol`, `asset_type`, `sector`,
            `valuation_method`, `quantity`, `purchase_price`, `current_price`,
            `invested_amount`, `current_value`, `target_allocation_pct`, `liquidity_classification`, `is_active`
        ) VALUES (
            v_biz_user_id, v_biz_acc_trading, 'Infosys Ltd', 'INFY', 'Stocks', 'Technology',
            'quantity_price', 250.000000, 1600.0000, 1680.0000, 400000.00, 420000.00, 22.80, 'ultra_liquid', TRUE
        );
        SET v_h_infy = LAST_INSERT_ID();
    END IF;

    SELECT `id` INTO v_h_hdfc
    FROM `portfolio_holdings`
    WHERE `user_id` = v_biz_user_id AND `account_id` = v_biz_acc_trading AND `ticker_symbol` = 'HDFCBANK';

    IF v_h_hdfc IS NULL THEN
        INSERT INTO `portfolio_holdings` (
            `user_id`, `account_id`, `asset_name`, `ticker_symbol`, `asset_type`, `sector`,
            `valuation_method`, `quantity`, `purchase_price`, `current_price`,
            `invested_amount`, `current_value`, `target_allocation_pct`, `liquidity_classification`, `is_active`
        ) VALUES (
            v_biz_user_id, v_biz_acc_trading, 'HDFC Bank Ltd', 'HDFCBANK', 'Stocks', 'Banking',
            'quantity_price', 250.000000, 1500.0000, 1540.0000, 375000.00, 385000.00, 20.90, 'ultra_liquid', TRUE
        );
        SET v_h_hdfc = LAST_INSERT_ID();
    END IF;

    SELECT `id` INTO v_h_rel
    FROM `portfolio_holdings`
    WHERE `user_id` = v_biz_user_id AND `account_id` = v_biz_acc_trading AND `ticker_symbol` = 'RELIANCE';

    IF v_h_rel IS NULL THEN
        INSERT INTO `portfolio_holdings` (
            `user_id`, `account_id`, `asset_name`, `ticker_symbol`, `asset_type`, `sector`,
            `valuation_method`, `quantity`, `purchase_price`, `current_price`,
            `invested_amount`, `current_value`, `target_allocation_pct`, `liquidity_classification`, `is_active`
        ) VALUES (
            v_biz_user_id, v_biz_acc_trading, 'Reliance Industries Ltd', 'RELIANCE', 'Stocks', 'Energy / Conglomerate',
            'quantity_price', 120.000000, 2800.0000, 2833.3333, 336000.00, 340000.00, 18.50, 'ultra_liquid', TRUE
        );
        SET v_h_rel = LAST_INSERT_ID();
    END IF;

    SELECT `id` INTO v_h_tcs
    FROM `portfolio_holdings`
    WHERE `user_id` = v_biz_user_id AND `account_id` = v_biz_acc_trading AND `ticker_symbol` = 'TCS';

    IF v_h_tcs IS NULL THEN
        INSERT INTO `portfolio_holdings` (
            `user_id`, `account_id`, `asset_name`, `ticker_symbol`, `asset_type`, `sector`,
            `valuation_method`, `quantity`, `purchase_price`, `current_price`,
            `invested_amount`, `current_value`, `target_allocation_pct`, `liquidity_classification`, `is_active`
        ) VALUES (
            v_biz_user_id, v_biz_acc_trading, 'Tata Consultancy Services', 'TCS', 'Stocks', 'IT Services',
            'quantity_price', 75.000000, 4000.0000, 3866.6667, 300000.00, 290000.00, 15.70, 'ultra_liquid', TRUE
        );
        SET v_h_tcs = LAST_INSERT_ID();
    END IF;

    SELECT `id` INTO v_h_icici_bond
    FROM `portfolio_holdings`
    WHERE `user_id` = v_biz_user_id AND `account_id` = v_biz_acc_current AND `ticker_symbol` = 'ICICIBOND';

    IF v_h_icici_bond IS NULL THEN
        INSERT INTO `portfolio_holdings` (
            `user_id`, `account_id`, `asset_name`, `ticker_symbol`, `asset_type`, `sector`,
            `valuation_method`, `quantity`, `purchase_price`, `current_price`,
            `invested_amount`, `current_value`, `target_allocation_pct`, `liquidity_classification`, `is_active`
        ) VALUES (
            v_biz_user_id, v_biz_acc_current, 'ICICI Corporate Bond Fund', 'ICICIBOND', 'Bonds', 'Fixed Income',
            'manual', NULL, NULL, NULL, 225000.00, 230000.00, 12.50, 'liquid', TRUE
        );
        SET v_h_icici_bond = LAST_INSERT_ID();
    END IF;

    SELECT `id` INTO v_h_embassy
    FROM `portfolio_holdings`
    WHERE `user_id` = v_biz_user_id AND `account_id` = v_biz_acc_trading AND `ticker_symbol` = 'EMBASSY';

    IF v_h_embassy IS NULL THEN
        INSERT INTO `portfolio_holdings` (
            `user_id`, `account_id`, `asset_name`, `ticker_symbol`, `asset_type`, `sector`,
            `valuation_method`, `quantity`, `purchase_price`, `current_price`,
            `invested_amount`, `current_value`, `target_allocation_pct`, `liquidity_classification`, `is_active`
        ) VALUES (
            v_biz_user_id, v_biz_acc_trading, 'Embassy Office Parks REIT', 'EMBASSY', 'Real Estate', 'Real Estate',
            'quantity_price', 500.000000, 340.0000, 354.0000, 170000.00, 177000.00, 9.60, 'semi_liquid', TRUE
        );
        SET v_h_embassy = LAST_INSERT_ID();
    END IF;

    -- Tech Enterprise Holdings
    SELECT `id` INTO v_h_nvda
    FROM `portfolio_holdings`
    WHERE `user_id` = v_tech_user_id AND `account_id` = v_tech_acc_custody AND `ticker_symbol` = 'NVDA';

    IF v_h_nvda IS NULL THEN
        INSERT INTO `portfolio_holdings` (
            `user_id`, `account_id`, `asset_name`, `ticker_symbol`, `asset_type`, `sector`,
            `valuation_method`, `quantity`, `purchase_price`, `current_price`,
            `invested_amount`, `current_value`, `target_allocation_pct`, `liquidity_classification`, `is_active`
        ) VALUES (
            v_tech_user_id, v_tech_acc_custody, 'NVIDIA Corporation', 'NVDA', 'Stocks', 'Semiconductors & AI',
            'quantity_price', 1250.000000, 8000.0000, 10000.0000, 10000000.00, 12500000.00, 25.90, 'liquid', TRUE
        );
        SET v_h_nvda = LAST_INSERT_ID();
    END IF;

    SELECT `id` INTO v_h_msft
    FROM `portfolio_holdings`
    WHERE `user_id` = v_tech_user_id AND `account_id` = v_tech_acc_custody AND `ticker_symbol` = 'MSFT';

    IF v_h_msft IS NULL THEN
        INSERT INTO `portfolio_holdings` (
            `user_id`, `account_id`, `asset_name`, `ticker_symbol`, `asset_type`, `sector`,
            `valuation_method`, `quantity`, `purchase_price`, `current_price`,
            `invested_amount`, `current_value`, `target_allocation_pct`, `liquidity_classification`, `is_active`
        ) VALUES (
            v_tech_user_id, v_tech_acc_custody, 'Microsoft Corporation Cloud Unit', 'MSFT', 'Stocks', 'Cloud SaaS',
            'quantity_price', 3500.000000, 2800.0000, 3142.8571, 9800000.00, 11000000.00, 22.80, 'liquid', TRUE
        );
        SET v_h_msft = LAST_INSERT_ID();
    END IF;

    SELECT `id` INTO v_h_amzn
    FROM `portfolio_holdings`
    WHERE `user_id` = v_tech_user_id AND `account_id` = v_tech_acc_custody AND `ticker_symbol` = 'AMZN';

    IF v_h_amzn IS NULL THEN
        INSERT INTO `portfolio_holdings` (
            `user_id`, `account_id`, `asset_name`, `ticker_symbol`, `asset_type`, `sector`,
            `valuation_method`, `quantity`, `purchase_price`, `current_price`,
            `invested_amount`, `current_value`, `target_allocation_pct`, `liquidity_classification`, `is_active`
        ) VALUES (
            v_tech_user_id, v_tech_acc_custody, 'Amazon AWS Infrastructure ETF', 'AMZN', 'ETFs', 'Cloud Compute',
            'quantity_price', 6500.000000, 1150.0000, 1307.6923, 7475000.00, 8500000.00, 17.60, 'liquid', TRUE
        );
        SET v_h_amzn = LAST_INSERT_ID();
    END IF;

    SELECT `id` INTO v_h_googl
    FROM `portfolio_holdings`
    WHERE `user_id` = v_tech_user_id AND `account_id` = v_tech_acc_custody AND `ticker_symbol` = 'GOOGL';

    IF v_h_googl IS NULL THEN
        INSERT INTO `portfolio_holdings` (
            `user_id`, `account_id`, `asset_name`, `ticker_symbol`, `asset_type`, `sector`,
            `valuation_method`, `quantity`, `purchase_price`, `current_price`,
            `invested_amount`, `current_value`, `target_allocation_pct`, `liquidity_classification`, `is_active`
        ) VALUES (
            v_tech_user_id, v_tech_acc_custody, 'Alphabet DeepMind Tech', 'GOOGL', 'Stocks', 'AI Platforms',
            'quantity_price', 4000.000000, 1400.0000, 1550.0000, 5600000.00, 6200000.00, 12.90, 'liquid', TRUE
        );
        SET v_h_googl = LAST_INSERT_ID();
    END IF;

    SELECT `id` INTO v_h_techbond
    FROM `portfolio_holdings`
    WHERE `user_id` = v_tech_user_id AND `account_id` = v_tech_acc_custody AND `ticker_symbol` = 'TECHBOND';

    IF v_h_techbond IS NULL THEN
        INSERT INTO `portfolio_holdings` (
            `user_id`, `account_id`, `asset_name`, `ticker_symbol`, `asset_type`, `sector`,
            `valuation_method`, `quantity`, `purchase_price`, `current_price`,
            `invested_amount`, `current_value`, `target_allocation_pct`, `liquidity_classification`, `is_active`
        ) VALUES (
            v_tech_user_id, v_tech_acc_custody, 'Sovereign Tech Bond ETF', 'TECHBOND', 'Bonds', 'Fixed Income',
            'manual', NULL, NULL, NULL, 5200000.00, 5500000.00, 11.40, 'liquid', TRUE
        );
        SET v_h_techbond = LAST_INSERT_ID();
    END IF;

    SELECT `id` INTO v_h_btc_eth
    FROM `portfolio_holdings`
    WHERE `user_id` = v_tech_user_id AND `account_id` = v_tech_acc_crypto AND `ticker_symbol` = 'BTC-ETH';

    IF v_h_btc_eth IS NULL THEN
        INSERT INTO `portfolio_holdings` (
            `user_id`, `account_id`, `asset_name`, `ticker_symbol`, `asset_type`, `sector`,
            `valuation_method`, `quantity`, `purchase_price`, `current_price`,
            `invested_amount`, `current_value`, `target_allocation_pct`, `liquidity_classification`, `is_active`
        ) VALUES (
            v_tech_user_id, v_tech_acc_crypto, 'Enterprise Digital Treasury Reserves', 'BTC-ETH', 'Crypto', 'Digital Assets',
            'manual', NULL, NULL, NULL, 3200000.00, 4500000.00, 9.30, 'semi_liquid', TRUE
        );
        SET v_h_btc_eth = LAST_INSERT_ID();
    END IF;

    -- ------------------------------------------------------------------------
    -- 6. Resolve or Insert Transactions
    -- ------------------------------------------------------------------------
    -- Student Transactions (1, 2, 3)
    IF NOT EXISTS (SELECT 1 FROM `transactions` WHERE `reference_number` = 'TXN-STU-20260902-001') THEN
        INSERT INTO `transactions` (
            `user_id`, `account_id`, `holding_id`, `transaction_type`, `transaction_status`,
            `quantity`, `unit_price`, `gross_amount`, `fee_amount`, `tax_amount`, `net_amount`,
            `currency`, `transaction_date`, `reversal_of_transaction_id`, `reference_number`, `notes`
        ) VALUES (
            v_stu_user_id, v_stu_acc_savings, NULL, 'deposit', 'completed',
            NULL, NULL, 10000.00, 0.00, 0.00, 10000.00,
            'INR', '2026-09-02 10:15:00', NULL, 'TXN-STU-20260902-001', 'Initial savings deposit to bank account'
        );
    END IF;

    IF NOT EXISTS (SELECT 1 FROM `transactions` WHERE `reference_number` = 'TXN-STU-20260905-002') THEN
        INSERT INTO `transactions` (
            `user_id`, `account_id`, `holding_id`, `transaction_type`, `transaction_status`,
            `quantity`, `unit_price`, `gross_amount`, `fee_amount`, `tax_amount`, `net_amount`,
            `currency`, `transaction_date`, `reversal_of_transaction_id`, `reference_number`, `notes`
        ) VALUES (
            v_stu_user_id, v_stu_acc_demat, v_h_nifty, 'buy', 'completed',
            NULL, NULL, 3500.00, 0.00, 0.00, -3500.00,
            'INR', '2026-09-05 11:30:00', NULL, 'TXN-STU-20260905-002', 'Monthly SIP into UTI Nifty 50 Index Fund'
        );
    END IF;

    IF NOT EXISTS (SELECT 1 FROM `transactions` WHERE `reference_number` = 'TXN-STU-20260910-003') THEN
        INSERT INTO `transactions` (
            `user_id`, `account_id`, `holding_id`, `transaction_type`, `transaction_status`,
            `quantity`, `unit_price`, `gross_amount`, `fee_amount`, `tax_amount`, `net_amount`,
            `currency`, `transaction_date`, `reversal_of_transaction_id`, `reference_number`, `notes`
        ) VALUES (
            v_stu_user_id, v_stu_acc_demat, v_h_bbond, 'buy', 'completed',
            6.000000, 1000.0000, 6000.00, 15.00, 5.00, -6020.00,
            'INR', '2026-09-10 14:00:00', NULL, 'TXN-STU-20260910-003', 'Purchased 6 units of Bharat Bond ETF'
        );
    END IF;

    -- Business Transactions (4, 5, 6, 7, 8)
    IF NOT EXISTS (SELECT 1 FROM `transactions` WHERE `reference_number` = 'TXN-BIZ-20260915-001') THEN
        INSERT INTO `transactions` (
            `user_id`, `account_id`, `holding_id`, `transaction_type`, `transaction_status`,
            `quantity`, `unit_price`, `gross_amount`, `fee_amount`, `tax_amount`, `net_amount`,
            `currency`, `transaction_date`, `reversal_of_transaction_id`, `reference_number`, `notes`
        ) VALUES (
            v_biz_user_id, v_biz_acc_trading, v_h_infy, 'buy', 'completed',
            250.000000, 1600.0000, 400000.00, 200.00, 400.00, -400600.00,
            'INR', '2026-09-15 10:00:00', NULL, 'TXN-BIZ-20260915-001', 'Acquired 250 INFY shares for treasury portfolio'
        );
    END IF;

    IF NOT EXISTS (SELECT 1 FROM `transactions` WHERE `reference_number` = 'TXN-BIZ-20260918-002') THEN
        INSERT INTO `transactions` (
            `user_id`, `account_id`, `holding_id`, `transaction_type`, `transaction_status`,
            `quantity`, `unit_price`, `gross_amount`, `fee_amount`, `tax_amount`, `net_amount`,
            `currency`, `transaction_date`, `reversal_of_transaction_id`, `reference_number`, `notes`
        ) VALUES (
            v_biz_user_id, v_biz_acc_trading, v_h_hdfc, 'buy', 'completed',
            250.000000, 1500.0000, 375000.00, 187.50, 375.00, -375562.50,
            'INR', '2026-09-18 11:15:00', NULL, 'TXN-BIZ-20260918-002', 'Acquired 250 HDFCBANK shares for treasury balance'
        );
    END IF;

    -- Transaction 6: Corrected account_id = v_biz_acc_trading (Kotak Trading) to match Holding 4 (INFY)
    IF NOT EXISTS (SELECT 1 FROM `transactions` WHERE `reference_number` = 'TXN-BIZ-20261001-003') THEN
        INSERT INTO `transactions` (
            `user_id`, `account_id`, `holding_id`, `transaction_type`, `transaction_status`,
            `quantity`, `unit_price`, `gross_amount`, `fee_amount`, `tax_amount`, `net_amount`,
            `currency`, `transaction_date`, `reversal_of_transaction_id`, `reference_number`, `notes`
        ) VALUES (
            v_biz_user_id, v_biz_acc_trading, v_h_infy, 'dividend', 'completed',
            NULL, NULL, 4500.00, 0.00, 450.00, 4050.00,
            'INR', '2026-10-01 12:00:00', NULL, 'TXN-BIZ-20261001-003', 'Interim dividend credited on INFY holdings in trading account'
        );
    END IF;

    -- Transaction 7: Original withdrawal (to be reversed)
    SELECT `id` INTO v_txn_biz_withdrawal_id
    FROM `transactions`
    WHERE `reference_number` = 'TXN-BIZ-20261010-004';

    IF v_txn_biz_withdrawal_id IS NULL THEN
        INSERT INTO `transactions` (
            `user_id`, `account_id`, `holding_id`, `transaction_type`, `transaction_status`,
            `quantity`, `unit_price`, `gross_amount`, `fee_amount`, `tax_amount`, `net_amount`,
            `currency`, `transaction_date`, `reversal_of_transaction_id`, `reference_number`, `notes`
        ) VALUES (
            v_biz_user_id, v_biz_acc_current, NULL, 'withdrawal', 'completed',
            NULL, NULL, 50000.00, 0.00, 0.00, -50000.00,
            'INR', '2026-10-10 15:30:00', NULL, 'TXN-BIZ-20261010-004', 'Erroneous external treasury transfer (reversed via TXN-BIZ-20261010-REV)'
        );
        SET v_txn_biz_withdrawal_id = LAST_INSERT_ID();
    END IF;

    -- Transaction 8: Reversal of Transaction 7 (mirrors gross, fee, tax; net = -net_orig)
    IF NOT EXISTS (SELECT 1 FROM `transactions` WHERE `reference_number` = 'TXN-BIZ-20261010-REV') THEN
        INSERT INTO `transactions` (
            `user_id`, `account_id`, `holding_id`, `transaction_type`, `transaction_status`,
            `quantity`, `unit_price`, `gross_amount`, `fee_amount`, `tax_amount`, `net_amount`,
            `currency`, `transaction_date`, `reversal_of_transaction_id`, `reference_number`, `notes`
        ) VALUES (
            v_biz_user_id, v_biz_acc_current, NULL, 'reversal', 'completed',
            NULL, NULL, 50000.00, 0.00, 0.00, 50000.00,
            'INR', '2026-10-10 16:45:00', v_txn_biz_withdrawal_id, 'TXN-BIZ-20261010-REV', 'Compensating reversal credit for TXN-BIZ-20261010-004; restores treasury balance'
        );
    END IF;

    -- Tech Enterprise Transactions (9, 10)
    IF NOT EXISTS (SELECT 1 FROM `transactions` WHERE `reference_number` = 'TXN-TEC-20260905-001') THEN
        INSERT INTO `transactions` (
            `user_id`, `account_id`, `holding_id`, `transaction_type`, `transaction_status`,
            `quantity`, `unit_price`, `gross_amount`, `fee_amount`, `tax_amount`, `net_amount`,
            `currency`, `transaction_date`, `reversal_of_transaction_id`, `reference_number`, `notes`
        ) VALUES (
            v_tech_user_id, v_tech_acc_custody, v_h_nvda, 'buy', 'completed',
            1250.000000, 8000.0000, 10000000.00, 2500.00, 10000.00, -10012500.00,
            'INR', '2026-09-05 09:45:00', NULL, 'TXN-TEC-20260905-001', 'Enterprise allocation: 1,250 NVDA semiconductor shares'
        );
    END IF;

    IF NOT EXISTS (SELECT 1 FROM `transactions` WHERE `reference_number` = 'TXN-TEC-20260908-002') THEN
        INSERT INTO `transactions` (
            `user_id`, `account_id`, `holding_id`, `transaction_type`, `transaction_status`,
            `quantity`, `unit_price`, `gross_amount`, `fee_amount`, `tax_amount`, `net_amount`,
            `currency`, `transaction_date`, `reversal_of_transaction_id`, `reference_number`, `notes`
        ) VALUES (
            v_tech_user_id, v_tech_acc_custody, v_h_msft, 'buy', 'completed',
            3500.000000, 2800.0000, 9800000.00, 2450.00, 9800.00, -9812250.00,
            'INR', '2026-09-08 14:20:00', NULL, 'TXN-TEC-20260908-002', 'Enterprise allocation: 3,500 MSFT cloud computing shares'
        );
    END IF;

    -- ------------------------------------------------------------------------
    -- 7. Resolve or Insert Financial Goals
    -- ------------------------------------------------------------------------
    -- Student Goals
    IF NOT EXISTS (SELECT 1 FROM `financial_goals` WHERE `user_id` = v_stu_user_id AND `title` = 'Emergency Fund') THEN
        INSERT INTO `financial_goals` (`user_id`, `title`, `category`, `target_amount`, `current_amount`, `monthly_contribution`, `target_date`, `priority`, `status`, `currency`)
        VALUES (v_stu_user_id, 'Emergency Fund', 'emergency_fund', 30000.00, 20000.00, 1500.00, '2027-03-31', 'Critical', 'in_progress', 'INR');
    END IF;

    IF NOT EXISTS (SELECT 1 FROM `financial_goals` WHERE `user_id` = v_stu_user_id AND `title` = 'First ₹50,000 Milestone') THEN
        INSERT INTO `financial_goals` (`user_id`, `title`, `category`, `target_amount`, `current_amount`, `monthly_contribution`, `target_date`, `priority`, `status`, `currency`)
        VALUES (v_stu_user_id, 'First ₹50,000 Milestone', 'milestone', 50000.00, 25400.00, 1500.00, '2027-08-31', 'High', 'in_progress', 'INR');
    END IF;

    IF NOT EXISTS (SELECT 1 FROM `financial_goals` WHERE `user_id` = v_stu_user_id AND `title` = 'Annual Book & Course Fund') THEN
        INSERT INTO `financial_goals` (`user_id`, `title`, `category`, `target_amount`, `current_amount`, `monthly_contribution`, `target_date`, `priority`, `status`, `currency`)
        VALUES (v_stu_user_id, 'Annual Book & Course Fund', 'education', 10000.00, 7500.00, 500.00, '2026-12-31', 'Medium', 'in_progress', 'INR');
    END IF;

    -- Business Goals
    IF NOT EXISTS (SELECT 1 FROM `financial_goals` WHERE `user_id` = v_biz_user_id AND `title` = 'Corporate Treasury Liquidity Buffer') THEN
        INSERT INTO `financial_goals` (`user_id`, `title`, `category`, `target_amount`, `current_amount`, `monthly_contribution`, `target_date`, `priority`, `status`, `currency`)
        VALUES (v_biz_user_id, 'Corporate Treasury Liquidity Buffer', 'working_capital', 5000000.00, 3500000.00, 250000.00, '2027-06-30', 'High', 'in_progress', 'INR');
    END IF;

    IF NOT EXISTS (SELECT 1 FROM `financial_goals` WHERE `user_id` = v_biz_user_id AND `title` = 'Annual Corporate Tax Provision') THEN
        INSERT INTO `financial_goals` (`user_id`, `title`, `category`, `target_amount`, `current_amount`, `monthly_contribution`, `target_date`, `priority`, `status`, `currency`)
        VALUES (v_biz_user_id, 'Annual Corporate Tax Provision', 'capex', 2000000.00, 1500000.00, 100000.00, '2027-03-31', 'Critical', 'in_progress', 'INR');
    END IF;

    -- Tech Goals
    IF NOT EXISTS (SELECT 1 FROM `financial_goals` WHERE `user_id` = v_tech_user_id AND `title` = 'Cloud Native Infrastructure Reserve') THEN
        INSERT INTO `financial_goals` (`user_id`, `title`, `category`, `target_amount`, `current_amount`, `monthly_contribution`, `target_date`, `priority`, `status`, `currency`)
        VALUES (v_tech_user_id, 'Cloud Native Infrastructure Reserve', 'acquisition', 30000000.00, 22000000.00, 1500000.00, '2027-12-31', 'High', 'in_progress', 'INR');
    END IF;

    IF NOT EXISTS (SELECT 1 FROM `financial_goals` WHERE `user_id` = v_tech_user_id AND `title` = 'AI GPU Cluster Expansion Fund') THEN
        INSERT INTO `financial_goals` (`user_id`, `title`, `category`, `target_amount`, `current_amount`, `monthly_contribution`, `target_date`, `priority`, `status`, `currency`)
        VALUES (v_tech_user_id, 'AI GPU Cluster Expansion Fund', 'capex', 15000000.00, 9500000.00, 1000000.00, '2027-09-30', 'Critical', 'in_progress', 'INR');
    END IF;

    -- ------------------------------------------------------------------------
    -- 8. Resolve or Insert Target Allocations
    -- ------------------------------------------------------------------------
    -- Student Targets
    IF NOT EXISTS (SELECT 1 FROM `target_allocations` WHERE `user_id` = v_stu_user_id AND `asset_class` = 'Stocks') THEN
        INSERT INTO `target_allocations` (`user_id`, `asset_class`, `target_percentage`, `color_hex`)
        VALUES (v_stu_user_id, 'Stocks', 60.00, '#2e7d66');
    END IF;
    IF NOT EXISTS (SELECT 1 FROM `target_allocations` WHERE `user_id` = v_stu_user_id AND `asset_class` = 'Bonds') THEN
        INSERT INTO `target_allocations` (`user_id`, `asset_class`, `target_percentage`, `color_hex`)
        VALUES (v_stu_user_id, 'Bonds', 25.00, '#6366f1');
    END IF;
    IF NOT EXISTS (SELECT 1 FROM `target_allocations` WHERE `user_id` = v_stu_user_id AND `asset_class` = 'Crypto') THEN
        INSERT INTO `target_allocations` (`user_id`, `asset_class`, `target_percentage`, `color_hex`)
        VALUES (v_stu_user_id, 'Crypto', 15.00, '#d97706');
    END IF;

    -- Business Targets
    IF NOT EXISTS (SELECT 1 FROM `target_allocations` WHERE `user_id` = v_biz_user_id AND `asset_class` = 'Stocks') THEN
        INSERT INTO `target_allocations` (`user_id`, `asset_class`, `target_percentage`, `color_hex`)
        VALUES (v_biz_user_id, 'Stocks', 50.00, '#2e7d66');
    END IF;
    IF NOT EXISTS (SELECT 1 FROM `target_allocations` WHERE `user_id` = v_biz_user_id AND `asset_class` = 'Bonds') THEN
        INSERT INTO `target_allocations` (`user_id`, `asset_class`, `target_percentage`, `color_hex`)
        VALUES (v_biz_user_id, 'Bonds', 20.00, '#6366f1');
    END IF;
    IF NOT EXISTS (SELECT 1 FROM `target_allocations` WHERE `user_id` = v_biz_user_id AND `asset_class` = 'Real Estate') THEN
        INSERT INTO `target_allocations` (`user_id`, `asset_class`, `target_percentage`, `color_hex`)
        VALUES (v_biz_user_id, 'Real Estate', 20.00, '#b45309');
    END IF;
    IF NOT EXISTS (SELECT 1 FROM `target_allocations` WHERE `user_id` = v_biz_user_id AND `asset_class` = 'Mutual Funds') THEN
        INSERT INTO `target_allocations` (`user_id`, `asset_class`, `target_percentage`, `color_hex`)
        VALUES (v_biz_user_id, 'Mutual Funds', 10.00, '#0284c7');
    END IF;

    -- Tech Targets
    IF NOT EXISTS (SELECT 1 FROM `target_allocations` WHERE `user_id` = v_tech_user_id AND `asset_class` = 'Stocks') THEN
        INSERT INTO `target_allocations` (`user_id`, `asset_class`, `target_percentage`, `color_hex`)
        VALUES (v_tech_user_id, 'Stocks', 50.00, '#2e7d66');
    END IF;
    IF NOT EXISTS (SELECT 1 FROM `target_allocations` WHERE `user_id` = v_tech_user_id AND `asset_class` = 'ETFs') THEN
        INSERT INTO `target_allocations` (`user_id`, `asset_class`, `target_percentage`, `color_hex`)
        VALUES (v_tech_user_id, 'ETFs', 20.00, '#2563eb');
    END IF;
    IF NOT EXISTS (SELECT 1 FROM `target_allocations` WHERE `user_id` = v_tech_user_id AND `asset_class` = 'Bonds') THEN
        INSERT INTO `target_allocations` (`user_id`, `asset_class`, `target_percentage`, `color_hex`)
        VALUES (v_tech_user_id, 'Bonds', 15.00, '#6366f1');
    END IF;
    IF NOT EXISTS (SELECT 1 FROM `target_allocations` WHERE `user_id` = v_tech_user_id AND `asset_class` = 'Crypto') THEN
        INSERT INTO `target_allocations` (`user_id`, `asset_class`, `target_percentage`, `color_hex`)
        VALUES (v_tech_user_id, 'Crypto', 15.00, '#d97706');
    END IF;

    -- ------------------------------------------------------------------------
    -- 9. Resolve or Insert Portfolio Value History
    -- ------------------------------------------------------------------------
    -- Student History
    IF NOT EXISTS (SELECT 1 FROM `portfolio_value_history` WHERE `user_id` = v_stu_user_id AND `snapshot_date` = '2026-10-01') THEN
        INSERT INTO `portfolio_value_history` (`user_id`, `snapshot_date`, `total_value`, `total_invested`, `unrealized_profit_loss`, `performance_percentage`, `currency`, `notes`)
        VALUES (v_stu_user_id, '2026-10-01', 23400.00, 23000.00, 400.00, 1.739, 'INR', 'Monthly beginning rebalance review');
    END IF;
    IF NOT EXISTS (SELECT 1 FROM `portfolio_value_history` WHERE `user_id` = v_stu_user_id AND `snapshot_date` = '2026-10-15') THEN
        INSERT INTO `portfolio_value_history` (`user_id`, `snapshot_date`, `total_value`, `total_invested`, `unrealized_profit_loss`, `performance_percentage`, `currency`, `notes`)
        VALUES (v_stu_user_id, '2026-10-15', 24200.00, 23000.00, 1200.00, 5.217, 'INR', 'Mid-month market advance');
    END IF;
    IF NOT EXISTS (SELECT 1 FROM `portfolio_value_history` WHERE `user_id` = v_stu_user_id AND `snapshot_date` = '2026-11-01') THEN
        INSERT INTO `portfolio_value_history` (`user_id`, `snapshot_date`, `total_value`, `total_invested`, `unrealized_profit_loss`, `performance_percentage`, `currency`, `notes`)
        VALUES (v_stu_user_id, '2026-11-01', 25400.00, 23000.00, 2400.00, 10.435, 'INR', 'Latest valuation snapshot');
    END IF;

    -- Business History
    IF NOT EXISTS (SELECT 1 FROM `portfolio_value_history` WHERE `user_id` = v_biz_user_id AND `snapshot_date` = '2026-10-01') THEN
        INSERT INTO `portfolio_value_history` (`user_id`, `snapshot_date`, `total_value`, `total_invested`, `unrealized_profit_loss`, `performance_percentage`, `currency`, `notes`)
        VALUES (v_biz_user_id, '2026-10-01', 1780000.00, 1776000.00, 4000.00, 0.225, 'INR', 'Quarterly treasury balance check');
    END IF;
    IF NOT EXISTS (SELECT 1 FROM `portfolio_value_history` WHERE `user_id` = v_biz_user_id AND `snapshot_date` = '2026-10-15') THEN
        INSERT INTO `portfolio_value_history` (`user_id`, `snapshot_date`, `total_value`, `total_invested`, `unrealized_profit_loss`, `performance_percentage`, `currency`, `notes`)
        VALUES (v_biz_user_id, '2026-10-15', 1815000.00, 1776000.00, 39000.00, 2.196, 'INR', 'REIT dividend distribution mark-to-market');
    END IF;
    IF NOT EXISTS (SELECT 1 FROM `portfolio_value_history` WHERE `user_id` = v_biz_user_id AND `snapshot_date` = '2026-11-01') THEN
        INSERT INTO `portfolio_value_history` (`user_id`, `snapshot_date`, `total_value`, `total_invested`, `unrealized_profit_loss`, `performance_percentage`, `currency`, `notes`)
        VALUES (v_biz_user_id, '2026-11-01', 1842000.00, 1776000.00, 66000.00, 3.716, 'INR', 'Treasury valuation at current closing');
    END IF;

    -- Tech History
    IF NOT EXISTS (SELECT 1 FROM `portfolio_value_history` WHERE `user_id` = v_tech_user_id AND `snapshot_date` = '2026-10-01') THEN
        INSERT INTO `portfolio_value_history` (`user_id`, `snapshot_date`, `total_value`, `total_invested`, `unrealized_profit_loss`, `performance_percentage`, `currency`, `notes`)
        VALUES (v_tech_user_id, '2026-10-01', 44000000.00, 41275000.00, 2725000.00, 6.602, 'INR', 'Beginning of Q4 audit');
    END IF;
    IF NOT EXISTS (SELECT 1 FROM `portfolio_value_history` WHERE `user_id` = v_tech_user_id AND `snapshot_date` = '2026-10-15') THEN
        INSERT INTO `portfolio_value_history` (`user_id`, `snapshot_date`, `total_value`, `total_invested`, `unrealized_profit_loss`, `performance_percentage`, `currency`, `notes`)
        VALUES (v_tech_user_id, '2026-10-15', 46500000.00, 41275000.00, 5225000.00, 12.659, 'INR', 'NVIDIA and Microsoft earnings rally');
    END IF;
    IF NOT EXISTS (SELECT 1 FROM `portfolio_value_history` WHERE `user_id` = v_tech_user_id AND `snapshot_date` = '2026-11-01') THEN
        INSERT INTO `portfolio_value_history` (`user_id`, `snapshot_date`, `total_value`, `total_invested`, `unrealized_profit_loss`, `performance_percentage`, `currency`, `notes`)
        VALUES (v_tech_user_id, '2026-11-01', 48200000.00, 41275000.00, 6925000.00, 16.778, 'INR', 'Current mark-to-market enterprise value');
    END IF;

    -- ------------------------------------------------------------------------
    -- 10. Resolve or Insert Business Financial Details
    -- ------------------------------------------------------------------------
    IF NOT EXISTS (SELECT 1 FROM `business_financial_details` WHERE `user_id` = v_biz_user_id) THEN
        INSERT INTO `business_financial_details` (
            `user_id`, `business_name`, `industry`, `business_size`,
            `annual_revenue`, `monthly_revenue`, `monthly_operating_expenses`, `cash_reserves`,
            `short_term_liabilities`, `long_term_liabilities`, `expected_upcoming_obligations`,
            `min_desired_cash_reserve`, `expected_capital_requirements`, `reporting_currency`,
            `operating_runway_months`, `portfolio_beta`, `annualized_volatility`, `sharpe_ratio`,
            `stress_test_loss_simulated`
        ) VALUES (
            v_biz_user_id, 'Nexus Ventures', 'Venture Capital & Corporate Treasury', 'Growth (11-50)',
            12500000.00, 1040000.00, 420000.00, 3500000.00,
            650000.00, 1200000.00, 350000.00,
            1500000.00, 800000.00, 'INR',
            8.33, 0.940, 11.20, 1.820,
            115000.00
        );
    END IF;

    -- ------------------------------------------------------------------------
    -- 11. Resolve or Insert Technology Expenditure
    -- ------------------------------------------------------------------------
    IF NOT EXISTS (SELECT 1 FROM `technology_expenditure` WHERE `user_id` = v_tech_user_id AND `fiscal_year` = 2026) THEN
        INSERT INTO `technology_expenditure` (
            `user_id`, `organization_name`, `tech_industry`, `organization_size`,
            `annual_tech_budget`, `monthly_tech_expenditure`,
            `cloud_infrastructure_spend`, `software_licensing_spend`, `hardware_spend`,
            `cybersecurity_spend`, `it_operations_spend`, `research_development_spend`, `other_tech_spend`,
            `cost_loss_exposure`, `strategic_acquisition_target`, `strategic_acquisition_discount`,
            `future_tech_plans`, `fiscal_year`, `currency`
        ) VALUES (
            v_tech_user_id, 'Apex Technologies Enterprise', 'Cloud SaaS & AI Infrastructure', 'Enterprise (250+)',
            45000000.00, 3750000.00,
            1850000.00, 720000.00, 450000.00,
            380000.00, 200000.00, 150000.00, 0.00,
            1840000.00, 'Cloud Native Infrastructure Unit', '35% Discount to Historical Peak',
            'Deploy specialized LLM fine-tuning cluster, expand redundant Kubernetes pods across Mumbai and Singapore.',
            2026, 'INR'
        );
    END IF;

    -- ------------------------------------------------------------------------
    -- 12. Resolve or Insert User Preferences
    -- ------------------------------------------------------------------------
    IF NOT EXISTS (SELECT 1 FROM `user_preferences` WHERE `user_id` = v_stu_user_id) THEN
        INSERT INTO `user_preferences` (
            `user_id`, `theme`, `accent_color`, `preferred_currency`, `date_format`,
            `notify_market_alerts`, `notify_allocation_drift`, `notify_digest_email`, `notify_security_alerts`,
            `student_budget_limit`, `student_savings_goal`, `business_reporting_currency`,
            `tech_investment_focus`, `tech_risk_posture`
        ) VALUES (
            v_stu_user_id, 'system', 'forest_green', 'INR', 'DD/MM/YYYY',
            TRUE, TRUE, FALSE, TRUE, 15000.00, 3500.00, 'INR', NULL, NULL
        );
    END IF;

    IF NOT EXISTS (SELECT 1 FROM `user_preferences` WHERE `user_id` = v_biz_user_id) THEN
        INSERT INTO `user_preferences` (
            `user_id`, `theme`, `accent_color`, `preferred_currency`, `date_format`,
            `notify_market_alerts`, `notify_allocation_drift`, `notify_digest_email`, `notify_security_alerts`,
            `student_budget_limit`, `student_savings_goal`, `business_reporting_currency`,
            `tech_investment_focus`, `tech_risk_posture`
        ) VALUES (
            v_biz_user_id, 'dark', 'classic_blue', 'INR', 'DD/MM/YYYY',
            TRUE, TRUE, TRUE, TRUE, NULL, NULL, 'INR', NULL, NULL
        );
    END IF;

    IF NOT EXISTS (SELECT 1 FROM `user_preferences` WHERE `user_id` = v_tech_user_id) THEN
        INSERT INTO `user_preferences` (
            `user_id`, `theme`, `accent_color`, `preferred_currency`, `date_format`,
            `notify_market_alerts`, `notify_allocation_drift`, `notify_digest_email`, `notify_security_alerts`,
            `student_budget_limit`, `student_savings_goal`, `business_reporting_currency`,
            `tech_investment_focus`, `tech_risk_posture`
        ) VALUES (
            v_tech_user_id, 'dark', 'royal_purple', 'INR', 'DD/MM/YYYY',
            TRUE, TRUE, TRUE, TRUE, NULL, NULL, 'INR', 'Semiconductors & AI', 'Aggressive Growth'
        );
    END IF;

    -- ------------------------------------------------------------------------
    -- 13. Post-Seed Verification: Verify demo record counts and non-demo isolation
    -- ------------------------------------------------------------------------
    SELECT COUNT(*) INTO v_demo_user_count FROM `users` WHERE `is_demo` = TRUE;
    SELECT COUNT(*) INTO v_profile_count FROM `user_profiles` WHERE `user_id` IN (v_stu_user_id, v_biz_user_id, v_tech_user_id);
    SELECT COUNT(*) INTO v_account_count FROM `financial_accounts` WHERE `user_id` IN (v_stu_user_id, v_biz_user_id, v_tech_user_id);
    SELECT COUNT(*) INTO v_holding_count FROM `portfolio_holdings` WHERE `user_id` IN (v_stu_user_id, v_biz_user_id, v_tech_user_id);
    SELECT COUNT(*) INTO v_txn_count FROM `transactions` WHERE `user_id` IN (v_stu_user_id, v_biz_user_id, v_tech_user_id);
    SELECT COUNT(*) INTO v_goal_count FROM `financial_goals` WHERE `user_id` IN (v_stu_user_id, v_biz_user_id, v_tech_user_id);
    SELECT COUNT(*) INTO v_alloc_count FROM `target_allocations` WHERE `user_id` IN (v_stu_user_id, v_biz_user_id, v_tech_user_id);
    SELECT COUNT(*) INTO v_hist_count FROM `portfolio_value_history` WHERE `user_id` IN (v_stu_user_id, v_biz_user_id, v_tech_user_id);
    SELECT COUNT(*) INTO v_biz_count FROM `business_financial_details` WHERE `user_id` = v_biz_user_id;
    SELECT COUNT(*) INTO v_tech_count FROM `technology_expenditure` WHERE `user_id` = v_tech_user_id;
    SELECT COUNT(*) INTO v_pref_count FROM `user_preferences` WHERE `user_id` IN (v_stu_user_id, v_biz_user_id, v_tech_user_id);

    IF v_demo_user_count < 3 OR v_profile_count < 3 OR v_account_count < 6 OR v_holding_count < 15
       OR v_txn_count < 10 OR v_goal_count < 7 OR v_alloc_count < 11 OR v_hist_count < 9
       OR v_biz_count < 1 OR v_tech_count < 1 OR v_pref_count < 3 THEN
        SIGNAL SQLSTATE '45000'
        SET MESSAGE_TEXT = 'Post-seed verification failed: Incomplete demo record counts across tables.';
    END IF;

    -- Verify that no non-demo user was modified or tainted
    SELECT COUNT(*) INTO v_non_demo_count
    FROM `users` u
    JOIN `transactions` t ON u.id = t.user_id
    WHERE u.is_demo = FALSE AND t.reference_number LIKE 'TXN-%';

    IF v_non_demo_count > 0 THEN
        SIGNAL SQLSTATE '45000'
        SET MESSAGE_TEXT = 'Post-seed verification failed: Non-demo user associated with demo transaction data.';
    END IF;

    -- Commit atomic transaction
    COMMIT;

    SELECT 'FinSight seed data successfully verified across all 11 tables.' AS `status`;
END proc_block$$

DELIMITER ;

-- Execute safe seed procedure
CALL `sp_seed_finsight_demo_data`();
