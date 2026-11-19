# FinSight — Database Architecture & Setup Guide (Phase 3.0.5 Hardened)

> **Database:** `finsight_db`  
> **Version:** `1.4.0` (Phase 3.0.5: Final SQL Audit Corrections)  
> **Target Engine:** MySQL 8.0+ / MySQL 9.7.1+ (InnoDB Engine, `utf8mb4_unicode_ci`)  
> **Status:** Hardened Relational Database Implementation (Strictly Independent of Frontend)  
> **Notice:** Implementation-ready and verified against rigorous integrity suites; not certified as production-ready without external application services, connection pooling, and multi-region replication.  
> **Location:** `database/`

---

## 1. Overview & Architectural Boundaries

FinSight Phase 3.0.5 delivers an end-to-end hardened relational database architecture for MySQL. It resolves the final structural ledger integrity, destructive script safety, migration tracking, and post-validation requirements:
- **Comprehensive Constraint Post-Validation:** Migration 002 includes explicit verification of all 13 structural constraints (5 unique keys, 7 foreign keys, and 1 check constraint `chk_transactions_accounting_net`) and all 3 immutability triggers via `sp_post_validate_phase3_migration` before committing `applied` status.
- **Migration Status Protection:** `database/schema.sql` uses `INSERT IGNORE` to safely record baseline migration status without overwriting `in_progress` or `failed` states or resetting timestamps upon re-execution.
- **Foreign Key Architectural Duality:** Accurately balances 7 core ledger foreign keys enforcing `ON UPDATE RESTRICT` (preventing indirect trigger bypass) with 7 user peripheral foreign keys maintaining `ON UPDATE CASCADE` (enabling clean onboarding and lifecycle cascades).
- **Atomic Seed Execution with Full Rollback:** `seed.sql` encapsulates all DML in a single atomic transaction backed by `DECLARE EXIT HANDLER FOR SQLEXCEPTION BEGIN ROLLBACK; RESIGNAL; END;`, guaranteeing zero partial records across all 11 tables upon any failure.
- **Safe-by-Default Destructive Reset:** `database/test_reset.sql` strictly defaults to dedicated test databases (`finsight_test_db`), unconditionally rejects execution if `DATABASE() = 'finsight_db'`, and aborts immediately unless an explicit session confirmation variable `@CONFIRM_DESTRUCTIVE_RESET` is provided.
- **Localhost-Only Network Hardening:** All test instances bind strictly to `127.0.0.1` (`--bind-address=127.0.0.1`), eliminating exposure to wildcard `0.0.0.0` or external network interfaces.
- **Zero Frontend Coupling:** MySQL remains completely decoupled from the React 18 + Vite frontend. No backend Node.js APIs, Express services, or database drivers are linked to the frontend.

---

## 2. Directory Structure

```text
database/
├── schema.sql                 # Complete hardened database & table DDL (fresh installations)
├── seed.sql                   # Atomic, safe, non-destructive dynamic demonstration seed data
├── verify.sql                 # Automated read-only catalog audit & persona validation queries
├── test_reset.sql             # Safe-by-default test reset script (requires explicit confirmation)
├── README.md                  # Comprehensive setup, migration, and operational guide
├── migrations/
│   ├── 001_initial_schema.sql       # Baseline schema definition with schema_migrations tracking
│   └── 002_integrity_hardening.sql  # Hardening migration: composite keys, triggers, validations
└── tests/
    └── run_all_integrity_tests.sh   # 72-test automated suite executed on isolated disposable MySQL instance
```

---

## 3. Database Schema & Composite Ownership Architecture

### 3.1 Entity-Relationship (ER) Diagram

```mermaid
erDiagram
    users ||--|| user_profiles : "1:1 profile"
    users ||--o{ financial_accounts : "1:N owns accounts (user_id, id)"
    users ||--o{ portfolio_holdings : "1:N owns holdings (user_id, id)"
    users ||--o{ transactions : "1:N executes (user_id, id)"
    users ||--o{ financial_goals : "1:N tracks"
    users ||--o{ target_allocations : "1:N configures"
    users ||--o{ portfolio_value_history : "1:N tracks history"
    users ||--o| business_financial_details : "1:1 business metrics"
    users ||--o{ technology_expenditure : "1:N tech budget"
    users ||--|| user_preferences : "1:1 preferences"
    schema_migrations ||--o{ users : "tracks version history"

    financial_accounts ||--o{ portfolio_holdings : "holds (user_id, account_id)"
    financial_accounts ||--o{ transactions : "settles (user_id, account_id)"
    portfolio_holdings ||--o{ transactions : "transacts (user_id, account_id, holding_id)"
    transactions ||--o| transactions : "reverses (user_id, reversal_id)"
```

### 3.2 Referential Action Matrix & Foreign Key Duality

FinSight implements a deliberate architectural duality across its 14 foreign keys, distinguishing the **7 core financial ledger relationships** from the **7 user profile and preference peripheral relationships**:

#### 3.2.1 Core Financial Ledger Foreign Keys (7 Relationships — `ON DELETE RESTRICT ON UPDATE RESTRICT`)

These 7 relationships govern the core immutable accounting and investment ledger. Historical financial movements, settled balances, and trade executions must never be mutated or orphaned:

| Table Name | Constraint Name | Child Column(s) | Parent Reference | Referential Action |
| :--- | :--- | :--- | :--- | :--- |
| `financial_accounts` | `fk_financial_accounts_user` | `(user_id)` | `users(id)` | `ON DELETE RESTRICT ON UPDATE RESTRICT` |
| `portfolio_holdings` | `fk_portfolio_holdings_user` | `(user_id)` | `users(id)` | `ON DELETE RESTRICT ON UPDATE RESTRICT` |
| `portfolio_holdings` | `fk_portfolio_holdings_user_account` | `(user_id, account_id)` | `financial_accounts(user_id, id)` | `ON DELETE RESTRICT ON UPDATE RESTRICT` |
| `transactions` | `fk_transactions_user` | `(user_id)` | `users(id)` | `ON DELETE RESTRICT ON UPDATE RESTRICT` |
| `transactions` | `fk_transactions_user_account` | `(user_id, account_id)` | `financial_accounts(user_id, id)` | `ON DELETE RESTRICT ON UPDATE RESTRICT` |
| `transactions` | `fk_transactions_user_account_holding` | `(user_id, account_id, holding_id)` | `portfolio_holdings(user_id, account_id, id)` | `ON DELETE RESTRICT ON UPDATE RESTRICT` |
| `transactions` | `fk_transactions_user_reversal` | `(user_id, reversal_of_transaction_id)` | `transactions(user_id, id)` | `ON DELETE RESTRICT ON UPDATE RESTRICT` |

> [!IMPORTANT]
> **Why ON UPDATE RESTRICT is Essential for Ledger Immutability:**  
> In MySQL InnoDB, cascading foreign-key actions (`ON UPDATE CASCADE`) **do not activate row-level triggers** (`BEFORE UPDATE`, `AFTER UPDATE`).  
> If ledger foreign keys used `ON UPDATE CASCADE`, updating a parent `user_id` in `users` or an `account_id` in `financial_accounts` would silently cascade down into the `transactions` table, modifying historical ledger records without firing `trg_transactions_before_update`.  
> By enforcing `ON DELETE RESTRICT ON UPDATE RESTRICT` across all referenced identity keys, MySQL completely rejects any attempt to update parent primary keys while child financial records exist (Error 1451).

#### 3.2.2 User Profile & Preference Peripheral Foreign Keys (7 Relationships — `ON DELETE CASCADE ON UPDATE CASCADE`)

These 7 relationships govern user metadata, onboarding questionnaires, user configurations, and historical analytical reporting caches:

| Table Name | Constraint Name | Child Column(s) | Parent Reference | Referential Action |
| :--- | :--- | :--- | :--- | :--- |
| `user_profiles` | `fk_user_profiles_user` | `(user_id)` | `users(id)` | `ON DELETE CASCADE ON UPDATE CASCADE` |
| `financial_goals` | `fk_financial_goals_user` | `(user_id)` | `users(id)` | `ON DELETE CASCADE ON UPDATE CASCADE` |
| `target_allocations` | `fk_target_allocations_user` | `(user_id)` | `users(id)` | `ON DELETE CASCADE ON UPDATE CASCADE` |
| `portfolio_value_history` | `fk_portfolio_value_history_user` | `(user_id)` | `users(id)` | `ON DELETE CASCADE ON UPDATE CASCADE` |
| `business_financial_details` | `fk_business_financial_details_user` | `(user_id)` | `users(id)` | `ON DELETE CASCADE ON UPDATE CASCADE` |
| `technology_expenditure` | `fk_technology_expenditure_user` | `(user_id)` | `users(id)` | `ON DELETE CASCADE ON UPDATE CASCADE` |
| `user_preferences` | `fk_user_preferences_user` | `(user_id)` | `users(id)` | `ON DELETE CASCADE ON UPDATE CASCADE` |

> [!NOTE]
> **Why Peripheral Tables Retain CASCADE:**  
> Peripheral tables represent user preferences, settings, onboarding survey responses, and analytical caches that have no ledger immutability or audit trigger requirements. Retaining `ON DELETE CASCADE ON UPDATE CASCADE` allows user lifecycle operations (such as onboarding re-keying or deletion of un-activated users before financial transactions occur) to cleanly clean up profile and preference data.  
> Crucially, as soon as a user creates any financial account, holding, or transaction, the 7 core ledger `ON UPDATE RESTRICT` foreign keys lock `users.id` at the database engine level, rendering `users.id` completely immutable for any active financial participant.

---

## 4. Ledger Immutability, Accounting Formulas & Reversal Rules

### 4.1 Immutability Triggers
- `trg_transactions_before_update`: Rejects any `UPDATE` on `transactions` with `SIGNAL SQLSTATE '45000'` ("Transactions are immutable and cannot be modified or deleted").
- `trg_transactions_before_delete`: Rejects any `DELETE` on `transactions` with `SIGNAL SQLSTATE '45000'`.
- *Effective Status View:* Because original records are never updated, when a transaction is reversed, its recorded status remains unchanged. Applications derive the effective status dynamically:
  ```sql
  SELECT t.*, CASE WHEN rev.id IS NOT NULL THEN 'reversed' ELSE t.transaction_status END AS effective_status
  FROM transactions t
  LEFT JOIN transactions rev ON rev.reversal_of_transaction_id = t.id;
  ```

### 4.2 Accounting Sign Conventions & Check Constraints
Check constraint `chk_transactions_accounting_net` enforces mathematical sign conventions:
- **Cash Outflows (`buy`, `withdrawal`, `fee`):**
  $$\text{net\_amount} = -(\text{gross\_amount} + \text{fee\_amount} + \text{tax\_amount}) \le 0$$
- **Cash Inflows (`deposit`, `sell`, `dividend`, `interest`):**
  $$\text{net\_amount} = \text{gross\_amount} - \text{fee\_amount} - \text{tax\_amount}$$
- **Reversals (`reversal`):**
  Validated via `trg_transactions_before_insert` to mirror original amounts and negate net impact:
  $$\text{gross\_amount} = \text{orig.gross}, \quad \text{fee\_amount} = \text{orig.fee}, \quad \text{tax\_amount} = \text{orig.tax}$$
  $$\text{net\_amount} = -\text{orig.net\_amount}$$

### 4.3 Reversal Validation Trigger (`trg_transactions_before_insert`)
When an entry has `transaction_type = 'reversal'` or specifies `reversal_of_transaction_id`:
1. **Consistency:** Requires `reversal_of_transaction_id IS NOT NULL` if `type = 'reversal'`, and forbids `reversal_of_transaction_id` for other transaction types.
2. **Existence:** Verifies the referenced original transaction exists.
3. **Anti-Chaining:** Verifies the referenced transaction is **not** itself a reversal (`v_orig_type != 'reversal'`).
4. **Ownership:** Verifies `NEW.user_id = original.user_id` (also enforced by composite FK).
5. **Account Match:** Verifies `NEW.account_id = original.account_id`.
6. **Currency Match:** Verifies `NEW.currency = original.currency` with explicit collation handling (`utf8mb4_unicode_ci`).
7. **Mirrored Amounts:** Verifies `gross_amount`, `fee_amount`, and `tax_amount` exactly match the original transaction.
8. **Exact Monetary Offset:** Verifies `NEW.net_amount = -original.net_amount` using exact `DECIMAL` comparison.
9. **Anti-Self-Reference:** Verifies `NEW.id != NEW.reversal_of_transaction_id`.
10. **Uniqueness:** The unique constraint `uq_transactions_reversal` guarantees at the engine level that at most one reversal can ever be recorded for any given transaction.

---

## 5. Migration Version Tracking & Sequential Integrity

### 5.1 The `schema_migrations` Table
All database migrations are tracked in the `schema_migrations` ledger:
```sql
CREATE TABLE IF NOT EXISTS `schema_migrations` (
    `version` VARCHAR(32) NOT NULL,
    `name` VARCHAR(255) NOT NULL,
    `applied_at` TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
    `status` ENUM('in_progress', 'applied', 'failed') NOT NULL DEFAULT 'in_progress',
    PRIMARY KEY (`version`),
    INDEX `idx_schema_migrations_status` (`status`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;
```

### 5.2 Migration 002 Lifecycle & Verification Gates
1. **Pre-Validation Gate (`sp_validate_phase3_data`):**
   - Verifies `schema_migrations` table exists.
   - Verifies migration `001` has status `applied`.
   - Rejects execution if migration `002` is already marked `applied` (replay prevention).
   - Rejects execution if migration `002` is marked `in_progress` or `failed`.
   - Verifies all 11 core tables exist.
   - Executes 12 data integrity pre-checks (cross-user accounts, holdings, transactions, reversals, net accounting formulas).
   - *If any check fails, execution aborts with `SIGNAL SQLSTATE '45000'` BEFORE any DDL is executed.*
2. **State Marking:** Inserts record with `version = '002'`, `status = 'in_progress'`.
3. **DDL Execution:** Applies composite keys, drops weak foreign keys, and adds hardened foreign keys with `ON UPDATE RESTRICT`.
4. **Post-Validation Gate (`sp_post_validate_phase3_migration`):**
   - Queries `information_schema.table_constraints` to verify all 13 structural constraints exist with exact constraint type matches:
     - **5 Unique Constraints (`UNIQUE`):** `uq_financial_accounts_user_id`, `uq_portfolio_holdings_user_id`, `uq_portfolio_holdings_user_acc_id`, `uq_transactions_user_id`, `uq_transactions_reversal`.
     - **7 Ledger Foreign Keys (`FOREIGN KEY`):** `fk_financial_accounts_user`, `fk_portfolio_holdings_user`, `fk_portfolio_holdings_user_account`, `fk_transactions_user`, `fk_transactions_user_account`, `fk_transactions_user_account_holding`, `fk_transactions_user_reversal`.
     - **1 Accounting Check Constraint (`CHECK`):** `chk_transactions_accounting_net`.
   - Queries `information_schema.triggers` to verify all 3 immutability triggers exist:
     - `trg_transactions_before_update`
     - `trg_transactions_before_delete`
     - `trg_transactions_before_insert`
   - If any constraint or trigger is missing or has an invalid type, sets `status = 'failed'` in `schema_migrations` and signals `SQLSTATE '45000'`.
   - On complete verification success, commits `status = 'applied'` with updated timestamp.

### 5.3 DDL Failure Recovery Procedures
Because MySQL InnoDB DDL causes an implicit commit, if an unexpected system failure (e.g. disk exhaustion or node termination) occurs during DDL execution:
1. **Inspect Status:**
   ```sql
   SELECT * FROM schema_migrations;
   ```
   If migration `002` shows `in_progress`, partial DDL was committed.
2. **Inspect Existing Constraints:**
   ```sql
   SELECT table_name, constraint_name 
   FROM information_schema.table_constraints 
   WHERE table_schema = DATABASE() AND constraint_name LIKE 'fk_%';
   ```
3. **Recovery Actions:**
   - Drop any partially applied foreign keys or indexes.
   - Remove the `in_progress` record from `schema_migrations` (`DELETE FROM schema_migrations WHERE version = '002';`).
   - Resolve the underlying environmental issue.
   - Re-run `database/migrations/002_integrity_hardening.sql` or restore from pre-migration backup.

### 5.4 Fresh Installations vs Migration Scripts (`schema.sql` vs `migrations/`)

- **`database/schema.sql` (Fresh Installations):** Designed strictly for initializing a brand new database from scratch. It builds all 11 tables, all 14 foreign keys, all 13 integrity constraints, all 3 triggers, and seeds baseline entries in `schema_migrations`.
- **Migration Status Protection via `INSERT IGNORE`:** In `schema.sql`, baseline migration entries are initialized with:
  ```sql
  INSERT IGNORE INTO `schema_migrations` (`version`, `name`, `status`)
  VALUES 
      ('001', '001_initial_schema', 'applied'),
      ('002', '002_integrity_hardening', 'applied');
  ```
  `INSERT IGNORE` prevents silently overwriting an `in_progress` or `failed` migration state to `applied` if `schema.sql` is ever rerun against an existing database, while guaranteeing that original `applied_at` timestamps are preserved.
- **`database/migrations/` (Sequential Upgrades):** For existing installations, migrations must be executed sequentially (`001` then `002`), respecting pre-validation and post-validation gates.

---

## 6. Safe-by-Default Test Reset Script (`database/test_reset.sql`)

### 6.1 Safety Guarantees
- **Dedicated Target Database:** Automatically switches to `finsight_test_db`. Never defaults to `finsight_db`.
- **Permanent Database Refusal:** Explicitly checks `DATABASE()`. If `DATABASE() = 'finsight_db'`, it aborts immediately with:
  `FATAL: test_reset.sql refused to execute against permanent database finsight_db.`
- **Mandatory Confirmation Flag:** Requires caller to supply session variable:
  `SET @CONFIRM_DESTRUCTIVE_RESET = 'YES_I_AM_IN_A_TEST_ENVIRONMENT_AND_WANT_TO_TRUNCATE';`
  Without this exact flag, it aborts immediately before any table is truncated.

### 6.2 Safe Invocation Syntax

```bash
# Exact safe invocation syntax against dedicated test database:
/usr/local/mysql/bin/mysql -S /tmp/mysql_test.sock -u root -e "
    SET @CONFIRM_DESTRUCTIVE_RESET = 'YES_I_AM_IN_A_TEST_ENVIRONMENT_AND_WANT_TO_TRUNCATE';
    SOURCE database/test_reset.sql;
"
```

> [!WARNING]
> `test_reset.sql` is strictly for disposable test databases. Never execute against permanent databases or production environments.

---

## 7. Atomic Seed Execution (`database/seed.sql`)

`database/seed.sql` provides realistic demonstration data for all three personas (Student, Business Treasury, Tech/Enterprise).

### 7.1 Safety Invariants
- **Atomic Transaction:** Wrapped in `START TRANSACTION;` and `COMMIT;` with:
  ```sql
  DECLARE EXIT HANDLER FOR SQLEXCEPTION
  BEGIN
      ROLLBACK;
      RESIGNAL;
  END;
  ```
  If any insert, constraint, or post-seed check fails, the entire transaction is rolled back, leaving zero partial records.
- **Dynamic Identity Resolution:** Resolves users by email (`student.demo@finsight.local`, `business.demo@finsight.local`, `enterprise.demo@finsight.local`). Never assumes fixed IDs 1, 2, or 3.
- **Strict Non-Collision:** Aborts immediately if non-demo users share demo email addresses.
- **Idempotency:** Re-running `seed.sql` verifies existing records and skips duplicate insertions safely without throwing errors or mutating data.

---

## 8. Permanent MySQL Server Setup Instructions

> [!IMPORTANT]
> The permanent MySQL server (`/usr/local/mysql/data` on port `3306`) requires password authentication for `root@localhost`. Do not store credentials in files or scripts. Follow the steps below to connect and apply the schema securely.

### Option A: Fresh Database Installation (Recommended for New Setups)

```bash
# 1. Create database and apply the complete hardened schema
/usr/local/mysql/bin/mysql -u root -p -e "CREATE DATABASE IF NOT EXISTS finsight_db CHARACTER SET utf8mb4 COLLATE utf8mb4_unicode_ci;"
/usr/local/mysql/bin/mysql -u root -p finsight_db < database/schema.sql

# 2. (Optional) Safely load demonstration seed data (atomic & dynamically resolved)
/usr/local/mysql/bin/mysql -u root -p finsight_db < database/seed.sql

# 3. Run the read-only verification suite
/usr/local/mysql/bin/mysql -u root -p finsight_db < database/verify.sql
```

### Option B: Applying Sequential Migrations (Upgrade from Baseline 001)

```bash
# 1. Take a full pre-migration backup
/usr/local/mysql/bin/mysqldump -u root -p --routines --triggers --single-transaction finsight_db > finsight_db_pre_002_backup.sql

# 2. Apply baseline migration (if not already applied)
/usr/local/mysql/bin/mysql -u root -p finsight_db < database/migrations/001_initial_schema.sql

# 3. Apply integrity hardening migration (prevalidates all data before DDL)
/usr/local/mysql/bin/mysql -u root -p finsight_db < database/migrations/002_integrity_hardening.sql

# 4. Verify post-migration integrity
/usr/local/mysql/bin/mysql -u root -p finsight_db < database/verify.sql
```

### Option C: Using MySQL Workbench (GUI)
1. Launch **MySQL Workbench** from `/Applications/MySQLWorkbench.app`.
2. Connect to your local instance (**Port 3306**, username **root**). Enter your root password in the secure prompt.
3. Open `database/schema.sql` (**File** -> **Open SQL Script...**) and click the **Execute (Lightning Bolt)** icon.
4. (Optional) Open and execute `database/seed.sql` to populate sample data.
5. Open and execute `database/verify.sql` to inspect tables, triggers, and persona queries.

---

## 9. Running the Isolated Automated Integrity Test Suite

The automated test runner executes on an isolated, disposable MySQL 9.7.1 instance. It dynamically allocates a free port (e.g., `3307`), binds strictly to `127.0.0.1`, uses `mktemp -d` for a clean temporary datadir, guarantees that port 3306 and `/usr/local/mysql/data` are never touched, and shuts down cleanly on completion.

```bash
# Execute isolated automated test suite (72 tests)
./database/tests/run_all_integrity_tests.sh
```

### Complete Test Suite Matrix (72/72 Tests Passing)

```text
=================================================================
  GROUP 1: STRUCTURAL OWNERSHIP CONSTRAINTS (Tests 1 - 4)
=================================================================
[PASS] Test 1: User A creates holding in User B account (Blocked by composite FK)
[PASS] Test 2: User A creates transaction in User B account (Blocked by composite FK)
[PASS] Test 3: User A attaches transaction to User B holding (Blocked by composite FK)
[PASS] Test 4: User A reverses User B transaction (Blocked by composite FK & trigger)

=================================================================
  GROUP 2: TRANSACTION-TO-HOLDING ACCOUNT CONSISTENCY (Tests 5 - 6)
=================================================================
[PASS] Test 5: Transaction in Account A referencing holding in Account B (Blocked by 3-part composite FK)
[PASS] Test 6: Transaction and holding in matching account (Accepted)

=================================================================
  GROUP 3: IMMUTABLE LEDGER DIRECT MUTATION ATTEMPTS (Tests 7 - 8)
=================================================================
[PASS] Test 7: Direct UPDATE on transaction (Blocked by BEFORE UPDATE trigger)
[PASS] Test 8: Direct DELETE on transaction (Blocked by BEFORE DELETE trigger)

=================================================================
  GROUP 4: REVERSAL ACCOUNTING & VALIDATION (Tests 9 - 22)
=================================================================
[PASS] Test 9: Valid reversal insertion with exact mirror & offset (Accepted)
[PASS] Test 10: Duplicate reversal on same transaction (Blocked by unique constraint)
[PASS] Test 11: Reversal of a reversal (Blocked by anti-chaining trigger)
[PASS] Test 12: Reversal mismatched gross_amount (Blocked by trigger)
[PASS] Test 13: Reversal mismatched fee_amount (Blocked by trigger)
[PASS] Test 14: Reversal mismatched tax_amount (Blocked by trigger)
[PASS] Test 15: Reversal mismatched net_amount (Blocked by trigger)
[PASS] Test 16: Reversal identical sign net_amount (Blocked by trigger)
[PASS] Test 17: Reversal different currency (Blocked by trigger)
[PASS] Test 18: Reversal different account of same user (Blocked by trigger)
[PASS] Test 19: Reversal non-existent transaction ID (Blocked by FK and trigger)
[PASS] Test 20: Reversal transaction with NULL reversal reference (Blocked by trigger)
[PASS] Test 21: Non-reversal transaction with reversal reference (Blocked by trigger)
[PASS] Test 22: Net cash offset verification (orig.net + rev.net = 0.00)

=================================================================
  GROUP 5: TRANSACTION ACCOUNTING SIGN & NET FORMULA (Tests 23 - 38)
=================================================================
[PASS] Test 23: Valid 'buy' transaction net formula (Accepted: -5030.00)
[PASS] Test 24: Invalid 'buy' positive net_amount (Blocked by check constraint)
[PASS] Test 25: Invalid 'buy' fee deduction arithmetic (Blocked by check constraint)
[PASS] Test 26: Valid 'withdrawal' transaction net formula (Accepted: -1015.00)
[PASS] Test 27: Invalid 'withdrawal' positive net_amount (Blocked by check constraint)
[PASS] Test 28: Valid 'fee' transaction net formula (Accepted: -59.00)
[PASS] Test 29: Invalid 'fee' positive net_amount (Blocked by check constraint)
[PASS] Test 30: Valid 'deposit' transaction net formula (Accepted: 10000.00)
[PASS] Test 31: Invalid 'deposit' negative net_amount (Blocked by check constraint)
[PASS] Test 32: Valid 'sell' transaction net formula (Accepted: 4970.00)
[PASS] Test 33: Invalid 'sell' fee added instead of subtracted (Blocked by check constraint)
[PASS] Test 34: Valid 'dividend' transaction net formula (Accepted: 900.00)
[PASS] Test 35: Invalid 'dividend' omitted tax deduction (Blocked by check constraint)
[PASS] Test 36: Valid 'interest' transaction net formula (Accepted: 225.00)
[PASS] Test 37: Invalid 'interest' fee added instead of subtracted (Blocked by check constraint)
[PASS] Test 38: Negative gross_amount rejection (Blocked by check constraint)

=================================================================
  GROUP 6: NUMERIC & DECIMAL PRECISION (Tests 39 - 41)
=================================================================
[PASS] Test 39: High-precision crypto quantity preserved exactly (DECIMAL(18,6) = 0.000123)
[PASS] Test 40: High-precision unit price preserved exactly (DECIMAL(18,4) = 1234.5678)
[PASS] Test 41: NULL versus explicit zero preserved (fee_amount=0.00 distinct from quantity=NULL)

=================================================================
  GROUP 7: SEED SAFETY & NON-DEMO ISOLATION (Tests 42 - 46)
=================================================================
[PASS] Test 42: Seeding preserves pre-existing non-demo users without data association
[PASS] Test 43: Seed aborts safely when non-demo user has demo email
[PASS] Test 44: Repeated seed execution is strictly idempotent (All 11 table counts individually verified identical)
[PASS] Test 45: Demo records verified individually across all 11 tables (3, 3, 6, 15, 10, 7, 11, 9, 1, 1, 3)
[PASS] Test 46: Transaction 6 references matching account of Holding 4 (Account 4)

=================================================================
  GROUP 8: MIGRATION 002 PREVALIDATION & DDL CLEAN PATH (Tests 47 - 57)
=================================================================
[PASS] Test 47: Clean migration 001 -> 002 (Applied status, 13 constraints, 3 triggers & verified DML)
[PASS] Test 48: Migration 002 aborts on cross-user holding (Prevalidation aborted before DDL; zero DDL applied)
[PASS] Test 49: Migration 002 aborts on cross-user transaction (Prevalidation aborted before DDL; zero DDL applied)
[PASS] Test 50: Migration 002 aborts on cross-user holding in transaction (Prevalidation aborted before DDL; zero DDL applied)
[PASS] Test 51: Migration 002 aborts on holding-to-account mismatch (Prevalidation aborted before DDL; zero DDL applied)
[PASS] Test 52: Migration 002 aborts on duplicate reversals (Prevalidation aborted before DDL; zero DDL applied)
[PASS] Test 53: Migration 002 aborts on chained reversals (Prevalidation aborted before DDL; zero DDL applied)
[PASS] Test 54: Migration 002 aborts on cross-user reversals (Prevalidation aborted before DDL; zero DDL applied)
[PASS] Test 55: Migration 002 aborts on cross-account reversals (Prevalidation aborted before DDL; zero DDL applied)
[PASS] Test 56: Migration 002 aborts on reversal amount mismatch (Prevalidation aborted before DDL; zero DDL applied)
[PASS] Test 57: Migration 002 aborts on invalid accounting net formula (Prevalidation aborted before DDL; zero DDL applied)

=================================================================
  GROUP 9: CASCADING PARENT-KEY UPDATE PROTECTIONS (Tests 58 - 62)
=================================================================
[PASS] Test 58: Direct UPDATE of parent users.id (Blocked by FK RESTRICT on accounts/holdings/txns)
[PASS] Test 59: Direct UPDATE of parent financial_accounts.id (Blocked by FK RESTRICT on holdings/txns)
[PASS] Test 60: Direct UPDATE of parent portfolio_holdings.id (Blocked by FK RESTRICT on transactions)
[PASS] Test 61: Direct UPDATE of parent transactions.id (Blocked by BEFORE UPDATE trigger)
[PASS] Test 62: Historical transaction row verified 100% unchanged after failed cascade attempts

=================================================================
  GROUP 10: TEST RESET SCRIPT SAFETY BY DEFAULT (Tests 63 - 65)
=================================================================
[PASS] Test 63: test_reset.sql refuses to run without explicit confirmation variable
[PASS] Test 64: test_reset.sql refuses execution against permanent database finsight_db
[PASS] Test 65: test_reset.sql executes safely on finsight_test_db with confirmation (Users: 3 -> 0)

=================================================================
  GROUP 11: MIGRATION TRACKING & REPLAY PREVENTION (Tests 66 - 67)
=================================================================
[PASS] Test 66: Migration 002 aborts when baseline migration 001 is not marked applied
[PASS] Test 67: Migration 002 rejects replay attempt when already applied

=================================================================
  GROUP 12: ATOMIC SEED TRANSACTION ROLLBACK (Test 68)
=================================================================
[PASS] Test 68: Atomic seed rollback on SQLEXCEPTION (Zero records across all 11 tables: users=0, profiles=0, accounts=0, holdings=0, txns=0, goals=0, allocs=0, hist=0, biz=0, tech=0, prefs=0)

=================================================================
  GROUP 13: LOCALHOST-ONLY NETWORKING BINDING (Test 69)
=================================================================
[PASS] Test 69: Disposable mysqld server bound strictly to 127.0.0.1 (localhost-only)

=================================================================
  GROUP 14: POST-VALIDATION CHECK CONSTRAINT & MIGRATION STATUS PROTECTION (Tests 70 - 72)
=================================================================
[PASS] Test 70: Migration 002 post-validation rejects when chk_transactions_accounting_net is missing (status marked 'failed')
[PASS] Test 71: Rerunning schema.sql preserves existing 'in_progress' status in schema_migrations (INSERT IGNORE)
[PASS] Test 72: Rerunning schema.sql preserves existing 'failed' status in schema_migrations (INSERT IGNORE)
```

---

## 10. Backup and Disaster Recovery

### Full Backup Command
```bash
/usr/local/mysql/bin/mysqldump -u root -p \
    --routines \
    --triggers \
    --single-transaction \
    --databases finsight_db > finsight_db_backup_$(date +%Y%m%d).sql
```

### Full Restore Command
```bash
/usr/local/mysql/bin/mysql -u root -p < finsight_db_backup_YYYYMMDD.sql
```

> [!NOTE]
> `--single-transaction` guarantees consistent snapshot reads without locking tables. `--routines` and `--triggers` ensure all ledger immutability and reversal validation triggers are preserved in the backup file.
