-- ============================================================================
-- FinSight Financial Intelligence Platform — Hardened Database Schema
-- Database Name : finsight_db
-- Version       : 1.4.0 (Phase 3.0.5: Final SQL Audit Corrections)
-- Target Engine : MySQL 8.0+ / MySQL 9.7.1+ (InnoDB Engine, utf8mb4)
-- Description   : Hardened relational schema supporting Student, Business,
--                 and Tech/Enterprise user roles with composite cross-user
--                 ownership constraints, transaction-to-holding account
--                 consistency, append-only immutable ledger triggers,
--                 mathematically verified reversal accounting, cascading
--                 update protections, and schema migration tracking.
-- ============================================================================

-- Set SQL mode to strict for financial data integrity
SET @OLD_UNIQUE_CHECKS=@@UNIQUE_CHECKS, UNIQUE_CHECKS=0;
SET @OLD_FOREIGN_KEY_CHECKS=@@FOREIGN_KEY_CHECKS, FOREIGN_KEY_CHECKS=0;
SET @OLD_SQL_MODE=@@SQL_MODE, SQL_MODE='ONLY_FULL_GROUP_BY,STRICT_TRANS_TABLES,NO_ZERO_IN_DATE,NO_ZERO_DATE,ERROR_FOR_DIVISION_BY_ZERO,NO_ENGINE_SUBSTITUTION';

-- -----------------------------------------------------
-- Database Definition
-- -----------------------------------------------------
CREATE DATABASE IF NOT EXISTS `finsight_db`
    CHARACTER SET utf8mb4
    COLLATE utf8mb4_unicode_ci;

USE `finsight_db`;

-- -----------------------------------------------------
-- Table 1: users
-- Core authentication and persona assignment table
-- -----------------------------------------------------
CREATE TABLE IF NOT EXISTS `users` (
    `id` BIGINT UNSIGNED NOT NULL AUTO_INCREMENT,
    `email` VARCHAR(255) NOT NULL,
    `password_hash` VARCHAR(255) NOT NULL COMMENT 'Secure password hash (bcrypt/argon2); never plaintext',
    `name` VARCHAR(150) NOT NULL COMMENT 'Formatted human display name',
    `user_type` ENUM('student', 'business', 'tech') NOT NULL COMMENT 'FinSight persona role',
    `is_demo` BOOLEAN NOT NULL DEFAULT FALSE COMMENT 'Flag for pre-configured demonstration accounts',
    `needs_onboarding` BOOLEAN NOT NULL DEFAULT TRUE COMMENT 'Indicates if multi-step financial onboarding is required',
    `created_at` TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
    `updated_at` TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
    PRIMARY KEY (`id`),
    UNIQUE KEY `uq_users_email` (`email`),
    INDEX `idx_users_user_type` (`user_type`),
    INDEX `idx_users_created_at` (`created_at`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci COMMENT='Core user identity and persona assignment';

-- -----------------------------------------------------
-- Table 2: user_profiles
-- Common investor profile and student-specific financial attributes
-- -----------------------------------------------------
CREATE TABLE IF NOT EXISTS `user_profiles` (
    `id` BIGINT UNSIGNED NOT NULL AUTO_INCREMENT,
    `user_id` BIGINT UNSIGNED NOT NULL,
    `currency` VARCHAR(10) NOT NULL DEFAULT 'INR' COMMENT 'Base reporting currency code (e.g., INR, USD, EUR)',
    `country` VARCHAR(100) NOT NULL DEFAULT 'India',
    `financial_objective` VARCHAR(100) NOT NULL DEFAULT 'Wealth creation',
    `risk_tolerance` ENUM('Conservative', 'Moderate', 'Aggressive') NOT NULL DEFAULT 'Moderate',
    `investment_experience` ENUM('Beginner', 'Intermediate', 'Advanced') NOT NULL DEFAULT 'Beginner',
    `investment_horizon` VARCHAR(50) NOT NULL DEFAULT '3-5 years',
    `education_level` VARCHAR(100) NULL COMMENT 'E.g., Undergraduate, Postgraduate, Doctorate',
    `income_source` VARCHAR(100) NULL COMMENT 'E.g., Allowance, Internship, Part-time job',
    `monthly_income` DECIMAL(15, 2) NULL COMMENT 'NULL indicates unprovided; 0.00 indicates explicit zero',
    `monthly_expenses` DECIMAL(15, 2) NULL COMMENT 'NULL indicates unprovided; 0.00 indicates explicit zero',
    `monthly_savings` DECIMAL(15, 2) NULL COMMENT 'Student monthly savings capacity',
    `existing_savings` DECIMAL(15, 2) NULL COMMENT 'Liquid savings balance upon onboarding',
    `knowledge_level` ENUM('Beginner', 'Intermediate', 'Advanced') NULL DEFAULT 'Beginner',
    `learning_goals` TEXT NULL COMMENT 'Summary of financial learning objectives',
    `created_at` TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
    `updated_at` TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
    PRIMARY KEY (`id`),
    UNIQUE KEY `uq_user_profiles_user_id` (`user_id`),
    CONSTRAINT `fk_user_profiles_user`
        FOREIGN KEY (`user_id`)
        REFERENCES `users` (`id`)
        ON DELETE CASCADE
        ON UPDATE CASCADE,
    CONSTRAINT `chk_user_profiles_monthly_income` CHECK (`monthly_income` IS NULL OR `monthly_income` >= 0.00),
    CONSTRAINT `chk_user_profiles_monthly_expenses` CHECK (`monthly_expenses` IS NULL OR `monthly_expenses` >= 0.00),
    CONSTRAINT `chk_user_profiles_monthly_savings` CHECK (`monthly_savings` IS NULL OR `monthly_savings` >= 0.00),
    CONSTRAINT `chk_user_profiles_existing_savings` CHECK (`existing_savings` IS NULL OR `existing_savings` >= 0.00)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci COMMENT='Common and student-specific financial profile';

-- -----------------------------------------------------
-- Table 3: financial_accounts
-- Segregated accounts (bank, demat, brokerage, treasury, crypto wallet)
-- Hardened with composite unique key (user_id, id) for structural ownership
-- -----------------------------------------------------
CREATE TABLE IF NOT EXISTS `financial_accounts` (
    `id` BIGINT UNSIGNED NOT NULL AUTO_INCREMENT,
    `user_id` BIGINT UNSIGNED NOT NULL,
    `account_name` VARCHAR(150) NOT NULL COMMENT 'Display label (e.g., Zerodha Demat, HDFC Current, Treasury Reserves)',
    `account_type` ENUM('brokerage', 'bank', 'crypto_wallet', 'treasury', 'fixed_deposit', 'real_estate', 'other') NOT NULL,
    `institution_name` VARCHAR(150) NULL COMMENT 'Institution or custodian (e.g., Zerodha, HDFC Bank, ICICI)',
    `account_number_mask` VARCHAR(50) NULL COMMENT 'Masked account identifier (e.g., ******4821)',
    `currency` VARCHAR(10) NOT NULL DEFAULT 'INR',
    `current_balance` DECIMAL(18, 2) NOT NULL DEFAULT 0.00 COMMENT 'Uninvested cash balance in account',
    `is_active` BOOLEAN NOT NULL DEFAULT TRUE,
    `created_at` TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
    `updated_at` TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
    PRIMARY KEY (`id`),
    UNIQUE KEY `uq_financial_accounts_user_id` (`user_id`, `id`),
    INDEX `idx_financial_accounts_user` (`user_id`),
    INDEX `idx_financial_accounts_type` (`account_type`),
    CONSTRAINT `fk_financial_accounts_user`
        FOREIGN KEY (`user_id`)
        REFERENCES `users` (`id`)
        ON DELETE RESTRICT
        ON UPDATE RESTRICT
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci COMMENT='Financial institution and ledger accounts owned by user';

-- -----------------------------------------------------
-- Table 4: portfolio_holdings
-- Investment holdings supporting quantity-based and manual valuations
-- Hardened with composite ownership: (user_id, account_id) -> financial_accounts(user_id, id)
-- Also provides (user_id, account_id, id) composite target for transaction consistency
-- -----------------------------------------------------
CREATE TABLE IF NOT EXISTS `portfolio_holdings` (
    `id` BIGINT UNSIGNED NOT NULL AUTO_INCREMENT,
    `user_id` BIGINT UNSIGNED NOT NULL,
    `account_id` BIGINT UNSIGNED NOT NULL,
    `asset_name` VARCHAR(150) NOT NULL COMMENT 'Asset name (e.g., Infosys Ltd, NVIDIA Corp, Nifty 50 Index)',
    `ticker_symbol` VARCHAR(30) NULL COMMENT 'NSE/BSE/NASDAQ ticker (e.g., INFY, NVDA, TCS)',
    `asset_type` ENUM('Stocks', 'Mutual Funds', 'ETFs', 'Bonds', 'Fixed Deposits', 'Gold', 'Crypto', 'Cash', 'Real Estate', 'Other') NOT NULL,
    `sector` VARCHAR(100) NULL COMMENT 'Sector breakdown (e.g., Technology, Banking, Energy, Semiconductors)',
    `valuation_method` ENUM('quantity_price', 'manual') NOT NULL DEFAULT 'manual' COMMENT 'Valuation formula selector',
    `quantity` DECIMAL(18, 6) NULL COMMENT 'Asset quantity units; NULL if manually valued',
    `purchase_price` DECIMAL(18, 4) NULL COMMENT 'Average purchase price per unit; NULL if manually valued',
    `current_price` DECIMAL(18, 4) NULL COMMENT 'Latest unit market quote; NULL if manually valued',
    `invested_amount` DECIMAL(18, 2) NOT NULL DEFAULT 0.00 COMMENT 'Base capital expenditure (quantity*purchasePrice or manual)',
    `current_value` DECIMAL(18, 2) NOT NULL DEFAULT 0.00 COMMENT 'Current market value (quantity*currentPrice or manual)',
    `target_allocation_pct` DECIMAL(5, 2) NULL COMMENT 'Target portfolio weight percentage for this holding',
    `liquidity_classification` ENUM('ultra_liquid', 'liquid', 'semi_liquid', 'illiquid') NULL,
    `is_active` BOOLEAN NOT NULL DEFAULT TRUE,
    `created_at` TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
    `updated_at` TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
    PRIMARY KEY (`id`),
    UNIQUE KEY `uq_portfolio_holdings_user_id` (`user_id`, `id`),
    UNIQUE KEY `uq_portfolio_holdings_user_acc_id` (`user_id`, `account_id`, `id`),
    INDEX `idx_portfolio_holdings_user` (`user_id`),
    INDEX `idx_portfolio_holdings_account` (`account_id`),
    INDEX `idx_portfolio_holdings_type` (`asset_type`),
    INDEX `idx_portfolio_holdings_symbol` (`ticker_symbol`),
    INDEX `idx_portfolio_holdings_user_active` (`user_id`, `is_active`),
    CONSTRAINT `fk_portfolio_holdings_user`
        FOREIGN KEY (`user_id`)
        REFERENCES `users` (`id`)
        ON DELETE RESTRICT
        ON UPDATE RESTRICT,
    CONSTRAINT `fk_portfolio_holdings_user_account`
        FOREIGN KEY (`user_id`, `account_id`)
        REFERENCES `financial_accounts` (`user_id`, `id`)
        ON DELETE RESTRICT
        ON UPDATE RESTRICT,
    CONSTRAINT `chk_holdings_invested_amount` CHECK (`invested_amount` >= 0.00),
    CONSTRAINT `chk_holdings_current_value` CHECK (`current_value` >= 0.00),
    CONSTRAINT `chk_holdings_quantity` CHECK (`quantity` IS NULL OR `quantity` >= 0),
    CONSTRAINT `chk_holdings_purchase_price` CHECK (`purchase_price` IS NULL OR `purchase_price` >= 0.0000),
    CONSTRAINT `chk_holdings_current_price` CHECK (`current_price` IS NULL OR `current_price` >= 0.0000),
    CONSTRAINT `chk_holdings_target_allocation` CHECK (`target_allocation_pct` IS NULL OR (`target_allocation_pct` >= 0.00 AND `target_allocation_pct` <= 100.00))
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci COMMENT='Investment holdings with quantity and manual valuation support';

-- -----------------------------------------------------
-- Table 5: transactions
-- Immutable financial ledger with composite ownership, transaction-to-holding
-- account consistency, accounting net-amount invariants, and reversal integrity
-- -----------------------------------------------------
CREATE TABLE IF NOT EXISTS `transactions` (
    `id` BIGINT UNSIGNED NOT NULL AUTO_INCREMENT,
    `user_id` BIGINT UNSIGNED NOT NULL,
    `account_id` BIGINT UNSIGNED NOT NULL,
    `holding_id` BIGINT UNSIGNED NULL COMMENT 'Associated holding; NULL for cash deposits/withdrawals/fees',
    `transaction_type` ENUM('buy', 'sell', 'dividend', 'interest', 'deposit', 'withdrawal', 'fee', 'reversal') NOT NULL,
    `transaction_status` ENUM('pending', 'completed', 'reversed', 'failed') NOT NULL DEFAULT 'completed',
    `quantity` DECIMAL(18, 6) NULL COMMENT 'Units traded; NULL for purely monetary transactions',
    `unit_price` DECIMAL(18, 4) NULL COMMENT 'Price per unit; NULL for cash transfers',
    `gross_amount` DECIMAL(18, 2) NOT NULL COMMENT 'Gross total before fees and taxes',
    `fee_amount` DECIMAL(18, 2) NOT NULL DEFAULT 0.00 COMMENT 'Brokerage/exchange fees (explicit 0.00 distinct from NULL)',
    `tax_amount` DECIMAL(18, 2) NOT NULL DEFAULT 0.00 COMMENT 'STT/withholding/capital gains tax (explicit 0.00)',
    `net_amount` DECIMAL(18, 2) NOT NULL COMMENT 'Net cash impact (+ inflows, - outflows)',
    `currency` VARCHAR(10) NOT NULL DEFAULT 'INR',
    `transaction_date` DATETIME NOT NULL COMMENT 'Timestamp of transaction settlement or execution',
    `reversal_of_transaction_id` BIGINT UNSIGNED NULL COMMENT 'Links reversal transaction to the original entry (unique; at most 1 reversal per transaction)',
    `reference_number` VARCHAR(100) NULL COMMENT 'External exchange order ID or banking reference',
    `notes` TEXT NULL,
    `created_at` TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
    PRIMARY KEY (`id`),
    UNIQUE KEY `uq_transactions_user_id` (`user_id`, `id`),
    UNIQUE KEY `uq_transactions_ref_number` (`reference_number`),
    UNIQUE KEY `uq_transactions_reversal` (`reversal_of_transaction_id`),
    INDEX `idx_transactions_user_date` (`user_id`, `transaction_date` DESC),
    INDEX `idx_transactions_user_account` (`user_id`, `account_id`),
    INDEX `idx_transactions_account` (`account_id`),
    INDEX `idx_transactions_holding` (`holding_id`),
    INDEX `idx_transactions_type_status` (`transaction_type`, `transaction_status`),
    CONSTRAINT `fk_transactions_user`
        FOREIGN KEY (`user_id`)
        REFERENCES `users` (`id`)
        ON DELETE RESTRICT
        ON UPDATE RESTRICT,
    CONSTRAINT `fk_transactions_user_account`
        FOREIGN KEY (`user_id`, `account_id`)
        REFERENCES `financial_accounts` (`user_id`, `id`)
        ON DELETE RESTRICT
        ON UPDATE RESTRICT,
    -- Enforces that if holding_id is non-null, it belongs to the EXACT SAME user and account
    CONSTRAINT `fk_transactions_user_account_holding`
        FOREIGN KEY (`user_id`, `account_id`, `holding_id`)
        REFERENCES `portfolio_holdings` (`user_id`, `account_id`, `id`)
        ON DELETE RESTRICT
        ON UPDATE RESTRICT,
    CONSTRAINT `fk_transactions_user_reversal`
        FOREIGN KEY (`user_id`, `reversal_of_transaction_id`)
        REFERENCES `transactions` (`user_id`, `id`)
        ON DELETE RESTRICT
        ON UPDATE RESTRICT,
    CONSTRAINT `chk_transactions_gross_amount` CHECK (`gross_amount` >= 0.00),
    CONSTRAINT `chk_transactions_fee_amount` CHECK (`fee_amount` >= 0.00),
    CONSTRAINT `chk_transactions_tax_amount` CHECK (`tax_amount` >= 0.00),
    -- Accounting invariant: net cash impact matches transaction type semantics
    CONSTRAINT `chk_transactions_accounting_net` CHECK (
        (transaction_type IN ('buy', 'withdrawal', 'fee') AND net_amount = -(gross_amount + fee_amount + tax_amount))
        OR
        (transaction_type IN ('deposit', 'sell', 'dividend', 'interest') AND net_amount = (gross_amount - fee_amount - tax_amount))
        OR
        (transaction_type = 'reversal')
    )
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci COMMENT='Immutable financial transaction and reversal ledger';

-- -----------------------------------------------------
-- Table 6: financial_goals
-- User financial goals and milestone trackers
-- -----------------------------------------------------
CREATE TABLE IF NOT EXISTS `financial_goals` (
    `id` BIGINT UNSIGNED NOT NULL AUTO_INCREMENT,
    `user_id` BIGINT UNSIGNED NOT NULL,
    `title` VARCHAR(150) NOT NULL COMMENT 'Goal title (e.g., Emergency Fund, First ₹50k Milestone)',
    `category` ENUM('emergency_fund', 'milestone', 'education', 'retirement', 'capex', 'working_capital', 'travel', 'acquisition', 'other') NOT NULL DEFAULT 'other',
    `target_amount` DECIMAL(18, 2) NOT NULL COMMENT 'Target funding amount',
    `current_amount` DECIMAL(18, 2) NOT NULL DEFAULT 0.00 COMMENT 'Current funded amount',
    `monthly_contribution` DECIMAL(18, 2) NULL COMMENT 'Target monthly savings allocated toward goal',
    `target_date` DATE NULL COMMENT 'Target completion date',
    `priority` ENUM('Low', 'Medium', 'High', 'Critical') NOT NULL DEFAULT 'Medium',
    `status` ENUM('in_progress', 'achieved', 'abandoned', 'paused') NOT NULL DEFAULT 'in_progress',
    `currency` VARCHAR(10) NOT NULL DEFAULT 'INR',
    `created_at` TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
    `updated_at` TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
    PRIMARY KEY (`id`),
    INDEX `idx_financial_goals_user` (`user_id`),
    INDEX `idx_financial_goals_status` (`user_id`, `status`),
    CONSTRAINT `fk_financial_goals_user`
        FOREIGN KEY (`user_id`)
        REFERENCES `users` (`id`)
        ON DELETE CASCADE
        ON UPDATE CASCADE,
    CONSTRAINT `chk_goals_target_amount` CHECK (`target_amount` > 0.00),
    CONSTRAINT `chk_goals_current_amount` CHECK (`current_amount` >= 0.00),
    CONSTRAINT `chk_goals_monthly_contribution` CHECK (`monthly_contribution` IS NULL OR `monthly_contribution` >= 0.00)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci COMMENT='Financial goals and savings milestones';

-- -----------------------------------------------------
-- Table 7: target_allocations
-- Asset class target distribution for rebalancing drift detection
-- -----------------------------------------------------
CREATE TABLE IF NOT EXISTS `target_allocations` (
    `id` BIGINT UNSIGNED NOT NULL AUTO_INCREMENT,
    `user_id` BIGINT UNSIGNED NOT NULL,
    `asset_class` ENUM('Stocks', 'Mutual Funds', 'ETFs', 'Bonds', 'Fixed Deposits', 'Gold', 'Crypto', 'Cash', 'Real Estate', 'Other') NOT NULL,
    `target_percentage` DECIMAL(5, 2) NOT NULL COMMENT 'Target weight percentage (0.00 to 100.00)',
    `color_hex` VARCHAR(7) NULL COMMENT 'Custom hex presentation color token',
    `created_at` TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
    `updated_at` TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
    PRIMARY KEY (`id`),
    UNIQUE KEY `uq_target_allocations_user_class` (`user_id`, `asset_class`),
    INDEX `idx_target_allocations_user` (`user_id`),
    CONSTRAINT `fk_target_allocations_user`
        FOREIGN KEY (`user_id`)
        REFERENCES `users` (`id`)
        ON DELETE CASCADE
        ON UPDATE CASCADE,
    CONSTRAINT `chk_target_percentage` CHECK (`target_percentage` >= 0.00 AND `target_percentage` <= 100.00)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci COMMENT='Target portfolio asset allocation weights';

-- -----------------------------------------------------
-- Table 8: portfolio_value_history
-- Daily portfolio valuation snapshots separate from transaction ledger
-- -----------------------------------------------------
CREATE TABLE IF NOT EXISTS `portfolio_value_history` (
    `id` BIGINT UNSIGNED NOT NULL AUTO_INCREMENT,
    `user_id` BIGINT UNSIGNED NOT NULL,
    `snapshot_date` DATE NOT NULL COMMENT 'Date of the valuation snapshot',
    `total_value` DECIMAL(18, 2) NOT NULL COMMENT 'Aggregate portfolio market valuation on date',
    `total_invested` DECIMAL(18, 2) NOT NULL COMMENT 'Aggregate invested capital on date',
    `unrealized_profit_loss` DECIMAL(18, 2) NOT NULL COMMENT 'total_value - total_invested',
    `performance_percentage` DECIMAL(7, 3) NOT NULL COMMENT 'Percentage return on date',
    `currency` VARCHAR(10) NOT NULL DEFAULT 'INR',
    `notes` VARCHAR(255) NULL,
    `created_at` TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
    PRIMARY KEY (`id`),
    UNIQUE KEY `uq_portfolio_value_history_user_date` (`user_id`, `snapshot_date`),
    INDEX `idx_portfolio_value_history_user_date` (`user_id`, `snapshot_date` DESC),
    CONSTRAINT `fk_portfolio_value_history_user`
        FOREIGN KEY (`user_id`)
        REFERENCES `users` (`id`)
        ON DELETE CASCADE
        ON UPDATE CASCADE
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci COMMENT='Daily portfolio valuation time-series snapshots';

-- -----------------------------------------------------
-- Table 9: business_financial_details
-- Role-specific financial metrics for Business persona
-- -----------------------------------------------------
CREATE TABLE IF NOT EXISTS `business_financial_details` (
    `id` BIGINT UNSIGNED NOT NULL AUTO_INCREMENT,
    `user_id` BIGINT UNSIGNED NOT NULL,
    `business_name` VARCHAR(150) NOT NULL,
    `industry` VARCHAR(100) NOT NULL,
    `business_size` VARCHAR(50) NOT NULL COMMENT 'E.g., Startup (1-10), Growth (11-50), Enterprise (200+)',
    `annual_revenue` DECIMAL(18, 2) NULL,
    `monthly_revenue` DECIMAL(18, 2) NULL,
    `monthly_operating_expenses` DECIMAL(18, 2) NULL,
    `cash_reserves` DECIMAL(18, 2) NULL COMMENT 'Liquid treasury cash and money-market instruments',
    `short_term_liabilities` DECIMAL(18, 2) NOT NULL DEFAULT 0.00 COMMENT 'Liabilities due within 12 months (explicit 0.00)',
    `long_term_liabilities` DECIMAL(18, 2) NOT NULL DEFAULT 0.00 COMMENT 'Long-term corporate debt (explicit 0.00)',
    `expected_upcoming_obligations` DECIMAL(18, 2) NULL,
    `min_desired_cash_reserve` DECIMAL(18, 2) NULL COMMENT 'Liquidity buffer floor for operational continuity',
    `expected_capital_requirements` DECIMAL(18, 2) NULL,
    `reporting_currency` VARCHAR(10) NOT NULL DEFAULT 'INR',
    `operating_runway_months` DECIMAL(5, 2) NULL COMMENT 'Cached operational runway based on cash and burn',
    `portfolio_beta` DECIMAL(5, 3) NULL COMMENT 'Treasury portfolio market sensitivity beta',
    `annualized_volatility` DECIMAL(5, 2) NULL COMMENT 'Annualized volatility percentage',
    `sharpe_ratio` DECIMAL(5, 3) NULL COMMENT 'Risk-adjusted return Sharpe ratio',
    `stress_test_loss_simulated` DECIMAL(18, 2) NULL COMMENT 'Simulated maximum loss under stress scenarios',
    `created_at` TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
    `updated_at` TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
    PRIMARY KEY (`id`),
    UNIQUE KEY `uq_business_financial_details_user_id` (`user_id`),
    CONSTRAINT `fk_business_financial_details_user`
        FOREIGN KEY (`user_id`)
        REFERENCES `users` (`id`)
        ON DELETE CASCADE
        ON UPDATE CASCADE,
    CONSTRAINT `chk_business_annual_revenue` CHECK (`annual_revenue` IS NULL OR `annual_revenue` >= 0.00),
    CONSTRAINT `chk_business_monthly_revenue` CHECK (`monthly_revenue` IS NULL OR `monthly_revenue` >= 0.00),
    CONSTRAINT `chk_business_monthly_opex` CHECK (`monthly_operating_expenses` IS NULL OR `monthly_operating_expenses` >= 0.00),
    CONSTRAINT `chk_business_cash_reserves` CHECK (`cash_reserves` IS NULL OR `cash_reserves` >= 0.00),
    CONSTRAINT `chk_business_short_liabilities` CHECK (`short_term_liabilities` >= 0.00),
    CONSTRAINT `chk_business_long_liabilities` CHECK (`long_term_liabilities` >= 0.00)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci COMMENT='Business persona treasury and operating financial metrics';

-- -----------------------------------------------------
-- Table 10: technology_expenditure
-- Role-specific financial metrics for Tech / Enterprise persona
-- -----------------------------------------------------
CREATE TABLE IF NOT EXISTS `technology_expenditure` (
    `id` BIGINT UNSIGNED NOT NULL AUTO_INCREMENT,
    `user_id` BIGINT UNSIGNED NOT NULL,
    `organization_name` VARCHAR(150) NOT NULL,
    `tech_industry` VARCHAR(100) NOT NULL COMMENT 'E.g., Enterprise Software / SaaS, AI & Cloud',
    `organization_size` VARCHAR(50) NOT NULL,
    `annual_tech_budget` DECIMAL(18, 2) NULL,
    `monthly_tech_expenditure` DECIMAL(18, 2) NULL,
    `cloud_infrastructure_spend` DECIMAL(18, 2) NULL COMMENT 'AWS, GCP, Azure compute and storage spend',
    `software_licensing_spend` DECIMAL(18, 2) NULL COMMENT 'Enterprise SaaS and seat licenses',
    `hardware_spend` DECIMAL(18, 2) NULL COMMENT 'Server clusters and developer machines',
    `cybersecurity_spend` DECIMAL(18, 2) NULL COMMENT 'SecOps, penetration testing, IAM tooling',
    `it_operations_spend` DECIMAL(18, 2) NULL COMMENT 'Monitoring, CI/CD, network infrastructure',
    `research_development_spend` DECIMAL(18, 2) NULL COMMENT 'AI model training, specialized compute',
    `other_tech_spend` DECIMAL(18, 2) NULL,
    `cost_loss_exposure` DECIMAL(18, 2) NULL COMMENT 'Maximum projected risk exposure under downtime',
    `strategic_acquisition_target` VARCHAR(150) NULL,
    `strategic_acquisition_discount` VARCHAR(50) NULL,
    `future_tech_plans` TEXT NULL,
    `fiscal_year` YEAR NOT NULL DEFAULT 2026,
    `currency` VARCHAR(10) NOT NULL DEFAULT 'INR',
    `created_at` TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
    `updated_at` TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
    PRIMARY KEY (`id`),
    UNIQUE KEY `uq_tech_expenditure_user_year` (`user_id`, `fiscal_year`),
    INDEX `idx_technology_expenditure_user` (`user_id`),
    CONSTRAINT `fk_technology_expenditure_user`
        FOREIGN KEY (`user_id`)
        REFERENCES `users` (`id`)
        ON DELETE CASCADE
        ON UPDATE CASCADE,
    CONSTRAINT `chk_tech_annual_budget` CHECK (`annual_tech_budget` IS NULL OR `annual_tech_budget` >= 0.00),
    CONSTRAINT `chk_tech_monthly_expenditure` CHECK (`monthly_tech_expenditure` IS NULL OR `monthly_tech_expenditure` >= 0.00)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci COMMENT='Technology and enterprise infrastructure expenditures';

-- -----------------------------------------------------
-- Table 11: user_preferences
-- User settings, notification preferences, and UI options
-- -----------------------------------------------------
CREATE TABLE IF NOT EXISTS `user_preferences` (
    `id` BIGINT UNSIGNED NOT NULL AUTO_INCREMENT,
    `user_id` BIGINT UNSIGNED NOT NULL,
    `theme` ENUM('light', 'dark', 'system') NOT NULL DEFAULT 'system',
    `accent_color` VARCHAR(20) NOT NULL DEFAULT 'forest_green',
    `preferred_currency` VARCHAR(10) NOT NULL DEFAULT 'INR',
    `date_format` VARCHAR(20) NOT NULL DEFAULT 'DD/MM/YYYY',
    `notify_market_alerts` BOOLEAN NOT NULL DEFAULT TRUE,
    `notify_allocation_drift` BOOLEAN NOT NULL DEFAULT TRUE,
    `notify_digest_email` BOOLEAN NOT NULL DEFAULT FALSE,
    `notify_security_alerts` BOOLEAN NOT NULL DEFAULT TRUE,
    `student_budget_limit` DECIMAL(15, 2) NULL COMMENT 'Student monthly budget cap preference',
    `student_savings_goal` DECIMAL(15, 2) NULL COMMENT 'Student monthly savings target preference',
    `business_reporting_currency` VARCHAR(10) NULL DEFAULT 'INR',
    `tech_investment_focus` VARCHAR(100) NULL,
    `tech_risk_posture` VARCHAR(50) NULL,
    `created_at` TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
    `updated_at` TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
    PRIMARY KEY (`id`),
    UNIQUE KEY `uq_user_preferences_user_id` (`user_id`),
    CONSTRAINT `fk_user_preferences_user`
        FOREIGN KEY (`user_id`)
        REFERENCES `users` (`id`)
        ON DELETE CASCADE
        ON UPDATE CASCADE
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci COMMENT='User configuration and notification preferences';

-- -----------------------------------------------------
-- Table 12: schema_migrations
-- Migration version tracking and execution ledger
-- -----------------------------------------------------
CREATE TABLE IF NOT EXISTS `schema_migrations` (
    `version` VARCHAR(32) NOT NULL,
    `name` VARCHAR(255) NOT NULL,
    `applied_at` TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
    `status` ENUM('in_progress', 'applied', 'failed') NOT NULL DEFAULT 'in_progress',
    PRIMARY KEY (`version`),
    INDEX `idx_schema_migrations_status` (`status`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci COMMENT='Migration version tracking and execution ledger';

-- -----------------------------------------------------
-- Initialize baseline migration status for fresh installations only
-- NOTE: schema.sql is designed strictly for fresh database installations.
-- We use INSERT IGNORE to prevent silently overwriting any existing
-- migration state (such as 'in_progress' or 'failed') if schema.sql
-- is ever re-executed against an existing database, while preserving
-- original applied_at timestamps.
-- -----------------------------------------------------
INSERT IGNORE INTO `schema_migrations` (`version`, `name`, `status`)
VALUES 
    ('001', '001_initial_schema', 'applied'),
    ('002', '002_integrity_hardening', 'applied');

-- -----------------------------------------------------
-- Hardened Immutability & Reversal Ledger Triggers
-- -----------------------------------------------------

DROP TRIGGER IF EXISTS `trg_transactions_before_update`;
DROP TRIGGER IF EXISTS `trg_transactions_before_delete`;
DROP TRIGGER IF EXISTS `trg_transactions_before_insert`;

DELIMITER $$

-- Trigger 1: Immutable Ledger — Strictly reject any UPDATE on transactions
CREATE TRIGGER `trg_transactions_before_update`
BEFORE UPDATE ON `transactions`
FOR EACH ROW
BEGIN
    SIGNAL SQLSTATE '45000'
    SET MESSAGE_TEXT = 'Transactions are immutable and cannot be modified or deleted';
END$$

-- Trigger 2: Immutable Ledger — Strictly reject any DELETE on transactions
CREATE TRIGGER `trg_transactions_before_delete`
BEFORE DELETE ON `transactions`
FOR EACH ROW
BEGIN
    SIGNAL SQLSTATE '45000'
    SET MESSAGE_TEXT = 'Transactions are immutable and cannot be modified or deleted';
END$$

-- Trigger 3: Reversal Validation & Anti-Chaining Verification
CREATE TRIGGER `trg_transactions_before_insert`
BEFORE INSERT ON `transactions`
FOR EACH ROW
BEGIN
    DECLARE v_orig_count INT DEFAULT 0;
    DECLARE v_orig_user_id BIGINT UNSIGNED;
    DECLARE v_orig_account_id BIGINT UNSIGNED;
    DECLARE v_orig_currency VARCHAR(10) CHARACTER SET utf8mb4 COLLATE utf8mb4_unicode_ci;
    DECLARE v_orig_type ENUM('buy', 'sell', 'dividend', 'interest', 'deposit', 'withdrawal', 'fee', 'reversal');
    DECLARE v_orig_gross_amount DECIMAL(18, 2);
    DECLARE v_orig_fee_amount DECIMAL(18, 2);
    DECLARE v_orig_tax_amount DECIMAL(18, 2);
    DECLARE v_orig_net_amount DECIMAL(18, 2);

    -- 1. Validate reversal type consistency
    IF NEW.transaction_type = 'reversal' AND NEW.reversal_of_transaction_id IS NULL THEN
        SIGNAL SQLSTATE '45000'
        SET MESSAGE_TEXT = 'Reversal transaction must specify reversal_of_transaction_id';
    END IF;

    IF NEW.transaction_type != 'reversal' AND NEW.reversal_of_transaction_id IS NOT NULL THEN
        SIGNAL SQLSTATE '45000'
        SET MESSAGE_TEXT = 'reversal_of_transaction_id can only be specified for transactions of type reversal';
    END IF;

    -- 2. If this is a reversal, validate against original transaction
    IF NEW.reversal_of_transaction_id IS NOT NULL THEN
        -- Prevent self-reference
        IF NEW.id IS NOT NULL AND NEW.id = NEW.reversal_of_transaction_id THEN
            SIGNAL SQLSTATE '45000'
            SET MESSAGE_TEXT = 'A transaction cannot reverse itself';
        END IF;

        -- Fetch original transaction details safely using aggregate functions to prevent NO DATA exception
        SELECT COUNT(*), 
               MAX(user_id), 
               MAX(account_id), 
               MAX(currency), 
               MAX(transaction_type), 
               MAX(gross_amount),
               MAX(fee_amount),
               MAX(tax_amount),
               MAX(net_amount)
        INTO v_orig_count, 
             v_orig_user_id, 
             v_orig_account_id, 
             v_orig_currency, 
             v_orig_type, 
             v_orig_gross_amount,
             v_orig_fee_amount,
             v_orig_tax_amount,
             v_orig_net_amount
        FROM `transactions`
        WHERE `id` = NEW.reversal_of_transaction_id;

        IF v_orig_count = 0 OR v_orig_user_id IS NULL THEN
            SIGNAL SQLSTATE '45000'
            SET MESSAGE_TEXT = 'Referenced transaction for reversal does not exist';
        END IF;

        -- 3. Prevent reversal chaining (cannot reverse a reversal)
        IF v_orig_type = 'reversal' THEN
            SIGNAL SQLSTATE '45000'
            SET MESSAGE_TEXT = 'Cannot reverse a transaction that is already a reversal';
        END IF;

        -- 4. User ownership validation
        IF NEW.user_id != v_orig_user_id THEN
            SIGNAL SQLSTATE '45000'
            SET MESSAGE_TEXT = 'Reversal must belong to the same user as the original transaction';
        END IF;

        -- 5. Account ownership validation
        IF NEW.account_id != v_orig_account_id THEN
            SIGNAL SQLSTATE '45000'
            SET MESSAGE_TEXT = 'Reversal must belong to the same financial account as the original transaction';
        END IF;

        -- 6. Currency validation
        IF NEW.currency != v_orig_currency THEN
            SIGNAL SQLSTATE '45000'
            SET MESSAGE_TEXT = 'Reversal currency must match original transaction currency';
        END IF;

        -- 7. Mirrored accounting fields validation
        IF NEW.gross_amount != v_orig_gross_amount THEN
            SIGNAL SQLSTATE '45000'
            SET MESSAGE_TEXT = 'Reversal gross_amount must mirror the original transaction gross_amount';
        END IF;

        IF NEW.fee_amount != v_orig_fee_amount THEN
            SIGNAL SQLSTATE '45000'
            SET MESSAGE_TEXT = 'Reversal fee_amount must mirror the original transaction fee_amount';
        END IF;

        IF NEW.tax_amount != v_orig_tax_amount THEN
            SIGNAL SQLSTATE '45000'
            SET MESSAGE_TEXT = 'Reversal tax_amount must mirror the original transaction tax_amount';
        END IF;

        -- 8. Monetary impact offset: net_amount must be exact negative of original net_amount
        IF NEW.net_amount != -v_orig_net_amount THEN
            SIGNAL SQLSTATE '45000'
            SET MESSAGE_TEXT = 'Reversal net_amount must be the exact negative of the original transaction net_amount';
        END IF;
    END IF;
END$$

DELIMITER ;

-- Restore environment variables
SET SQL_MODE=@OLD_SQL_MODE;
SET FOREIGN_KEY_CHECKS=@OLD_FOREIGN_KEY_CHECKS;
SET UNIQUE_CHECKS=@OLD_UNIQUE_CHECKS;
