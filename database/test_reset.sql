-- ============================================================================
-- FinSight Financial Intelligence Platform — Test-Only Environment Reset
-- Database Name : finsight_test_db (STRICTLY NOT finsight_db)
-- Version       : 1.3.0 (Phase 3.0.4: Safe Destructive Reset Verification)
-- WARNING       : DESTRUCTIVE ACTION — STRICTLY FOR DEDICATED TEST ENVIRONMENTS!
--                 NEVER RUN THIS SCRIPT ON PRODUCTION OR PERMANENT DATABASES.
--
-- EXACT SAFE INVOCATION SYNTAX:
--   mysql -S <test_socket> -u root -e "
--     SET @CONFIRM_DESTRUCTIVE_RESET = 'YES_I_AM_IN_A_TEST_ENVIRONMENT_AND_WANT_TO_TRUNCATE';
--     SOURCE /path/to/database/test_reset.sql;
--   "
-- ============================================================================

-- Safe default: Ensure finsight_test_db exists and select it
-- NEVER default to finsight_db
CREATE DATABASE IF NOT EXISTS `finsight_test_db`
    CHARACTER SET utf8mb4
    COLLATE utf8mb4_unicode_ci;

USE `finsight_test_db`;

DROP PROCEDURE IF EXISTS `sp_execute_test_reset`;

DELIMITER $$

CREATE PROCEDURE `sp_execute_test_reset`()
proc_block: BEGIN
    DECLARE v_current_db VARCHAR(64);
    SELECT DATABASE() INTO v_current_db;

    -- Safety Check 1: Refuse execution if current database is finsight_db (permanent production DB)
    IF v_current_db = 'finsight_db' THEN
        SIGNAL SQLSTATE '45000'
        SET MESSAGE_TEXT = 'FATAL: test_reset.sql refused to execute against permanent database finsight_db.';
    END IF;

    -- Safety Check 2: Require current database to be explicitly a designated test database
    IF v_current_db IS NULL OR (v_current_db != 'finsight_test_db' AND v_current_db NOT LIKE '%test%') THEN
        SIGNAL SQLSTATE '45000'
        SET MESSAGE_TEXT = 'SAFETY CHECK FAILED: test_reset.sql must only be executed on test databases.';
    END IF;

    -- Safety Check 3: Require explicit session confirmation flag (max 128 chars)
    IF @CONFIRM_DESTRUCTIVE_RESET IS NULL 
       OR @CONFIRM_DESTRUCTIVE_RESET != 'YES_I_AM_IN_A_TEST_ENVIRONMENT_AND_WANT_TO_TRUNCATE' THEN
        SIGNAL SQLSTATE '45000'
        SET MESSAGE_TEXT = 'test_reset.sql aborted: Missing confirmation @CONFIRM_DESTRUCTIVE_RESET';
    END IF;

    -- All safety checks passed: perform truncation
    SET @OLD_FOREIGN_KEY_CHECKS = @@FOREIGN_KEY_CHECKS;
    SET FOREIGN_KEY_CHECKS = 0;

    -- Truncate all 11 core tables
    TRUNCATE TABLE `technology_expenditure`;
    TRUNCATE TABLE `business_financial_details`;
    TRUNCATE TABLE `user_preferences`;
    TRUNCATE TABLE `portfolio_value_history`;
    TRUNCATE TABLE `target_allocations`;
    TRUNCATE TABLE `financial_goals`;
    TRUNCATE TABLE `transactions`;
    TRUNCATE TABLE `portfolio_holdings`;
    TRUNCATE TABLE `financial_accounts`;
    TRUNCATE TABLE `user_profiles`;
    TRUNCATE TABLE `users`;

    SET FOREIGN_KEY_CHECKS = @OLD_FOREIGN_KEY_CHECKS;

    SELECT CONCAT('WARNING: All 11 tables truncated in test database: ', v_current_db) AS `reset_status`;
END proc_block$$

DELIMITER ;

CALL `sp_execute_test_reset`();
DROP PROCEDURE `sp_execute_test_reset`;
