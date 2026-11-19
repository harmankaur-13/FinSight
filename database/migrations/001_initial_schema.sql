-- ============================================================================
-- Migration: 001_initial_schema.sql
-- Database : finsight_db
-- Applied  : Initial setup of FinSight 11 core relational tables
-- ============================================================================

-- USE `finsight_db`;

SET @OLD_UNIQUE_CHECKS=@@UNIQUE_CHECKS, UNIQUE_CHECKS=0;
SET @OLD_FOREIGN_KEY_CHECKS=@@FOREIGN_KEY_CHECKS, FOREIGN_KEY_CHECKS=0;
SET @OLD_SQL_MODE=@@SQL_MODE, SQL_MODE='ONLY_FULL_GROUP_BY,STRICT_TRANS_TABLES,NO_ZERO_IN_DATE,NO_ZERO_DATE,ERROR_FOR_DIVISION_BY_ZERO,NO_ENGINE_SUBSTITUTION';

-- 1. users
CREATE TABLE IF NOT EXISTS `users` (
    `id` BIGINT UNSIGNED NOT NULL AUTO_INCREMENT,
    `email` VARCHAR(255) NOT NULL,
    `password_hash` VARCHAR(255) NOT NULL,
    `name` VARCHAR(150) NOT NULL,
    `user_type` ENUM('student', 'business', 'tech') NOT NULL,
    `is_demo` BOOLEAN NOT NULL DEFAULT FALSE,
    `needs_onboarding` BOOLEAN NOT NULL DEFAULT TRUE,
    `created_at` TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
    `updated_at` TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
    PRIMARY KEY (`id`),
    UNIQUE KEY `uq_users_email` (`email`),
    INDEX `idx_users_user_type` (`user_type`),
    INDEX `idx_users_created_at` (`created_at`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- 2. user_profiles
CREATE TABLE IF NOT EXISTS `user_profiles` (
    `id` BIGINT UNSIGNED NOT NULL AUTO_INCREMENT,
    `user_id` BIGINT UNSIGNED NOT NULL,
    `currency` VARCHAR(10) NOT NULL DEFAULT 'INR',
    `country` VARCHAR(100) NOT NULL DEFAULT 'India',
    `financial_objective` VARCHAR(100) NOT NULL DEFAULT 'Wealth creation',
    `risk_tolerance` ENUM('Conservative', 'Moderate', 'Aggressive') NOT NULL DEFAULT 'Moderate',
    `investment_experience` ENUM('Beginner', 'Intermediate', 'Advanced') NOT NULL DEFAULT 'Beginner',
    `investment_horizon` VARCHAR(50) NOT NULL DEFAULT '3-5 years',
    `education_level` VARCHAR(100) NULL,
    `income_source` VARCHAR(100) NULL,
    `monthly_income` DECIMAL(15, 2) NULL,
    `monthly_expenses` DECIMAL(15, 2) NULL,
    `monthly_savings` DECIMAL(15, 2) NULL,
    `existing_savings` DECIMAL(15, 2) NULL,
    `knowledge_level` ENUM('Beginner', 'Intermediate', 'Advanced') NULL DEFAULT 'Beginner',
    `learning_goals` TEXT NULL,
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
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- 3. financial_accounts
CREATE TABLE IF NOT EXISTS `financial_accounts` (
    `id` BIGINT UNSIGNED NOT NULL AUTO_INCREMENT,
    `user_id` BIGINT UNSIGNED NOT NULL,
    `account_name` VARCHAR(150) NOT NULL,
    `account_type` ENUM('brokerage', 'bank', 'crypto_wallet', 'treasury', 'fixed_deposit', 'real_estate', 'other') NOT NULL,
    `institution_name` VARCHAR(150) NULL,
    `account_number_mask` VARCHAR(50) NULL,
    `currency` VARCHAR(10) NOT NULL DEFAULT 'INR',
    `current_balance` DECIMAL(18, 2) NOT NULL DEFAULT 0.00,
    `is_active` BOOLEAN NOT NULL DEFAULT TRUE,
    `created_at` TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
    `updated_at` TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
    PRIMARY KEY (`id`),
    INDEX `idx_financial_accounts_user` (`user_id`),
    INDEX `idx_financial_accounts_type` (`account_type`),
    CONSTRAINT `fk_financial_accounts_user`
        FOREIGN KEY (`user_id`)
        REFERENCES `users` (`id`)
        ON DELETE RESTRICT
        ON UPDATE CASCADE
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- 4. portfolio_holdings
CREATE TABLE IF NOT EXISTS `portfolio_holdings` (
    `id` BIGINT UNSIGNED NOT NULL AUTO_INCREMENT,
    `user_id` BIGINT UNSIGNED NOT NULL,
    `account_id` BIGINT UNSIGNED NOT NULL,
    `asset_name` VARCHAR(150) NOT NULL,
    `ticker_symbol` VARCHAR(30) NULL,
    `asset_type` ENUM('Stocks', 'Mutual Funds', 'ETFs', 'Bonds', 'Fixed Deposits', 'Gold', 'Crypto', 'Cash', 'Real Estate', 'Other') NOT NULL,
    `sector` VARCHAR(100) NULL,
    `valuation_method` ENUM('quantity_price', 'manual') NOT NULL DEFAULT 'manual',
    `quantity` DECIMAL(18, 6) NULL,
    `purchase_price` DECIMAL(18, 4) NULL,
    `current_price` DECIMAL(18, 4) NULL,
    `invested_amount` DECIMAL(18, 2) NOT NULL DEFAULT 0.00,
    `current_value` DECIMAL(18, 2) NOT NULL DEFAULT 0.00,
    `target_allocation_pct` DECIMAL(5, 2) NULL,
    `liquidity_classification` ENUM('ultra_liquid', 'liquid', 'semi_liquid', 'illiquid') NULL,
    `is_active` BOOLEAN NOT NULL DEFAULT TRUE,
    `created_at` TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
    `updated_at` TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
    PRIMARY KEY (`id`),
    INDEX `idx_portfolio_holdings_user` (`user_id`),
    INDEX `idx_portfolio_holdings_account` (`account_id`),
    INDEX `idx_portfolio_holdings_type` (`asset_type`),
    INDEX `idx_portfolio_holdings_symbol` (`ticker_symbol`),
    INDEX `idx_portfolio_holdings_user_active` (`user_id`, `is_active`),
    CONSTRAINT `fk_portfolio_holdings_user`
        FOREIGN KEY (`user_id`)
        REFERENCES `users` (`id`)
        ON DELETE RESTRICT
        ON UPDATE CASCADE,
    CONSTRAINT `fk_portfolio_holdings_account`
        FOREIGN KEY (`account_id`)
        REFERENCES `financial_accounts` (`id`)
        ON DELETE RESTRICT
        ON UPDATE CASCADE,
    CONSTRAINT `chk_holdings_invested_amount` CHECK (`invested_amount` >= 0.00),
    CONSTRAINT `chk_holdings_current_value` CHECK (`current_value` >= 0.00),
    CONSTRAINT `chk_holdings_quantity` CHECK (`quantity` IS NULL OR `quantity` >= 0),
    CONSTRAINT `chk_holdings_purchase_price` CHECK (`purchase_price` IS NULL OR `purchase_price` >= 0.0000),
    CONSTRAINT `chk_holdings_current_price` CHECK (`current_price` IS NULL OR `current_price` >= 0.0000),
    CONSTRAINT `chk_holdings_target_allocation` CHECK (`target_allocation_pct` IS NULL OR (`target_allocation_pct` >= 0.00 AND `target_allocation_pct` <= 100.00))
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- 5. transactions
CREATE TABLE IF NOT EXISTS `transactions` (
    `id` BIGINT UNSIGNED NOT NULL AUTO_INCREMENT,
    `user_id` BIGINT UNSIGNED NOT NULL,
    `account_id` BIGINT UNSIGNED NOT NULL,
    `holding_id` BIGINT UNSIGNED NULL,
    `transaction_type` ENUM('buy', 'sell', 'dividend', 'interest', 'deposit', 'withdrawal', 'fee', 'reversal') NOT NULL,
    `transaction_status` ENUM('pending', 'completed', 'reversed', 'failed') NOT NULL DEFAULT 'completed',
    `quantity` DECIMAL(18, 6) NULL,
    `unit_price` DECIMAL(18, 4) NULL,
    `gross_amount` DECIMAL(18, 2) NOT NULL,
    `fee_amount` DECIMAL(18, 2) NOT NULL DEFAULT 0.00,
    `tax_amount` DECIMAL(18, 2) NOT NULL DEFAULT 0.00,
    `net_amount` DECIMAL(18, 2) NOT NULL,
    `currency` VARCHAR(10) NOT NULL DEFAULT 'INR',
    `transaction_date` DATETIME NOT NULL,
    `reversal_of_transaction_id` BIGINT UNSIGNED NULL,
    `reference_number` VARCHAR(100) NULL,
    `notes` TEXT NULL,
    `created_at` TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
    PRIMARY KEY (`id`),
    UNIQUE KEY `uq_transactions_ref_number` (`reference_number`),
    INDEX `idx_transactions_user_date` (`user_id`, `transaction_date` DESC),
    INDEX `idx_transactions_account` (`account_id`),
    INDEX `idx_transactions_holding` (`holding_id`),
    INDEX `idx_transactions_reversal` (`reversal_of_transaction_id`),
    INDEX `idx_transactions_type_status` (`transaction_type`, `transaction_status`),
    CONSTRAINT `fk_transactions_user`
        FOREIGN KEY (`user_id`)
        REFERENCES `users` (`id`)
        ON DELETE RESTRICT
        ON UPDATE CASCADE,
    CONSTRAINT `fk_transactions_account`
        FOREIGN KEY (`account_id`)
        REFERENCES `financial_accounts` (`id`)
        ON DELETE RESTRICT
        ON UPDATE CASCADE,
    CONSTRAINT `fk_transactions_holding`
        FOREIGN KEY (`holding_id`)
        REFERENCES `portfolio_holdings` (`id`)
        ON DELETE SET NULL
        ON UPDATE CASCADE,
    CONSTRAINT `fk_transactions_reversal`
        FOREIGN KEY (`reversal_of_transaction_id`)
        REFERENCES `transactions` (`id`)
        ON DELETE RESTRICT
        ON UPDATE CASCADE,
    CONSTRAINT `chk_transactions_gross_amount` CHECK (`gross_amount` >= 0.00),
    CONSTRAINT `chk_transactions_fee_amount` CHECK (`fee_amount` >= 0.00),
    CONSTRAINT `chk_transactions_tax_amount` CHECK (`tax_amount` >= 0.00)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- 6. financial_goals
CREATE TABLE IF NOT EXISTS `financial_goals` (
    `id` BIGINT UNSIGNED NOT NULL AUTO_INCREMENT,
    `user_id` BIGINT UNSIGNED NOT NULL,
    `title` VARCHAR(150) NOT NULL,
    `category` ENUM('emergency_fund', 'milestone', 'education', 'retirement', 'capex', 'working_capital', 'travel', 'acquisition', 'other') NOT NULL DEFAULT 'other',
    `target_amount` DECIMAL(18, 2) NOT NULL,
    `current_amount` DECIMAL(18, 2) NOT NULL DEFAULT 0.00,
    `monthly_contribution` DECIMAL(18, 2) NULL,
    `target_date` DATE NULL,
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
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- 7. target_allocations
CREATE TABLE IF NOT EXISTS `target_allocations` (
    `id` BIGINT UNSIGNED NOT NULL AUTO_INCREMENT,
    `user_id` BIGINT UNSIGNED NOT NULL,
    `asset_class` ENUM('Stocks', 'Mutual Funds', 'ETFs', 'Bonds', 'Fixed Deposits', 'Gold', 'Crypto', 'Cash', 'Real Estate', 'Other') NOT NULL,
    `target_percentage` DECIMAL(5, 2) NOT NULL,
    `color_hex` VARCHAR(7) NULL,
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
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- 8. portfolio_value_history
CREATE TABLE IF NOT EXISTS `portfolio_value_history` (
    `id` BIGINT UNSIGNED NOT NULL AUTO_INCREMENT,
    `user_id` BIGINT UNSIGNED NOT NULL,
    `snapshot_date` DATE NOT NULL,
    `total_value` DECIMAL(18, 2) NOT NULL,
    `total_invested` DECIMAL(18, 2) NOT NULL,
    `unrealized_profit_loss` DECIMAL(18, 2) NOT NULL,
    `performance_percentage` DECIMAL(7, 3) NOT NULL,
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
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- 9. business_financial_details
CREATE TABLE IF NOT EXISTS `business_financial_details` (
    `id` BIGINT UNSIGNED NOT NULL AUTO_INCREMENT,
    `user_id` BIGINT UNSIGNED NOT NULL,
    `business_name` VARCHAR(150) NOT NULL,
    `industry` VARCHAR(100) NOT NULL,
    `business_size` VARCHAR(50) NOT NULL,
    `annual_revenue` DECIMAL(18, 2) NULL,
    `monthly_revenue` DECIMAL(18, 2) NULL,
    `monthly_operating_expenses` DECIMAL(18, 2) NULL,
    `cash_reserves` DECIMAL(18, 2) NULL,
    `short_term_liabilities` DECIMAL(18, 2) NOT NULL DEFAULT 0.00,
    `long_term_liabilities` DECIMAL(18, 2) NOT NULL DEFAULT 0.00,
    `expected_upcoming_obligations` DECIMAL(18, 2) NULL,
    `min_desired_cash_reserve` DECIMAL(18, 2) NULL,
    `expected_capital_requirements` DECIMAL(18, 2) NULL,
    `reporting_currency` VARCHAR(10) NOT NULL DEFAULT 'INR',
    `operating_runway_months` DECIMAL(5, 2) NULL,
    `portfolio_beta` DECIMAL(5, 3) NULL,
    `annualized_volatility` DECIMAL(5, 2) NULL,
    `sharpe_ratio` DECIMAL(5, 3) NULL,
    `stress_test_loss_simulated` DECIMAL(18, 2) NULL,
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
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- 10. technology_expenditure
CREATE TABLE IF NOT EXISTS `technology_expenditure` (
    `id` BIGINT UNSIGNED NOT NULL AUTO_INCREMENT,
    `user_id` BIGINT UNSIGNED NOT NULL,
    `organization_name` VARCHAR(150) NOT NULL,
    `tech_industry` VARCHAR(100) NOT NULL,
    `organization_size` VARCHAR(50) NOT NULL,
    `annual_tech_budget` DECIMAL(18, 2) NULL,
    `monthly_tech_expenditure` DECIMAL(18, 2) NULL,
    `cloud_infrastructure_spend` DECIMAL(18, 2) NULL,
    `software_licensing_spend` DECIMAL(18, 2) NULL,
    `hardware_spend` DECIMAL(18, 2) NULL,
    `cybersecurity_spend` DECIMAL(18, 2) NULL,
    `it_operations_spend` DECIMAL(18, 2) NULL,
    `research_development_spend` DECIMAL(18, 2) NULL,
    `other_tech_spend` DECIMAL(18, 2) NULL,
    `cost_loss_exposure` DECIMAL(18, 2) NULL,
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
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- 11. user_preferences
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
    `student_budget_limit` DECIMAL(15, 2) NULL,
    `student_savings_goal` DECIMAL(15, 2) NULL,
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
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- 12. schema_migrations
CREATE TABLE IF NOT EXISTS `schema_migrations` (
    `version` VARCHAR(32) NOT NULL,
    `name` VARCHAR(255) NOT NULL,
    `applied_at` TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
    `status` ENUM('in_progress', 'applied', 'failed') NOT NULL DEFAULT 'in_progress',
    PRIMARY KEY (`version`),
    INDEX `idx_schema_migrations_status` (`status`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- Record baseline migration 001
INSERT INTO `schema_migrations` (`version`, `name`, `status`)
VALUES ('001', '001_initial_schema', 'applied')
ON DUPLICATE KEY UPDATE `status` = 'applied';

SET SQL_MODE=@OLD_SQL_MODE;
SET FOREIGN_KEY_CHECKS=@OLD_FOREIGN_KEY_CHECKS;
SET UNIQUE_CHECKS=@OLD_UNIQUE_CHECKS;

