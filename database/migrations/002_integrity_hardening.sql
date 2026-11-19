-- ============================================================================
-- Migration: 002_integrity_hardening.sql
-- Database : finsight_db
-- Version  : 1.4.0 (Phase 3.0.5: Final SQL Audit Corrections)
-- Scope    : Upgrade Phase 3.0.0/3.0.1 schema to Phase 3.0.5:
--            1. Migration tracking & state enforcement (requires 001 applied, blocks replay)
--            2. Pre-migration data validation (aborts safely before any DDL if conflicts exist)
--            3. Composite unique keys for cross-user ownership & holding-account integrity
--            4. Composite foreign keys for account, holding, and reversal linkages
--            5. Cascade update protection (ON UPDATE RESTRICT on users, accounts, holdings, transactions)
--            6. Transaction-to-holding account consistency: (user_id, account_id, holding_id)
--            7. Reversal uniqueness constraint (max 1 reversal per transaction)
--            8. Accounting net-amount check constraints for all transaction types
--            9. Append-only ledger immutability triggers (block UPDATE and DELETE)
--            10. Reversal validation trigger (mirrored gross/fee/tax, sign offset, anti-chaining)
--            11. Post-migration structural validation (13 constraints & 3 triggers) & status commit
--
-- IMPORTANT ENGINE LIMITATION & RECOVERY GUIDANCE:
-- In MySQL InnoDB, DDL statements (ALTER TABLE, CREATE TRIGGER) cause an IMPLICIT COMMIT
-- and cannot be rolled back within a transaction. Therefore:
-- - The prevalidation procedure 'sp_validate_phase3_data' executes FIRST to verify
--   that zero integrity, accounting, or sequence violations exist in the current database.
-- - If prevalidation fails, the migration aborts with a SIGNAL error BEFORE any DDL runs,
--   leaving schema_migrations and all existing tables untouched.
-- - RECOVERY: If a catastrophic failure (e.g. server crash, disk full) occurs halfway
--   through DDL execution:
--     1. Inspect `schema_migrations`: the status will remain 'in_progress'.
--     2. Inspect `SHOW CREATE TABLE <table_name>` for each affected table.
--     3. Drop any partially added constraints (e.g. `ALTER TABLE t DROP FOREIGN KEY ...`).
--     4. Resolve underlying disk or database issues.
--     5. Delete or reset the 'in_progress' record in `schema_migrations`.
--     6. Re-run migration 002 or restore the database from the pre-migration backup.
-- ============================================================================

-- Database context should be established by caller (e.g. USE finsight_db;)
-- USE `finsight_db`;

SET @OLD_UNIQUE_CHECKS=@@UNIQUE_CHECKS, UNIQUE_CHECKS=0;
SET @OLD_FOREIGN_KEY_CHECKS=@@FOREIGN_KEY_CHECKS, FOREIGN_KEY_CHECKS=0;
SET @OLD_SQL_MODE=@@SQL_MODE, SQL_MODE='ONLY_FULL_GROUP_BY,STRICT_TRANS_TABLES,NO_ZERO_IN_DATE,NO_ZERO_DATE,ERROR_FOR_DIVISION_BY_ZERO,NO_ENGINE_SUBSTITUTION';

-- ----------------------------------------------------------------------------
-- Step 1: Pre-Migration Validation & State Check
-- Aborts safely before performing any DDL if existing data violates new integrity
-- or migration order/prerequisites are violated.
-- ----------------------------------------------------------------------------

DROP PROCEDURE IF EXISTS `sp_validate_phase3_data`;

DELIMITER $$
CREATE PROCEDURE `sp_validate_phase3_data`()
BEGIN
    DECLARE v_table_count INT DEFAULT 0;
    DECLARE v_mig001_count INT DEFAULT 0;
    DECLARE v_mig002_applied INT DEFAULT 0;
    DECLARE v_mig002_in_progress INT DEFAULT 0;
    DECLARE v_core_table_count INT DEFAULT 0;

    DECLARE v_mismatch_holdings INT DEFAULT 0;
    DECLARE v_mismatch_tx_acc INT DEFAULT 0;
    DECLARE v_mismatch_tx_hold INT DEFAULT 0;
    DECLARE v_mismatch_tx_hold_acc INT DEFAULT 0;
    DECLARE v_duplicate_reversals INT DEFAULT 0;
    DECLARE v_chained_reversals INT DEFAULT 0;
    DECLARE v_mismatch_reversals_user INT DEFAULT 0;
    DECLARE v_mismatch_reversals_acc INT DEFAULT 0;
    DECLARE v_mismatch_reversals_curr INT DEFAULT 0;
    DECLARE v_mismatch_reversals_amounts INT DEFAULT 0;
    DECLARE v_invalid_accounting_net INT DEFAULT 0;
    DECLARE v_reversal_type_inconsistency INT DEFAULT 0;

    -- Sequence Check 1: Verify schema_migrations table exists
    SELECT COUNT(*) INTO v_table_count
    FROM information_schema.tables
    WHERE table_schema = DATABASE() AND table_name = 'schema_migrations';

    IF v_table_count = 0 THEN
        SIGNAL SQLSTATE '45000'
        SET MESSAGE_TEXT = 'Migration 002 aborted: schema_migrations tracking table does not exist.';
    END IF;

    -- Sequence Check 2: Verify baseline migration 001 has been applied
    SELECT COUNT(*) INTO v_mig001_count
    FROM `schema_migrations`
    WHERE `version` = '001' AND `status` = 'applied';

    IF v_mig001_count = 0 THEN
        SIGNAL SQLSTATE '45000'
        SET MESSAGE_TEXT = 'Migration 002 aborted: Baseline migration 001 is missing or not applied.';
    END IF;

    -- Sequence Check 3: Prevent re-applying migration 002 if already applied
    SELECT COUNT(*) INTO v_mig002_applied
    FROM `schema_migrations`
    WHERE `version` = '002' AND `status` = 'applied';

    IF v_mig002_applied > 0 THEN
        SIGNAL SQLSTATE '45000'
        SET MESSAGE_TEXT = 'Migration 002 aborted: Migration 002 has already been applied.';
    END IF;

    -- Sequence Check 4: Check if migration 002 is in an incomplete or failed state
    SELECT COUNT(*) INTO v_mig002_in_progress
    FROM `schema_migrations`
    WHERE `version` = '002' AND `status` != 'applied';

    IF v_mig002_in_progress > 0 THEN
        SIGNAL SQLSTATE '45000'
        SET MESSAGE_TEXT = 'Migration 002 aborted: Migration 002 is in an incomplete or failed state. Manual intervention required.';
    END IF;

    -- Sequence Check 5: Verify all 11 core tables exist
    SELECT COUNT(*) INTO v_core_table_count
    FROM information_schema.tables
    WHERE table_schema = DATABASE() AND table_name IN (
        'users', 'user_profiles', 'financial_accounts', 'portfolio_holdings',
        'transactions', 'financial_goals', 'target_allocations', 'portfolio_value_history',
        'business_financial_details', 'technology_expenditure', 'user_preferences'
    );

    IF v_core_table_count < 11 THEN
        SIGNAL SQLSTATE '45000'
        SET MESSAGE_TEXT = 'Migration 002 aborted: One or more of the 11 baseline core tables are missing.';
    END IF;

    -- Integrity Check 1: Holdings associated with accounts owned by a different user
    SELECT COUNT(*) INTO v_mismatch_holdings
    FROM `portfolio_holdings` h
    JOIN `financial_accounts` a ON h.account_id = a.id
    WHERE h.user_id != a.user_id;

    IF v_mismatch_holdings > 0 THEN
        SIGNAL SQLSTATE '45000'
        SET MESSAGE_TEXT = 'Migration 002 aborted: Found portfolio_holdings belonging to a different user than the account.';
    END IF;

    -- Integrity Check 2: Transactions associated with accounts owned by a different user
    SELECT COUNT(*) INTO v_mismatch_tx_acc
    FROM `transactions` t
    JOIN `financial_accounts` a ON t.account_id = a.id
    WHERE t.user_id != a.user_id;

    IF v_mismatch_tx_acc > 0 THEN
        SIGNAL SQLSTATE '45000'
        SET MESSAGE_TEXT = 'Migration 002 aborted: Found transactions belonging to a different user than the account.';
    END IF;

    -- Integrity Check 3: Transactions associated with holdings owned by a different user
    SELECT COUNT(*) INTO v_mismatch_tx_hold
    FROM `transactions` t
    JOIN `portfolio_holdings` h ON t.holding_id = h.id
    WHERE t.holding_id IS NOT NULL AND t.user_id != h.user_id;

    IF v_mismatch_tx_hold > 0 THEN
        SIGNAL SQLSTATE '45000'
        SET MESSAGE_TEXT = 'Migration 002 aborted: Found transactions referencing holdings owned by a different user.';
    END IF;

    -- Integrity Check 4: Transactions referencing holdings in a different account (Holding-to-Account Mismatch)
    SELECT COUNT(*) INTO v_mismatch_tx_hold_acc
    FROM `transactions` t
    JOIN `portfolio_holdings` h ON t.holding_id = h.id
    WHERE t.holding_id IS NOT NULL AND t.account_id != h.account_id;

    IF v_mismatch_tx_hold_acc > 0 THEN
        SIGNAL SQLSTATE '45000'
        SET MESSAGE_TEXT = 'Migration 002 aborted: Found transactions referencing holdings that reside in a different account.';
    END IF;

    -- Integrity Check 5: Duplicate reversals referencing the same original transaction
    SELECT COUNT(*) INTO v_duplicate_reversals
    FROM (
        SELECT `reversal_of_transaction_id`
        FROM `transactions`
        WHERE `reversal_of_transaction_id` IS NOT NULL
        GROUP BY `reversal_of_transaction_id`
        HAVING COUNT(*) > 1
    ) dups;

    IF v_duplicate_reversals > 0 THEN
        SIGNAL SQLSTATE '45000'
        SET MESSAGE_TEXT = 'Migration 002 aborted: Found multiple reversals referencing the same original transaction.';
    END IF;

    -- Integrity Check 6: Reversals referencing another reversal transaction (Chained reversals)
    SELECT COUNT(*) INTO v_chained_reversals
    FROM `transactions` r
    JOIN `transactions` o ON r.reversal_of_transaction_id = o.id
    WHERE r.reversal_of_transaction_id IS NOT NULL AND o.transaction_type = 'reversal';

    IF v_chained_reversals > 0 THEN
        SIGNAL SQLSTATE '45000'
        SET MESSAGE_TEXT = 'Migration 002 aborted: Found a reversal referencing another reversal (chained reversal).';
    END IF;

    -- Integrity Check 7: Cross-user reversals
    SELECT COUNT(*) INTO v_mismatch_reversals_user
    FROM `transactions` r
    JOIN `transactions` o ON r.reversal_of_transaction_id = o.id
    WHERE r.reversal_of_transaction_id IS NOT NULL AND r.user_id != o.user_id;

    IF v_mismatch_reversals_user > 0 THEN
        SIGNAL SQLSTATE '45000'
        SET MESSAGE_TEXT = 'Migration 002 aborted: Found a reversal referencing an original transaction from a different user.';
    END IF;

    -- Integrity Check 8: Cross-account reversals
    SELECT COUNT(*) INTO v_mismatch_reversals_acc
    FROM `transactions` r
    JOIN `transactions` o ON r.reversal_of_transaction_id = o.id
    WHERE r.reversal_of_transaction_id IS NOT NULL AND r.account_id != o.account_id;

    IF v_mismatch_reversals_acc > 0 THEN
        SIGNAL SQLSTATE '45000'
        SET MESSAGE_TEXT = 'Migration 002 aborted: Found a reversal referencing an original transaction from a different account.';
    END IF;

    -- Integrity Check 9: Cross-currency reversals
    SELECT COUNT(*) INTO v_mismatch_reversals_curr
    FROM `transactions` r
    JOIN `transactions` o ON r.reversal_of_transaction_id = o.id
    WHERE r.reversal_of_transaction_id IS NOT NULL AND r.currency != o.currency;

    IF v_mismatch_reversals_curr > 0 THEN
        SIGNAL SQLSTATE '45000'
        SET MESSAGE_TEXT = 'Migration 002 aborted: Found a reversal with a different currency than the original transaction.';
    END IF;

    -- Integrity Check 10: Reversal amount integrity (mirrored gross/fee/tax and exact negative net_amount)
    SELECT COUNT(*) INTO v_mismatch_reversals_amounts
    FROM `transactions` r
    JOIN `transactions` o ON r.reversal_of_transaction_id = o.id
    WHERE r.reversal_of_transaction_id IS NOT NULL
      AND (
          r.gross_amount != o.gross_amount OR
          r.fee_amount != o.fee_amount OR
          r.tax_amount != o.tax_amount OR
          r.net_amount != -o.net_amount
      );

    IF v_mismatch_reversals_amounts > 0 THEN
        SIGNAL SQLSTATE '45000'
        SET MESSAGE_TEXT = 'Migration 002 aborted: Found a reversal whose gross, fee, tax, or net amounts do not mirror the original transaction.';
    END IF;

    -- Integrity Check 11: Reversal type and linkage consistency
    SELECT COUNT(*) INTO v_reversal_type_inconsistency
    FROM `transactions`
    WHERE (transaction_type = 'reversal' AND reversal_of_transaction_id IS NULL)
       OR (transaction_type != 'reversal' AND reversal_of_transaction_id IS NOT NULL);

    IF v_reversal_type_inconsistency > 0 THEN
        SIGNAL SQLSTATE '45000'
        SET MESSAGE_TEXT = 'Migration 002 aborted: Found transaction records with inconsistent reversal type or linkage.';
    END IF;

    -- Integrity Check 12: Accounting net formula compliance for non-reversal transactions
    SELECT COUNT(*) INTO v_invalid_accounting_net
    FROM `transactions`
    WHERE (
        transaction_type IN ('buy', 'withdrawal', 'fee')
        AND net_amount != -(gross_amount + fee_amount + tax_amount)
    ) OR (
        transaction_type IN ('deposit', 'sell', 'dividend', 'interest')
        AND net_amount != (gross_amount - fee_amount - tax_amount)
    );

    IF v_invalid_accounting_net > 0 THEN
        SIGNAL SQLSTATE '45000'
        SET MESSAGE_TEXT = 'Migration 002 aborted: Found transactions violating accounting sign conventions (net_amount formula).';
    END IF;

END$$
DELIMITER ;

CALL `sp_validate_phase3_data`();
DROP PROCEDURE `sp_validate_phase3_data`;

-- ----------------------------------------------------------------------------
-- Record Migration In-Progress
-- ----------------------------------------------------------------------------
INSERT INTO `schema_migrations` (`version`, `name`, `status`)
VALUES ('002', '002_integrity_hardening', 'in_progress');

-- ----------------------------------------------------------------------------
-- Step 2: Add Composite Unique Keys for Referential Integrity
-- ----------------------------------------------------------------------------

-- Add composite unique key on financial_accounts (user_id, id)
ALTER TABLE `financial_accounts`
    ADD CONSTRAINT `uq_financial_accounts_user_id` UNIQUE (`user_id`, `id`);

-- Add composite unique keys on portfolio_holdings (user_id, id) and (user_id, account_id, id)
ALTER TABLE `portfolio_holdings`
    ADD CONSTRAINT `uq_portfolio_holdings_user_id` UNIQUE (`user_id`, `id`),
    ADD CONSTRAINT `uq_portfolio_holdings_user_acc_id` UNIQUE (`user_id`, `account_id`, `id`);

-- Add composite unique key on transactions (user_id, id)
ALTER TABLE `transactions`
    ADD CONSTRAINT `uq_transactions_user_id` UNIQUE (`user_id`, `id`);

-- ----------------------------------------------------------------------------
-- Step 3: Upgrade Foreign Keys to Composite & Restrict Cascade Updates
-- Note: In MySQL InnoDB, DROP FOREIGN KEY and ADD CONSTRAINT with the same name
-- must be executed as separate statements to avoid Error 1826 (Duplicate name).
-- ----------------------------------------------------------------------------

-- In financial_accounts: harden user relationship against cascading updates
ALTER TABLE `financial_accounts`
    DROP FOREIGN KEY `fk_financial_accounts_user`;

ALTER TABLE `financial_accounts`
    ADD CONSTRAINT `fk_financial_accounts_user`
        FOREIGN KEY (`user_id`)
        REFERENCES `users` (`id`)
        ON DELETE RESTRICT
        ON UPDATE RESTRICT;

-- In portfolio_holdings: harden user and composite account relationships against cascading updates
ALTER TABLE `portfolio_holdings`
    DROP FOREIGN KEY `fk_portfolio_holdings_user`,
    DROP FOREIGN KEY `fk_portfolio_holdings_account`;

ALTER TABLE `portfolio_holdings`
    ADD CONSTRAINT `fk_portfolio_holdings_user`
        FOREIGN KEY (`user_id`)
        REFERENCES `users` (`id`)
        ON DELETE RESTRICT
        ON UPDATE RESTRICT,
    ADD CONSTRAINT `fk_portfolio_holdings_user_account`
        FOREIGN KEY (`user_id`, `account_id`)
        REFERENCES `financial_accounts` (`user_id`, `id`)
        ON DELETE RESTRICT
        ON UPDATE RESTRICT;

-- In transactions: harden user, account, holding, and reversal relationships against cascading updates
-- Also upgrade reversal_of_transaction_id index to a UNIQUE KEY
-- Also add 2-column index (user_id, account_id) and accounting net-amount check constraint
ALTER TABLE `transactions`
    DROP FOREIGN KEY `fk_transactions_user`,
    DROP FOREIGN KEY `fk_transactions_account`,
    DROP FOREIGN KEY `fk_transactions_holding`,
    DROP FOREIGN KEY `fk_transactions_reversal`;

ALTER TABLE `transactions`
    DROP INDEX `idx_transactions_reversal`,
    ADD INDEX `idx_transactions_user_account` (`user_id`, `account_id`),
    ADD CONSTRAINT `uq_transactions_reversal` UNIQUE (`reversal_of_transaction_id`),
    ADD CONSTRAINT `fk_transactions_user`
        FOREIGN KEY (`user_id`)
        REFERENCES `users` (`id`)
        ON DELETE RESTRICT
        ON UPDATE RESTRICT,
    ADD CONSTRAINT `fk_transactions_user_account`
        FOREIGN KEY (`user_id`, `account_id`)
        REFERENCES `financial_accounts` (`user_id`, `id`)
        ON DELETE RESTRICT
        ON UPDATE RESTRICT,
    ADD CONSTRAINT `fk_transactions_user_account_holding`
        FOREIGN KEY (`user_id`, `account_id`, `holding_id`)
        REFERENCES `portfolio_holdings` (`user_id`, `account_id`, `id`)
        ON DELETE RESTRICT
        ON UPDATE RESTRICT,
    ADD CONSTRAINT `fk_transactions_user_reversal`
        FOREIGN KEY (`user_id`, `reversal_of_transaction_id`)
        REFERENCES `transactions` (`user_id`, `id`)
        ON DELETE RESTRICT
        ON UPDATE RESTRICT,
    ADD CONSTRAINT `chk_transactions_accounting_net` CHECK (
        (transaction_type IN ('buy', 'withdrawal', 'fee') AND net_amount = -(gross_amount + fee_amount + tax_amount))
        OR
        (transaction_type IN ('deposit', 'sell', 'dividend', 'interest') AND net_amount = (gross_amount - fee_amount - tax_amount))
        OR
        (transaction_type = 'reversal')
    );

-- ----------------------------------------------------------------------------
-- Step 4: Install Hardened Ledger Immutability & Reversal Triggers
-- ----------------------------------------------------------------------------

DROP TRIGGER IF EXISTS `trg_transactions_before_update`;
DROP TRIGGER IF EXISTS `trg_transactions_before_delete`;
DROP TRIGGER IF EXISTS `trg_transactions_before_insert`;

DELIMITER $$

-- Trigger 1: Immutable Ledger — Reject any UPDATE on transactions
CREATE TRIGGER `trg_transactions_before_update`
BEFORE UPDATE ON `transactions`
FOR EACH ROW
BEGIN
    SIGNAL SQLSTATE '45000'
    SET MESSAGE_TEXT = 'Transactions are immutable and cannot be modified or deleted';
END$$

-- Trigger 2: Immutable Ledger — Reject any DELETE on transactions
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

-- ----------------------------------------------------------------------------
-- Step 5: Post-Migration Structural Validation & Migration Status Commit
-- ----------------------------------------------------------------------------

DROP PROCEDURE IF EXISTS `sp_post_validate_phase3_migration`;

DELIMITER $$
CREATE PROCEDURE `sp_post_validate_phase3_migration`()
BEGIN
    DECLARE v_missing_constraints INT DEFAULT 0;
    DECLARE v_missing_triggers INT DEFAULT 0;

    -- Check required unique, foreign key, and check constraints (13 total)
    SELECT COUNT(*) INTO v_missing_constraints
    FROM (
        SELECT 'uq_financial_accounts_user_id' AS constraint_name, 'financial_accounts' AS table_name, 'UNIQUE' AS constraint_type
        UNION ALL SELECT 'uq_portfolio_holdings_user_id', 'portfolio_holdings', 'UNIQUE'
        UNION ALL SELECT 'uq_portfolio_holdings_user_acc_id', 'portfolio_holdings', 'UNIQUE'
        UNION ALL SELECT 'uq_transactions_user_id', 'transactions', 'UNIQUE'
        UNION ALL SELECT 'uq_transactions_reversal', 'transactions', 'UNIQUE'
        UNION ALL SELECT 'fk_financial_accounts_user', 'financial_accounts', 'FOREIGN KEY'
        UNION ALL SELECT 'fk_portfolio_holdings_user', 'portfolio_holdings', 'FOREIGN KEY'
        UNION ALL SELECT 'fk_portfolio_holdings_user_account', 'portfolio_holdings', 'FOREIGN KEY'
        UNION ALL SELECT 'fk_transactions_user', 'transactions', 'FOREIGN KEY'
        UNION ALL SELECT 'fk_transactions_user_account', 'transactions', 'FOREIGN KEY'
        UNION ALL SELECT 'fk_transactions_user_account_holding', 'transactions', 'FOREIGN KEY'
        UNION ALL SELECT 'fk_transactions_user_reversal', 'transactions', 'FOREIGN KEY'
        UNION ALL SELECT 'chk_transactions_accounting_net', 'transactions', 'CHECK'
    ) required
    LEFT JOIN information_schema.table_constraints tc
        ON tc.constraint_schema = DATABASE()
        AND tc.table_name = required.table_name
        AND tc.constraint_name = required.constraint_name
        AND tc.constraint_type = required.constraint_type
    WHERE tc.constraint_name IS NULL;

    IF v_missing_constraints > 0 THEN
        UPDATE `schema_migrations` SET `status` = 'failed' WHERE `version` = '002';
        SIGNAL SQLSTATE '45000'
        SET MESSAGE_TEXT = 'Post-migration validation failed: Required constraints are missing or invalid.';
    END IF;

    -- Check required triggers
    SELECT COUNT(*) INTO v_missing_triggers
    FROM (
        SELECT 'trg_transactions_before_update' AS trigger_name
        UNION ALL SELECT 'trg_transactions_before_delete'
        UNION ALL SELECT 'trg_transactions_before_insert'
    ) required_trg
    LEFT JOIN information_schema.triggers t
        ON t.trigger_schema = DATABASE()
        AND t.trigger_name = required_trg.trigger_name
    WHERE t.trigger_name IS NULL;

    IF v_missing_triggers > 0 THEN
        UPDATE `schema_migrations` SET `status` = 'failed' WHERE `version` = '002';
        SIGNAL SQLSTATE '45000'
        SET MESSAGE_TEXT = 'Post-migration validation failed: Required immutability triggers are missing.';
    END IF;

    -- Everything verified: mark migration 002 applied
    UPDATE `schema_migrations`
    SET `status` = 'applied', `applied_at` = CURRENT_TIMESTAMP
    WHERE `version` = '002';

END$$
DELIMITER ;

CALL `sp_post_validate_phase3_migration`();
DROP PROCEDURE `sp_post_validate_phase3_migration`;

SET SQL_MODE=@OLD_SQL_MODE;
SET FOREIGN_KEY_CHECKS=@OLD_FOREIGN_KEY_CHECKS;
SET UNIQUE_CHECKS=@OLD_UNIQUE_CHECKS;
