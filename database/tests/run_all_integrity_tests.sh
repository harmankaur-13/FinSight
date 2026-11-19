#!/usr/bin/env bash
# ============================================================================
# FinSight Phase 3.0.5 Comprehensive Integrity, Safety & Migration Test Suite (72 Tests)
# Runs against an ISOLATED, DISPOSABLE MySQL 9.7.1 test instance on custom port/socket.
# Bound strictly to 127.0.0.1 (localhost-only).
# NEVER connects to or touches the permanent MySQL instance (port 3306, /usr/local/mysql/data).
# ============================================================================

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO_DIR="$(cd "${SCRIPT_DIR}/../.." && pwd)"

# Verify required binaries exist
MYSQL_BIN="/usr/local/mysql/bin/mysql"
MYSQLD_BIN="/usr/local/mysql/bin/mysqld"
MYSQLADMIN_BIN="/usr/local/mysql/bin/mysqladmin"

for bin in "${MYSQL_BIN}" "${MYSQLD_BIN}" "${MYSQLADMIN_BIN}"; do
    if [ ! -x "${bin}" ]; then
        echo "ERROR: Required MySQL binary not found: ${bin}" >&2
        exit 1
    fi
done

# Find available port starting at 3307
find_free_port() {
    local port=3307
    while lsof -i :"$port" >/dev/null 2>&1 || nc -z 127.0.0.1 "$port" >/dev/null 2>&1; do
        port=$((port + 1))
    done
    echo "$port"
}

TEST_PORT=$(find_free_port)

# Strict isolation checks
if [ "${TEST_PORT}" -eq 3306 ]; then
    echo "FATAL: Test runner assigned port 3306. Aborting to protect permanent server." >&2
    exit 1
fi

# Create dynamic temporary directory with mktemp
TEST_DIR="$(mktemp -d "${TMPDIR:-/tmp}/finsight_test_XXXXXX")"
TEST_DATA="${TEST_DIR}/data"
TEST_SOCK="${TEST_DIR}/mysql.sock"
TEST_PID_FILE="${TEST_DIR}/mysqld.pid"

if [[ "${TEST_DATA}" == *"/usr/local/mysql/data"* ]]; then
    echo "FATAL: Test data directory overlaps with permanent MySQL datadir! Aborting." >&2
    exit 1
fi

echo "================================================================="
echo "  FINSIGHT PHASE 3.0.4 COMPREHENSIVE INTEGRITY & SAFETY SUITE"
echo "  Target: Isolated Disposable Test Server"
echo "  Port  : ${TEST_PORT} (Permanent 3306 strictly isolated)"
echo "  Socket: ${TEST_SOCK}"
echo "  Dir   : ${TEST_DIR}"
echo "================================================================="

TEST_PID=""

# Safe cleanup trap
cleanup() {
    echo ""
    echo "=== Cleaning up disposable test instance ==="
    if [ -n "${TEST_PID}" ] && kill -0 "${TEST_PID}" 2>/dev/null; then
        echo "Shutting down disposable mysqld (PID ${TEST_PID})..."
        "${MYSQLADMIN_BIN}" -S "${TEST_SOCK}" -u root shutdown 2>/dev/null || kill -TERM "${TEST_PID}" 2>/dev/null || true
        wait "${TEST_PID}" 2>/dev/null || true
    fi
    if [ -d "${TEST_DIR}" ]; then
        rm -rf "${TEST_DIR}"
        echo "Cleaned up disposable directory: ${TEST_DIR}"
    fi
    echo "Disposable test instance completely removed."
}
trap cleanup EXIT INT TERM

# Initialize fresh disposable instance
mkdir -p "${TEST_DATA}"
echo "Step 1: Initializing disposable MySQL 9.7.1 data directory..."
"${MYSQLD_BIN}" --initialize-insecure --datadir="${TEST_DATA}" --basedir=/usr/local/mysql >/dev/null 2>&1

echo "Step 2: Starting disposable mysqld on port ${TEST_PORT} (bound strictly to 127.0.0.1)..."
"${MYSQLD_BIN}" --datadir="${TEST_DATA}" --port="${TEST_PORT}" --bind-address=127.0.0.1 --socket="${TEST_SOCK}" --pid-file="${TEST_PID_FILE}" --mysqlx=OFF >"${TEST_DIR}/mysqld.log" 2>&1 &
TEST_PID=$!

READY=0
for i in {1..40}; do
    if "${MYSQLADMIN_BIN}" -S "${TEST_SOCK}" -u root ping 2>/dev/null | grep -q "alive"; then
        READY=1
        break
    fi
    sleep 0.5
done

if [ "${READY}" -ne 1 ]; then
    echo "ERROR: Disposable MySQL test server failed to start within timeout!"
    cat "${TEST_DIR}/mysqld.log"
    exit 1
fi
echo "Disposable MySQL 9.7.1 test server is ready (PID ${TEST_PID})."

# Helper query runners
run_sql() {
    "${MYSQL_BIN}" -S "${TEST_SOCK}" -u root finsight_db "$@"
}

run_sql_err() {
    "${MYSQL_BIN}" -S "${TEST_SOCK}" -u root finsight_db -e "$1" 2>&1 || true
}

# Step 3: Apply hardened schema
echo "Step 3: Applying database/schema.sql..."
"${MYSQL_BIN}" -S "${TEST_SOCK}" -u root < "${REPO_DIR}/database/schema.sql"

# Step 4: Apply safe seed data
echo "Step 4: Applying database/seed.sql..."
"${MYSQL_BIN}" -S "${TEST_SOCK}" -u root < "${REPO_DIR}/database/seed.sql"

echo ""
echo "================================================================="
echo "  EXECUTING COMPREHENSIVE INTEGRITY, OWNERSHIP, LEDGER & MIGRATION TESTS"
echo "================================================================="

PASS_COUNT=0
FAIL_COUNT=0

record_result() {
    local test_num="$1"
    local test_name="$2"
    local status="$3"
    local details="$4"
    if [ "${status}" = "PASS" ]; then
        echo -e "[PASS] Test ${test_num}: ${test_name}"
        PASS_COUNT=$((PASS_COUNT + 1))
    else
        echo -e "[FAIL] Test ${test_num}: ${test_name} — ${details}"
        FAIL_COUNT=$((FAIL_COUNT + 1))
    fi
}

# Dynamically resolve demo user and account IDs
U_STU=$(run_sql -N -e "SELECT id FROM users WHERE email = 'student.demo@finsight.local';")
U_BIZ=$(run_sql -N -e "SELECT id FROM users WHERE email = 'business.demo@finsight.local';")
U_TEC=$(run_sql -N -e "SELECT id FROM users WHERE email = 'enterprise.demo@finsight.local';")

ACC_STU_DEMAT=$(run_sql -N -e "SELECT id FROM financial_accounts WHERE user_id = ${U_STU} AND account_name = 'Zerodha Student Demat';")
ACC_STU_SAVINGS=$(run_sql -N -e "SELECT id FROM financial_accounts WHERE user_id = ${U_STU} AND account_name = 'HDFC Student Savings';")
ACC_BIZ_CURRENT=$(run_sql -N -e "SELECT id FROM financial_accounts WHERE user_id = ${U_BIZ} AND account_name = 'ICICI Corporate Treasury Current';")
ACC_BIZ_TRADING=$(run_sql -N -e "SELECT id FROM financial_accounts WHERE user_id = ${U_BIZ} AND account_name = 'Kotak Institutional Trading';")

HOLD_STU_NIFTY=$(run_sql -N -e "SELECT id FROM portfolio_holdings WHERE user_id = ${U_STU} AND ticker_symbol = 'NIFTY50';")
HOLD_BIZ_INFY=$(run_sql -N -e "SELECT id FROM portfolio_holdings WHERE user_id = ${U_BIZ} AND ticker_symbol = 'INFY';")
HOLD_BIZ_BOND=$(run_sql -N -e "SELECT id FROM portfolio_holdings WHERE user_id = ${U_BIZ} AND ticker_symbol = 'ICICIBOND';")

TXN_BIZ_WITHDRAWAL=$(run_sql -N -e "SELECT id FROM transactions WHERE reference_number = 'TXN-BIZ-20261010-004';")

# ----------------------------------------------------------------------------
# GROUP 1: STRUCTURAL OWNERSHIP CONSTRAINTS (Tests 1 - 4)
# ----------------------------------------------------------------------------

# Test 1: User A creates a holding in User B's account — must fail.
OUT=$(run_sql_err "INSERT INTO portfolio_holdings (user_id, account_id, asset_name, asset_type, invested_amount, current_value) VALUES (${U_STU}, ${ACC_BIZ_CURRENT}, 'Infiltrated Asset', 'Stocks', 1000, 1000);")
if echo "${OUT}" | grep -q "1452" && echo "${OUT}" | grep -q "fk_portfolio_holdings_user_account"; then
    record_result "1" "User A creates holding in User B account (Blocked by composite FK)" "PASS" ""
else
    record_result "1" "User A creates holding in User B account" "FAIL" "${OUT}"
fi

# Test 2: User A creates a transaction in User B's account — must fail.
OUT=$(run_sql_err "INSERT INTO transactions (user_id, account_id, transaction_type, transaction_status, gross_amount, net_amount, currency, transaction_date, reference_number) VALUES (${U_STU}, ${ACC_BIZ_CURRENT}, 'withdrawal', 'completed', 5000, -5000, 'INR', NOW(), 'TXN-CROSS-ACC-1');")
if echo "${OUT}" | grep -q "1452"; then
    record_result "2" "User A creates transaction in User B account (Blocked by composite FK)" "PASS" ""
else
    record_result "2" "User A creates transaction in User B account" "FAIL" "${OUT}"
fi

# Test 3: User A attaches transaction to User B's holding — must fail.
OUT=$(run_sql_err "INSERT INTO transactions (user_id, account_id, holding_id, transaction_type, transaction_status, gross_amount, net_amount, currency, transaction_date, reference_number) VALUES (${U_STU}, ${ACC_STU_DEMAT}, ${HOLD_BIZ_INFY}, 'buy', 'completed', 1000, -1000, 'INR', NOW(), 'TXN-CROSS-HOLD-1');")
if echo "${OUT}" | grep -q "1452"; then
    record_result "3" "User A attaches transaction to User B holding (Blocked by composite FK)" "PASS" ""
else
    record_result "3" "User A attaches transaction to User B holding" "FAIL" "${OUT}"
fi

# Test 4: User A reverses User B's transaction — must fail.
OUT=$(run_sql_err "INSERT INTO transactions (user_id, account_id, transaction_type, transaction_status, gross_amount, net_amount, currency, transaction_date, reversal_of_transaction_id, reference_number) VALUES (${U_STU}, ${ACC_STU_SAVINGS}, 'reversal', 'completed', 50000, 50000, 'INR', NOW(), ${TXN_BIZ_WITHDRAWAL}, 'TXN-CROSS-REV-1');")
if echo "${OUT}" | grep -qE "1452|45000"; then
    record_result "4" "User A reverses User B transaction (Blocked by composite FK & trigger)" "PASS" ""
else
    record_result "4" "User A reverses User B transaction" "FAIL" "${OUT}"
fi

# ----------------------------------------------------------------------------
# GROUP 2: TRANSACTION-TO-HOLDING ACCOUNT CONSISTENCY (Tests 5 - 6)
# ----------------------------------------------------------------------------

# Test 5: Same user, transaction in Account 1 referencing holding in Account 2 — must fail.
OUT=$(run_sql_err "INSERT INTO transactions (user_id, account_id, holding_id, transaction_type, transaction_status, gross_amount, net_amount, currency, transaction_date, reference_number) VALUES (${U_BIZ}, ${ACC_BIZ_CURRENT}, ${HOLD_BIZ_INFY}, 'dividend', 'completed', 2000, 2000, 'INR', NOW(), 'TXN-ACC-MISMATCH-1');")
if echo "${OUT}" | grep -q "1452" && echo "${OUT}" | grep -q "fk_transactions_user_account_holding"; then
    record_result "5" "Transaction in Account A referencing holding in Account B (Blocked by 3-part composite FK)" "PASS" ""
else
    record_result "5" "Transaction in Account A referencing holding in Account B" "FAIL" "${OUT}"
fi

# Test 6: Same user, transaction in Account 1 referencing holding in Account 1 — must succeed.
OUT=$(run_sql_err "INSERT INTO transactions (user_id, account_id, holding_id, transaction_type, transaction_status, gross_amount, net_amount, currency, transaction_date, reference_number) VALUES (${U_BIZ}, ${ACC_BIZ_TRADING}, ${HOLD_BIZ_INFY}, 'dividend', 'completed', 2000, 2000, 'INR', NOW(), 'TXN-ACC-MATCH-1');")
if [ -z "${OUT}" ]; then
    record_result "6" "Transaction and holding in matching account (Accepted)" "PASS" ""
else
    record_result "6" "Transaction and holding in matching account" "FAIL" "${OUT}"
fi

# ----------------------------------------------------------------------------
# GROUP 3: IMMUTABLE LEDGER DIRECT MUTATION ATTEMPTS (Tests 7 - 8)
# ----------------------------------------------------------------------------

# Test 7: Direct updating of an existing transaction — must fail.
OUT=$(run_sql_err "UPDATE transactions SET gross_amount = 999999 WHERE reference_number = 'TXN-ACC-MATCH-1';")
if echo "${OUT}" | grep -q "45000" && echo "${OUT}" | grep -q "Transactions are immutable"; then
    record_result "7" "Direct UPDATE on transaction (Blocked by BEFORE UPDATE trigger)" "PASS" ""
else
    record_result "7" "Direct UPDATE on transaction" "FAIL" "${OUT}"
fi

# Test 8: Direct deleting of an existing transaction — must fail.
OUT=$(run_sql_err "DELETE FROM transactions WHERE reference_number = 'TXN-ACC-MATCH-1';")
if echo "${OUT}" | grep -q "45000" && echo "${OUT}" | grep -q "Transactions are immutable"; then
    record_result "8" "Direct DELETE on transaction (Blocked by BEFORE DELETE trigger)" "PASS" ""
else
    record_result "8" "Direct DELETE on transaction" "FAIL" "${OUT}"
fi

# ----------------------------------------------------------------------------
# GROUP 4: REVERSAL ACCOUNTING & VALIDATION (Tests 9 - 22)
# ----------------------------------------------------------------------------

# Create a test transaction for user 1 account 1 to reverse
run_sql -e "INSERT INTO transactions (user_id, account_id, transaction_type, transaction_status, gross_amount, fee_amount, tax_amount, net_amount, currency, transaction_date, reference_number) VALUES (${U_STU}, ${ACC_STU_DEMAT}, 'buy', 'completed', 2000.00, 20.00, 10.00, -2030.00, 'INR', NOW(), 'TXN-TEST-PARENT-REV');"
PARENT_TXN_ID=$(run_sql -N -e "SELECT id FROM transactions WHERE reference_number = 'TXN-TEST-PARENT-REV';")

# Test 9: A valid reversal — must succeed.
OUT=$(run_sql_err "INSERT INTO transactions (user_id, account_id, transaction_type, transaction_status, gross_amount, fee_amount, tax_amount, net_amount, currency, transaction_date, reversal_of_transaction_id, reference_number) VALUES (${U_STU}, ${ACC_STU_DEMAT}, 'reversal', 'completed', 2000.00, 20.00, 10.00, 2030.00, 'INR', NOW(), ${PARENT_TXN_ID}, 'TXN-VALID-REV');")
if [ -z "${OUT}" ]; then
    record_result "9" "Valid reversal insertion with exact mirror & offset (Accepted)" "PASS" ""
else
    record_result "9" "Valid reversal insertion" "FAIL" "${OUT}"
fi

# Test 10: Reversing the same transaction twice — must fail.
OUT=$(run_sql_err "INSERT INTO transactions (user_id, account_id, transaction_type, transaction_status, gross_amount, fee_amount, tax_amount, net_amount, currency, transaction_date, reversal_of_transaction_id, reference_number) VALUES (${U_STU}, ${ACC_STU_DEMAT}, 'reversal', 'completed', 2000.00, 20.00, 10.00, 2030.00, 'INR', NOW(), ${PARENT_TXN_ID}, 'TXN-DUP-REV');")
if echo "${OUT}" | grep -qE "1062|Duplicate entry"; then
    record_result "10" "Duplicate reversal on same transaction (Blocked by unique constraint)" "PASS" ""
else
    record_result "10" "Duplicate reversal on same transaction" "FAIL" "${OUT}"
fi

# Test 11: Reversal of a reversal (chaining) — must fail.
REV_ID=$(run_sql -N -e "SELECT id FROM transactions WHERE reference_number = 'TXN-VALID-REV';")
OUT=$(run_sql_err "INSERT INTO transactions (user_id, account_id, transaction_type, transaction_status, gross_amount, fee_amount, tax_amount, net_amount, currency, transaction_date, reversal_of_transaction_id, reference_number) VALUES (${U_STU}, ${ACC_STU_DEMAT}, 'reversal', 'completed', 2000.00, 20.00, 10.00, -2030.00, 'INR', NOW(), ${REV_ID}, 'TXN-CHAIN-REV');")
if echo "${OUT}" | grep -q "45000" && echo "${OUT}" | grep -q "Cannot reverse a transaction that is already a reversal"; then
    record_result "11" "Reversal of a reversal (Blocked by anti-chaining trigger)" "PASS" ""
else
    record_result "11" "Reversal of a reversal" "FAIL" "${OUT}"
fi

# Create a fresh parent transaction for subsequent negative tests
run_sql -e "INSERT INTO transactions (user_id, account_id, transaction_type, transaction_status, gross_amount, fee_amount, tax_amount, net_amount, currency, transaction_date, reference_number) VALUES (${U_STU}, ${ACC_STU_DEMAT}, 'buy', 'completed', 1000.00, 10.00, 5.00, -1015.00, 'INR', NOW(), 'TXN-TEST-PARENT-2');"
PARENT_TXN_ID2=$(run_sql -N -e "SELECT id FROM transactions WHERE reference_number = 'TXN-TEST-PARENT-2';")

# Test 12: Reversal with mismatched gross amount — must fail.
OUT=$(run_sql_err "INSERT INTO transactions (user_id, account_id, transaction_type, transaction_status, gross_amount, fee_amount, tax_amount, net_amount, currency, transaction_date, reversal_of_transaction_id, reference_number) VALUES (${U_STU}, ${ACC_STU_DEMAT}, 'reversal', 'completed', 999.00, 10.00, 5.00, 1015.00, 'INR', NOW(), ${PARENT_TXN_ID2}, 'TXN-REV-FAIL-GROSS');")
if echo "${OUT}" | grep -q "45000" && echo "${OUT}" | grep -q "gross_amount must mirror"; then
    record_result "12" "Reversal mismatched gross_amount (Blocked by trigger)" "PASS" ""
else
    record_result "12" "Reversal mismatched gross_amount" "FAIL" "${OUT}"
fi

# Test 13: Reversal with mismatched fee amount — must fail.
OUT=$(run_sql_err "INSERT INTO transactions (user_id, account_id, transaction_type, transaction_status, gross_amount, fee_amount, tax_amount, net_amount, currency, transaction_date, reversal_of_transaction_id, reference_number) VALUES (${U_STU}, ${ACC_STU_DEMAT}, 'reversal', 'completed', 1000.00, 99.00, 5.00, 1015.00, 'INR', NOW(), ${PARENT_TXN_ID2}, 'TXN-REV-FAIL-FEE');")
if echo "${OUT}" | grep -q "45000" && echo "${OUT}" | grep -q "fee_amount must mirror"; then
    record_result "13" "Reversal mismatched fee_amount (Blocked by trigger)" "PASS" ""
else
    record_result "13" "Reversal mismatched fee_amount" "FAIL" "${OUT}"
fi

# Test 14: Reversal with mismatched tax amount — must fail.
OUT=$(run_sql_err "INSERT INTO transactions (user_id, account_id, transaction_type, transaction_status, gross_amount, fee_amount, tax_amount, net_amount, currency, transaction_date, reversal_of_transaction_id, reference_number) VALUES (${U_STU}, ${ACC_STU_DEMAT}, 'reversal', 'completed', 1000.00, 10.00, 99.00, 1015.00, 'INR', NOW(), ${PARENT_TXN_ID2}, 'TXN-REV-FAIL-TAX');")
if echo "${OUT}" | grep -q "45000" && echo "${OUT}" | grep -q "tax_amount must mirror"; then
    record_result "14" "Reversal mismatched tax_amount (Blocked by trigger)" "PASS" ""
else
    record_result "14" "Reversal mismatched tax_amount" "FAIL" "${OUT}"
fi

# Test 15: Reversal with mismatched net amount — must fail.
OUT=$(run_sql_err "INSERT INTO transactions (user_id, account_id, transaction_type, transaction_status, gross_amount, fee_amount, tax_amount, net_amount, currency, transaction_date, reversal_of_transaction_id, reference_number) VALUES (${U_STU}, ${ACC_STU_DEMAT}, 'reversal', 'completed', 1000.00, 10.00, 5.00, 999.00, 'INR', NOW(), ${PARENT_TXN_ID2}, 'TXN-REV-FAIL-NET');")
if echo "${OUT}" | grep -q "45000" && echo "${OUT}" | grep -q "net_amount must be the exact negative"; then
    record_result "15" "Reversal mismatched net_amount (Blocked by trigger)" "PASS" ""
else
    record_result "15" "Reversal mismatched net_amount" "FAIL" "${OUT}"
fi

# Test 16: Reversal with same sign net amount (+ instead of exact negative) — must fail.
OUT=$(run_sql_err "INSERT INTO transactions (user_id, account_id, transaction_type, transaction_status, gross_amount, fee_amount, tax_amount, net_amount, currency, transaction_date, reversal_of_transaction_id, reference_number) VALUES (${U_STU}, ${ACC_STU_DEMAT}, 'reversal', 'completed', 1000.00, 10.00, 5.00, -1015.00, 'INR', NOW(), ${PARENT_TXN_ID2}, 'TXN-REV-FAIL-SIGN');")
if echo "${OUT}" | grep -q "45000" && echo "${OUT}" | grep -q "net_amount must be the exact negative"; then
    record_result "16" "Reversal identical sign net_amount (Blocked by trigger)" "PASS" ""
else
    record_result "16" "Reversal identical sign net_amount" "FAIL" "${OUT}"
fi

# Test 17: Reversal with different currency — must fail.
OUT=$(run_sql_err "INSERT INTO transactions (user_id, account_id, transaction_type, transaction_status, gross_amount, fee_amount, tax_amount, net_amount, currency, transaction_date, reversal_of_transaction_id, reference_number) VALUES (${U_STU}, ${ACC_STU_DEMAT}, 'reversal', 'completed', 1000.00, 10.00, 5.00, 1015.00, 'USD', NOW(), ${PARENT_TXN_ID2}, 'TXN-REV-FAIL-CURR');")
if echo "${OUT}" | grep -q "45000" && echo "${OUT}" | grep -q "currency must match"; then
    record_result "17" "Reversal different currency (Blocked by trigger)" "PASS" ""
else
    record_result "17" "Reversal different currency" "FAIL" "${OUT}"
fi

# Test 18: Reversal in a different account of the same user — must fail.
OUT=$(run_sql_err "INSERT INTO transactions (user_id, account_id, transaction_type, transaction_status, gross_amount, fee_amount, tax_amount, net_amount, currency, transaction_date, reversal_of_transaction_id, reference_number) VALUES (${U_STU}, ${ACC_STU_SAVINGS}, 'reversal', 'completed', 1000.00, 10.00, 5.00, 1015.00, 'INR', NOW(), ${PARENT_TXN_ID2}, 'TXN-REV-FAIL-ACC');")
if echo "${OUT}" | grep -q "45000" && echo "${OUT}" | grep -q "same financial account"; then
    record_result "18" "Reversal different account of same user (Blocked by trigger)" "PASS" ""
else
    record_result "18" "Reversal different account of same user" "FAIL" "${OUT}"
fi

# Test 19: Reversal referencing non-existent transaction — must fail.
OUT=$(run_sql_err "INSERT INTO transactions (user_id, account_id, transaction_type, transaction_status, gross_amount, fee_amount, tax_amount, net_amount, currency, transaction_date, reversal_of_transaction_id, reference_number) VALUES (${U_STU}, ${ACC_STU_DEMAT}, 'reversal', 'completed', 1000.00, 10.00, 5.00, 1015.00, 'INR', NOW(), 9999999, 'TXN-REV-FAIL-NONEXIST');")
if echo "${OUT}" | grep -qE "1452|45000"; then
    record_result "19" "Reversal non-existent transaction ID (Blocked by FK and trigger)" "PASS" ""
else
    record_result "19" "Reversal non-existent transaction ID" "FAIL" "${OUT}"
fi

# Test 20: Transaction of type reversal with reversal_of_transaction_id NULL — must fail.
OUT=$(run_sql_err "INSERT INTO transactions (user_id, account_id, transaction_type, transaction_status, gross_amount, fee_amount, tax_amount, net_amount, currency, transaction_date, reversal_of_transaction_id, reference_number) VALUES (${U_STU}, ${ACC_STU_DEMAT}, 'reversal', 'completed', 1000.00, 10.00, 5.00, 1015.00, 'INR', NOW(), NULL, 'TXN-REV-FAIL-NULL-REF');")
if echo "${OUT}" | grep -q "45000" && echo "${OUT}" | grep -q "Reversal transaction must specify reversal_of_transaction_id"; then
    record_result "20" "Reversal transaction with NULL reversal reference (Blocked by trigger)" "PASS" ""
else
    record_result "20" "Reversal transaction with NULL reversal reference" "FAIL" "${OUT}"
fi

# Test 21: Non-reversal transaction specifying reversal_of_transaction_id — must fail.
OUT=$(run_sql_err "INSERT INTO transactions (user_id, account_id, transaction_type, transaction_status, gross_amount, fee_amount, tax_amount, net_amount, currency, transaction_date, reversal_of_transaction_id, reference_number) VALUES (${U_STU}, ${ACC_STU_DEMAT}, 'buy', 'completed', 1000.00, 10.00, 5.00, -1015.00, 'INR', NOW(), ${PARENT_TXN_ID2}, 'TXN-NONREV-WITH-REF');")
if echo "${OUT}" | grep -q "45000" && echo "${OUT}" | grep -q "reversal_of_transaction_id can only be specified for transactions of type reversal"; then
    record_result "21" "Non-reversal transaction with reversal reference (Blocked by trigger)" "PASS" ""
else
    record_result "21" "Non-reversal transaction with reversal reference" "FAIL" "${OUT}"
fi

# Test 22: Net cash offset verification on reversed transactions
OFFSET_CHECK=$(run_sql -N -e "
    SELECT (orig.net_amount + rev.net_amount)
    FROM transactions orig
    JOIN transactions rev ON rev.reversal_of_transaction_id = orig.id
    WHERE orig.reference_number = 'TXN-TEST-PARENT-REV';
")
if [ "${OFFSET_CHECK}" = "0.00" ]; then
    record_result "22" "Net cash offset verification (orig.net + rev.net = 0.00)" "PASS" ""
else
    record_result "22" "Net cash offset verification" "FAIL" "Offset: ${OFFSET_CHECK}"
fi

# ----------------------------------------------------------------------------
# GROUP 5: ACCOUNTING NET INVARIANTS & FORMULAS (Tests 23 - 38)
# ----------------------------------------------------------------------------

# Test 23: Valid 'buy': net_amount = -(gross + fee + tax) — must succeed.
OUT=$(run_sql_err "INSERT INTO transactions (user_id, account_id, transaction_type, transaction_status, gross_amount, fee_amount, tax_amount, net_amount, currency, transaction_date, reference_number) VALUES (${U_STU}, ${ACC_STU_DEMAT}, 'buy', 'completed', 5000.00, 20.00, 10.00, -5030.00, 'INR', NOW(), 'TXN-BUY-VALID');")
if [ -z "${OUT}" ]; then
    record_result "23" "Valid 'buy' transaction net formula (Accepted: -5030.00)" "PASS" ""
else
    record_result "23" "Valid 'buy' transaction net formula" "FAIL" "${OUT}"
fi

# Test 24: Invalid 'buy': positive net_amount — must fail.
OUT=$(run_sql_err "INSERT INTO transactions (user_id, account_id, transaction_type, transaction_status, gross_amount, fee_amount, tax_amount, net_amount, currency, transaction_date, reference_number) VALUES (${U_STU}, ${ACC_STU_DEMAT}, 'buy', 'completed', 5000.00, 20.00, 10.00, 5030.00, 'INR', NOW(), 'TXN-BUY-POS-FAIL');")
if echo "${OUT}" | grep -q "3819"; then
    record_result "24" "Invalid 'buy' positive net_amount (Blocked by check constraint)" "PASS" ""
else
    record_result "24" "Invalid 'buy' positive net_amount" "FAIL" "${OUT}"
fi

# Test 25: Invalid 'buy': fees subtracted instead of added to outflow — must fail.
OUT=$(run_sql_err "INSERT INTO transactions (user_id, account_id, transaction_type, transaction_status, gross_amount, fee_amount, tax_amount, net_amount, currency, transaction_date, reference_number) VALUES (${U_STU}, ${ACC_STU_DEMAT}, 'buy', 'completed', 5000.00, 20.00, 10.00, -4970.00, 'INR', NOW(), 'TXN-BUY-ARITH-FAIL');")
if echo "${OUT}" | grep -q "3819"; then
    record_result "25" "Invalid 'buy' fee deduction arithmetic (Blocked by check constraint)" "PASS" ""
else
    record_result "25" "Invalid 'buy' fee deduction arithmetic" "FAIL" "${OUT}"
fi

# Test 26: Valid 'withdrawal': net_amount = -(gross + fee + tax) — must succeed.
OUT=$(run_sql_err "INSERT INTO transactions (user_id, account_id, transaction_type, transaction_status, gross_amount, fee_amount, tax_amount, net_amount, currency, transaction_date, reference_number) VALUES (${U_STU}, ${ACC_STU_SAVINGS}, 'withdrawal', 'completed', 1000.00, 15.00, 0.00, -1015.00, 'INR', NOW(), 'TXN-WDL-VALID');")
if [ -z "${OUT}" ]; then
    record_result "26" "Valid 'withdrawal' transaction net formula (Accepted: -1015.00)" "PASS" ""
else
    record_result "26" "Valid 'withdrawal' transaction net formula" "FAIL" "${OUT}"
fi

# Test 27: Invalid 'withdrawal': positive net_amount — must fail.
OUT=$(run_sql_err "INSERT INTO transactions (user_id, account_id, transaction_type, transaction_status, gross_amount, fee_amount, tax_amount, net_amount, currency, transaction_date, reference_number) VALUES (${U_STU}, ${ACC_STU_SAVINGS}, 'withdrawal', 'completed', 1000.00, 15.00, 0.00, 1000.00, 'INR', NOW(), 'TXN-WDL-POS-FAIL');")
if echo "${OUT}" | grep -q "3819"; then
    record_result "27" "Invalid 'withdrawal' positive net_amount (Blocked by check constraint)" "PASS" ""
else
    record_result "27" "Invalid 'withdrawal' positive net_amount" "FAIL" "${OUT}"
fi

# Test 28: Valid 'fee': net_amount = -(gross + fee + tax) — must succeed.
OUT=$(run_sql_err "INSERT INTO transactions (user_id, account_id, transaction_type, transaction_status, gross_amount, fee_amount, tax_amount, net_amount, currency, transaction_date, reference_number) VALUES (${U_STU}, ${ACC_STU_DEMAT}, 'fee', 'completed', 50.00, 0.00, 9.00, -59.00, 'INR', NOW(), 'TXN-FEE-VALID');")
if [ -z "${OUT}" ]; then
    record_result "28" "Valid 'fee' transaction net formula (Accepted: -59.00)" "PASS" ""
else
    record_result "28" "Valid 'fee' transaction net formula" "FAIL" "${OUT}"
fi

# Test 29: Invalid 'fee': positive net_amount — must fail.
OUT=$(run_sql_err "INSERT INTO transactions (user_id, account_id, transaction_type, transaction_status, gross_amount, fee_amount, tax_amount, net_amount, currency, transaction_date, reference_number) VALUES (${U_STU}, ${ACC_STU_DEMAT}, 'fee', 'completed', 50.00, 0.00, 9.00, 50.00, 'INR', NOW(), 'TXN-FEE-POS-FAIL');")
if echo "${OUT}" | grep -q "3819"; then
    record_result "29" "Invalid 'fee' positive net_amount (Blocked by check constraint)" "PASS" ""
else
    record_result "29" "Invalid 'fee' positive net_amount" "FAIL" "${OUT}"
fi

# Test 30: Valid 'deposit': net_amount = (gross - fee - tax) — must succeed.
OUT=$(run_sql_err "INSERT INTO transactions (user_id, account_id, transaction_type, transaction_status, gross_amount, fee_amount, tax_amount, net_amount, currency, transaction_date, reference_number) VALUES (${U_STU}, ${ACC_STU_SAVINGS}, 'deposit', 'completed', 10000.00, 0.00, 0.00, 10000.00, 'INR', NOW(), 'TXN-DEP-VALID');")
if [ -z "${OUT}" ]; then
    record_result "30" "Valid 'deposit' transaction net formula (Accepted: 10000.00)" "PASS" ""
else
    record_result "30" "Valid 'deposit' transaction net formula" "FAIL" "${OUT}"
fi

# Test 31: Invalid 'deposit': negative net_amount — must fail.
OUT=$(run_sql_err "INSERT INTO transactions (user_id, account_id, transaction_type, transaction_status, gross_amount, fee_amount, tax_amount, net_amount, currency, transaction_date, reference_number) VALUES (${U_STU}, ${ACC_STU_SAVINGS}, 'deposit', 'completed', 10000.00, 0.00, 0.00, -10000.00, 'INR', NOW(), 'TXN-DEP-NEG-FAIL');")
if echo "${OUT}" | grep -q "3819"; then
    record_result "31" "Invalid 'deposit' negative net_amount (Blocked by check constraint)" "PASS" ""
else
    record_result "31" "Invalid 'deposit' negative net_amount" "FAIL" "${OUT}"
fi

# Test 32: Valid 'sell': net_amount = (gross - fee - tax) — must succeed.
OUT=$(run_sql_err "INSERT INTO transactions (user_id, account_id, transaction_type, transaction_status, gross_amount, fee_amount, tax_amount, net_amount, currency, transaction_date, reference_number) VALUES (${U_STU}, ${ACC_STU_DEMAT}, 'sell', 'completed', 5000.00, 20.00, 10.00, 4970.00, 'INR', NOW(), 'TXN-SELL-VALID');")
if [ -z "${OUT}" ]; then
    record_result "32" "Valid 'sell' transaction net formula (Accepted: 4970.00)" "PASS" ""
else
    record_result "32" "Valid 'sell' transaction net formula" "FAIL" "${OUT}"
fi

# Test 33: Invalid 'sell': fees added instead of deducted — must fail.
OUT=$(run_sql_err "INSERT INTO transactions (user_id, account_id, transaction_type, transaction_status, gross_amount, fee_amount, tax_amount, net_amount, currency, transaction_date, reference_number) VALUES (${U_STU}, ${ACC_STU_DEMAT}, 'sell', 'completed', 5000.00, 20.00, 10.00, 5030.00, 'INR', NOW(), 'TXN-SELL-ARITH-FAIL');")
if echo "${OUT}" | grep -q "3819"; then
    record_result "33" "Invalid 'sell' fee added instead of subtracted (Blocked by check constraint)" "PASS" ""
else
    record_result "33" "Invalid 'sell' fee added instead of subtracted" "FAIL" "${OUT}"
fi

# Test 34: Valid 'dividend': net_amount = (gross - fee - tax) — must succeed.
OUT=$(run_sql_err "INSERT INTO transactions (user_id, account_id, transaction_type, transaction_status, gross_amount, fee_amount, tax_amount, net_amount, currency, transaction_date, reference_number) VALUES (${U_STU}, ${ACC_STU_DEMAT}, 'dividend', 'completed', 1000.00, 0.00, 100.00, 900.00, 'INR', NOW(), 'TXN-DIV-VALID');")
if [ -z "${OUT}" ]; then
    record_result "34" "Valid 'dividend' transaction net formula (Accepted: 900.00)" "PASS" ""
else
    record_result "34" "Valid 'dividend' transaction net formula" "FAIL" "${OUT}"
fi

# Test 35: Invalid 'dividend': omitted tax deduction — must fail.
OUT=$(run_sql_err "INSERT INTO transactions (user_id, account_id, transaction_type, transaction_status, gross_amount, fee_amount, tax_amount, net_amount, currency, transaction_date, reference_number) VALUES (${U_STU}, ${ACC_STU_DEMAT}, 'dividend', 'completed', 1000.00, 0.00, 100.00, 1000.00, 'INR', NOW(), 'TXN-DIV-OMIT-TAX');")
if echo "${OUT}" | grep -q "3819"; then
    record_result "35" "Invalid 'dividend' omitted tax deduction (Blocked by check constraint)" "PASS" ""
else
    record_result "35" "Invalid 'dividend' omitted tax deduction" "FAIL" "${OUT}"
fi

# Test 36: Valid 'interest': net_amount = (gross - fee - tax) — must succeed.
OUT=$(run_sql_err "INSERT INTO transactions (user_id, account_id, transaction_type, transaction_status, gross_amount, fee_amount, tax_amount, net_amount, currency, transaction_date, reference_number) VALUES (${U_STU}, ${ACC_STU_SAVINGS}, 'interest', 'completed', 250.00, 0.00, 25.00, 225.00, 'INR', NOW(), 'TXN-INT-VALID');")
if [ -z "${OUT}" ]; then
    record_result "36" "Valid 'interest' transaction net formula (Accepted: 225.00)" "PASS" ""
else
    record_result "36" "Valid 'interest' transaction net formula" "FAIL" "${OUT}"
fi

# Test 37: Invalid 'interest': fee added instead of subtracted — must fail.
OUT=$(run_sql_err "INSERT INTO transactions (user_id, account_id, transaction_type, transaction_status, gross_amount, fee_amount, tax_amount, net_amount, currency, transaction_date, reference_number) VALUES (${U_STU}, ${ACC_STU_SAVINGS}, 'interest', 'completed', 250.00, 10.00, 0.00, 260.00, 'INR', NOW(), 'TXN-INT-ARITH-FAIL');")
if echo "${OUT}" | grep -q "3819"; then
    record_result "37" "Invalid 'interest' fee added instead of subtracted (Blocked by check constraint)" "PASS" ""
else
    record_result "37" "Invalid 'interest' fee added instead of subtracted" "FAIL" "${OUT}"
fi

# Test 38: Negative gross, fee, or tax amount — must fail.
OUT=$(run_sql_err "INSERT INTO transactions (user_id, account_id, transaction_type, transaction_status, gross_amount, fee_amount, tax_amount, net_amount, currency, transaction_date, reference_number) VALUES (${U_STU}, ${ACC_STU_SAVINGS}, 'deposit', 'completed', -500.00, 0.00, 0.00, -500.00, 'INR', NOW(), 'TXN-NEG-GROSS');")
if echo "${OUT}" | grep -q "3819"; then
    record_result "38" "Negative gross_amount rejection (Blocked by check constraint)" "PASS" ""
else
    record_result "38" "Negative gross_amount rejection" "FAIL" "${OUT}"
fi

# ----------------------------------------------------------------------------
# GROUP 6: NUMERIC & DECIMAL PRECISION (Tests 39 - 41)
# ----------------------------------------------------------------------------

# Test 39: Exact decimal representation of high-precision crypto quantity (DECIMAL(18,6))
run_sql -e "INSERT INTO portfolio_holdings (user_id, account_id, asset_name, ticker_symbol, asset_type, valuation_method, quantity, purchase_price, current_price, invested_amount, current_value) VALUES (${U_STU}, ${ACC_STU_DEMAT}, 'Precision Test BTC', 'BTC-P', 'Crypto', 'quantity_price', 0.000123, 5000000.0000, 6000000.0000, 615.00, 738.00);"
FETCH_QTY=$(run_sql -N -e "SELECT quantity FROM portfolio_holdings WHERE user_id = ${U_STU} AND ticker_symbol = 'BTC-P';")
if [ "${FETCH_QTY}" = "0.000123" ]; then
    record_result "39" "High-precision crypto quantity preserved exactly (DECIMAL(18,6) = 0.000123)" "PASS" ""
else
    record_result "39" "High-precision crypto quantity test" "FAIL" "Got: ${FETCH_QTY}"
fi

# Test 40: Exact decimal representation of unit price (DECIMAL(18,4))
run_sql -e "INSERT INTO portfolio_holdings (user_id, account_id, asset_name, ticker_symbol, asset_type, valuation_method, quantity, purchase_price, current_price, invested_amount, current_value) VALUES (${U_STU}, ${ACC_STU_DEMAT}, 'Precision Test Stock', 'PTS', 'Stocks', 'quantity_price', 10.000000, 1234.5678, 1234.5678, 12345.68, 12345.68);"
FETCH_PRC=$(run_sql -N -e "SELECT purchase_price FROM portfolio_holdings WHERE user_id = ${U_STU} AND ticker_symbol = 'PTS';")
if [ "${FETCH_PRC}" = "1234.5678" ]; then
    record_result "40" "High-precision unit price preserved exactly (DECIMAL(18,4) = 1234.5678)" "PASS" ""
else
    record_result "40" "High-precision unit price test" "FAIL" "Got: ${FETCH_PRC}"
fi

# Test 41: NULL versus explicit zero behavior
NZ_OUT=$(run_sql -N -e "SELECT fee_amount, quantity FROM transactions WHERE reference_number = 'TXN-STU-20260902-001';")
if echo "${NZ_OUT}" | grep -q "0.00" && echo "${NZ_OUT}" | grep -q "NULL"; then
    record_result "41" "NULL versus explicit zero preserved (fee_amount=0.00 distinct from quantity=NULL)" "PASS" ""
else
    record_result "41" "NULL versus explicit zero verification" "FAIL" "${NZ_OUT}"
fi

# ----------------------------------------------------------------------------
# GROUP 7: SEED SAFETY & NON-DEMO ISOLATION (Tests 42 - 46)
# ----------------------------------------------------------------------------

# Test 42: Seeding preserves pre-existing non-demo user
run_sql -e "INSERT INTO users (id, email, password_hash, name, user_type, is_demo, needs_onboarding) VALUES (500, 'real.investor@example.com', 'hash', 'Real Person', 'student', FALSE, FALSE);"
run_sql -e "INSERT INTO financial_accounts (id, user_id, account_name, account_type) VALUES (500, 500, 'Real Person Bank', 'bank');"
"${MYSQL_BIN}" -S "${TEST_SOCK}" -u root < "${REPO_DIR}/database/seed.sql" >/dev/null 2>&1
REAL_USER_COUNT=$(run_sql -N -e "SELECT COUNT(*) FROM users WHERE id = 500 AND email = 'real.investor@example.com' AND is_demo = FALSE;")
REAL_USER_TXNS=$(run_sql -N -e "SELECT COUNT(*) FROM transactions WHERE user_id = 500;")
if [ "${REAL_USER_COUNT}" = "1" ] && [ "${REAL_USER_TXNS}" = "0" ]; then
    record_result "42" "Seeding preserves pre-existing non-demo users without data association" "PASS" ""
else
    record_result "42" "Non-demo user isolation test" "FAIL" "Count: ${REAL_USER_COUNT}, Txns: ${REAL_USER_TXNS}"
fi

# Test 43: Seeding aborts cleanly if real/non-demo user has a reserved demo email
"${MYSQL_BIN}" -S "${TEST_SOCK}" -u root -e "CREATE DATABASE IF NOT EXISTS finsight_conflict_test;"
sed 's/`finsight_db`/`finsight_conflict_test`/g; s/finsight_db/finsight_conflict_test/g' "${REPO_DIR}/database/schema.sql" | "${MYSQL_BIN}" -S "${TEST_SOCK}" -u root finsight_conflict_test
"${MYSQL_BIN}" -S "${TEST_SOCK}" -u root finsight_conflict_test -e "INSERT INTO users (email, password_hash, name, user_type, is_demo) VALUES ('student.demo@finsight.local', 'hash', 'Imposter', 'student', FALSE);"
SEED_COLLISION_OUT=$(sed 's/`finsight_db`/`finsight_conflict_test`/g; s/finsight_db/finsight_conflict_test/g' "${REPO_DIR}/database/seed.sql" | "${MYSQL_BIN}" -S "${TEST_SOCK}" -u root finsight_conflict_test 2>&1 || true)
if echo "${SEED_COLLISION_OUT}" | grep -q "45000" && echo "${SEED_COLLISION_OUT}" | grep -q "Seed aborted"; then
    record_result "43" "Seed aborts safely when non-demo user has demo email" "PASS" ""
else
    record_result "43" "Seed collision abort test" "FAIL" "${SEED_COLLISION_OUT}"
fi
"${MYSQL_BIN}" -S "${TEST_SOCK}" -u root -e "DROP DATABASE finsight_conflict_test;"

# Test 44: Re-running seed.sql is strictly idempotent across ALL 11 tables individually
TABLES=("users" "user_profiles" "financial_accounts" "portfolio_holdings" "transactions" "financial_goals" "target_allocations" "portfolio_value_history" "business_financial_details" "technology_expenditure" "user_preferences")
COUNTS_BEFORE=()
for tbl in "${TABLES[@]}"; do
    COUNTS_BEFORE+=($(run_sql -N -e "SELECT COUNT(*) FROM \`${tbl}\`;"))
done

"${MYSQL_BIN}" -S "${TEST_SOCK}" -u root < "${REPO_DIR}/database/seed.sql" >/dev/null 2>&1

COUNTS_AFTER=()
IDEMPOTENT=1
MISMATCH_DETAILS=""
for i in "${!TABLES[@]}"; do
    c_after=$(run_sql -N -e "SELECT COUNT(*) FROM \`${TABLES[$i]}\`;")
    COUNTS_AFTER+=("${c_after}")
    if [ "${COUNTS_BEFORE[$i]}" != "${c_after}" ]; then
        IDEMPOTENT=0
        MISMATCH_DETAILS+="${TABLES[$i]}: before ${COUNTS_BEFORE[$i]}, after ${c_after}; "
    fi
done

if [ "${IDEMPOTENT}" -eq 1 ]; then
    record_result "44" "Repeated seed execution is strictly idempotent (All 11 table counts individually verified identical)" "PASS" ""
else
    record_result "44" "Seed idempotency test" "FAIL" "${MISMATCH_DETAILS}"
fi

# Test 45: Post-seed verification verifies all 11 tables populated with expected demo rows (exact individual parse)
DEMO_TABLE_COUNTS=$(run_sql -N -e "
SELECT 
    (SELECT COUNT(*) FROM users WHERE is_demo = TRUE),
    (SELECT COUNT(*) FROM user_profiles WHERE user_id IN (${U_STU}, ${U_BIZ}, ${U_TEC})),
    (SELECT COUNT(*) FROM financial_accounts WHERE user_id IN (${U_STU}, ${U_BIZ}, ${U_TEC})),
    (SELECT COUNT(*) FROM portfolio_holdings WHERE user_id IN (${U_STU}, ${U_BIZ}, ${U_TEC}) AND ticker_symbol NOT LIKE 'BTC-P' AND ticker_symbol NOT LIKE 'PTS'),
    (SELECT COUNT(*) FROM transactions WHERE user_id IN (${U_STU}, ${U_BIZ}, ${U_TEC}) AND reference_number LIKE 'TXN-%' AND reference_number NOT LIKE '%TEST%' AND reference_number NOT LIKE '%VALID%' AND reference_number NOT LIKE '%MATCH%'),
    (SELECT COUNT(*) FROM financial_goals WHERE user_id IN (${U_STU}, ${U_BIZ}, ${U_TEC})),
    (SELECT COUNT(*) FROM target_allocations WHERE user_id IN (${U_STU}, ${U_BIZ}, ${U_TEC})),
    (SELECT COUNT(*) FROM portfolio_value_history WHERE user_id IN (${U_STU}, ${U_BIZ}, ${U_TEC})),
    (SELECT COUNT(*) FROM business_financial_details WHERE user_id = ${U_BIZ}),
    (SELECT COUNT(*) FROM technology_expenditure WHERE user_id = ${U_TEC}),
    (SELECT COUNT(*) FROM user_preferences WHERE user_id IN (${U_STU}, ${U_BIZ}, ${U_TEC}));
")

read -r C_USERS C_PROFILES C_ACCOUNTS C_HOLDINGS C_TXNS C_GOALS C_ALLOCS C_HIST C_BIZ C_TECH C_PREF <<< "${DEMO_TABLE_COUNTS}"
if [ "${C_USERS}" -eq 3 ] && [ "${C_PROFILES}" -eq 3 ] && [ "${C_ACCOUNTS}" -eq 6 ] && \
   [ "${C_HOLDINGS}" -eq 15 ] && [ "${C_TXNS}" -eq 10 ] && [ "${C_GOALS}" -eq 7 ] && \
   [ "${C_ALLOCS}" -eq 11 ] && [ "${C_HIST}" -eq 9 ] && [ "${C_BIZ}" -eq 1 ] && \
   [ "${C_TECH}" -eq 1 ] && [ "${C_PREF}" -eq 3 ]; then
    record_result "45" "Demo records verified individually across all 11 tables (3, 3, 6, 15, 10, 7, 11, 9, 1, 1, 3)" "PASS" ""
else
    record_result "45" "Demo table counts verification" "FAIL" "Got: users=${C_USERS}, profiles=${C_PROFILES}, accounts=${C_ACCOUNTS}, holdings=${C_HOLDINGS}, txns=${C_TXNS}, goals=${C_GOALS}, allocs=${C_ALLOCS}, hist=${C_HIST}, biz=${C_BIZ}, tech=${C_TECH}, pref=${C_PREF}"
fi

# Test 46: Transaction 6 references holding 4's account (Account consistency in seed data)
TXN6_ACC=$(run_sql -N -e "SELECT account_id FROM transactions WHERE reference_number = 'TXN-BIZ-20261001-003';")
HOLD4_ACC=$(run_sql -N -e "SELECT account_id FROM portfolio_holdings WHERE user_id = ${U_BIZ} AND ticker_symbol = 'INFY';")
if [ "${TXN6_ACC}" = "${HOLD4_ACC}" ] && [ -n "${TXN6_ACC}" ]; then
    record_result "46" "Transaction 6 references matching account of Holding 4 (Account ${TXN6_ACC})" "PASS" ""
else
    record_result "46" "Transaction 6 account consistency" "FAIL" "Txn6: ${TXN6_ACC}, Hold4: ${HOLD4_ACC}"
fi

# ----------------------------------------------------------------------------
# GROUP 8: MIGRATION 002 PREVALIDATION & DDL CLEAN PATH (Tests 47 - 57)
# ----------------------------------------------------------------------------

# Helper function to test migration failure on a dirty database
# Asserts: 1) Signals expected error; 2) Zero DDL applied; 3) Migration not recorded as applied
test_migration_failure() {
    local test_num="$1"
    local test_name="$2"
    local dirty_sql="$3"
    local expected_error="$4"

    "${MYSQL_BIN}" -S "${TEST_SOCK}" -u root -e "CREATE DATABASE IF NOT EXISTS finsight_mig_temp;"
    "${MYSQL_BIN}" -S "${TEST_SOCK}" -u root finsight_mig_temp < "${REPO_DIR}/database/migrations/001_initial_schema.sql"
    if [ -n "${dirty_sql}" ]; then
        "${MYSQL_BIN}" -S "${TEST_SOCK}" -u root finsight_mig_temp -e "${dirty_sql}"
    fi

    # Record schema state before migration attempt
    local uq_count_before
    uq_count_before=$("${MYSQL_BIN}" -S "${TEST_SOCK}" -u root finsight_mig_temp -N -e "
        SELECT COUNT(*) FROM information_schema.table_constraints
        WHERE table_schema = 'finsight_mig_temp' AND constraint_name = 'uq_financial_accounts_user_id';
    ")

    local out
    out=$("${MYSQL_BIN}" -S "${TEST_SOCK}" -u root finsight_mig_temp < "${REPO_DIR}/database/migrations/002_integrity_hardening.sql" 2>&1 || true)
    
    # Record schema state after migration attempt
    local uq_count_after mig_002_applied
    uq_count_after=$("${MYSQL_BIN}" -S "${TEST_SOCK}" -u root finsight_mig_temp -N -e "
        SELECT COUNT(*) FROM information_schema.table_constraints
        WHERE table_schema = 'finsight_mig_temp' AND constraint_name = 'uq_financial_accounts_user_id';
    ")
    mig_002_applied=$("${MYSQL_BIN}" -S "${TEST_SOCK}" -u root finsight_mig_temp -N -e "
        SELECT COUNT(*) FROM schema_migrations WHERE version = '002' AND status = 'applied';
    " 2>/dev/null || echo "0")

    "${MYSQL_BIN}" -S "${TEST_SOCK}" -u root -e "DROP DATABASE finsight_mig_temp;"

    if echo "${out}" | grep -q "45000" && echo "${out}" | grep -q "${expected_error}" && \
       [ "${uq_count_before}" = "0" ] && [ "${uq_count_after}" = "0" ] && [ "${mig_002_applied}" = "0" ]; then
        record_result "${test_num}" "${test_name} (Prevalidation aborted before DDL; zero DDL applied)" "PASS" ""
    else
        record_result "${test_num}" "${test_name}" "FAIL" "${out} (uq_before=${uq_count_before}, uq_after=${uq_count_after}, mig002_applied=${mig_002_applied})"
    fi
}

# Test 47: Clean migration 001 -> 002 with valid data succeeds completely & creates verified schema
"${MYSQL_BIN}" -S "${TEST_SOCK}" -u root -e "CREATE DATABASE IF NOT EXISTS finsight_mig_clean CHARACTER SET utf8mb4 COLLATE utf8mb4_unicode_ci;"
"${MYSQL_BIN}" -S "${TEST_SOCK}" -u root finsight_mig_clean < "${REPO_DIR}/database/migrations/001_initial_schema.sql"
"${MYSQL_BIN}" -S "${TEST_SOCK}" -u root finsight_mig_clean -e "
INSERT INTO users (id, email, password_hash, name, user_type) VALUES (1, 'u1@clean.com', 'h', 'U1', 'student');
INSERT INTO financial_accounts (id, user_id, account_name, account_type) VALUES (1, 1, 'Acc1', 'bank');
INSERT INTO portfolio_holdings (id, user_id, account_id, asset_name, asset_type, invested_amount, current_value) VALUES (1, 1, 1, 'H1', 'Stocks', 100, 100);
INSERT INTO transactions (id, user_id, account_id, holding_id, transaction_type, transaction_status, gross_amount, fee_amount, tax_amount, net_amount, currency, transaction_date) VALUES (1, 1, 1, 1, 'buy', 'completed', 100.00, 0.00, 0.00, -100.00, 'INR', NOW());
"
CLEAN_MIG_OUT=$("${MYSQL_BIN}" -S "${TEST_SOCK}" -u root finsight_mig_clean < "${REPO_DIR}/database/migrations/002_integrity_hardening.sql" 2>&1 || true)

MIG_TRACKING_VERIFIED=0
MIG_001_STAT=$("${MYSQL_BIN}" -S "${TEST_SOCK}" -u root finsight_mig_clean -N -e "SELECT status FROM schema_migrations WHERE version = '001';")
MIG_002_STAT=$("${MYSQL_BIN}" -S "${TEST_SOCK}" -u root finsight_mig_clean -N -e "SELECT status FROM schema_migrations WHERE version = '002';")

# Verify constraints, triggers, and accounting check constraint in migrated DB
MIG_CONSTR_COUNT=$("${MYSQL_BIN}" -S "${TEST_SOCK}" -u root finsight_mig_clean -N -e "
    SELECT COUNT(*) FROM information_schema.table_constraints
    WHERE table_schema = 'finsight_mig_clean' AND constraint_name IN (
        'uq_financial_accounts_user_id', 'uq_portfolio_holdings_user_id', 'uq_portfolio_holdings_user_acc_id',
        'uq_transactions_user_id', 'uq_transactions_reversal', 'chk_transactions_accounting_net',
        'fk_financial_accounts_user', 'fk_portfolio_holdings_user', 'fk_portfolio_holdings_user_account',
        'fk_transactions_user', 'fk_transactions_user_account', 'fk_transactions_user_account_holding', 'fk_transactions_user_reversal'
    );
")
MIG_TRIG_COUNT=$("${MYSQL_BIN}" -S "${TEST_SOCK}" -u root finsight_mig_clean -N -e "
    SELECT COUNT(*) FROM information_schema.triggers
    WHERE trigger_schema = 'finsight_mig_clean' AND trigger_name IN (
        'trg_transactions_before_update', 'trg_transactions_before_delete', 'trg_transactions_before_insert'
    );
")

# Positive DML test on migrated DB
DML_POS_ERR=$("${MYSQL_BIN}" -S "${TEST_SOCK}" -u root finsight_mig_clean -e "
    INSERT INTO transactions (id, user_id, account_id, transaction_type, transaction_status, gross_amount, fee_amount, tax_amount, net_amount, currency, transaction_date, reversal_of_transaction_id)
    VALUES (2, 1, 1, 'reversal', 'completed', 100.00, 0.00, 0.00, 100.00, 'INR', NOW(), 1);
" 2>&1 || true)

# Negative DML tests on migrated DB
DML_NEG_UPD=$("${MYSQL_BIN}" -S "${TEST_SOCK}" -u root finsight_mig_clean -e "UPDATE transactions SET gross_amount = 500 WHERE id = 1;" 2>&1 || true)
DML_NEG_CROSS=$("${MYSQL_BIN}" -S "${TEST_SOCK}" -u root finsight_mig_clean -e "INSERT INTO transactions (id, user_id, account_id, transaction_type, transaction_status, gross_amount, net_amount, currency, transaction_date) VALUES (3, 1, 999, 'deposit', 'completed', 50, 50, 'INR', NOW());" 2>&1 || true)

"${MYSQL_BIN}" -S "${TEST_SOCK}" -u root -e "DROP DATABASE finsight_mig_clean;"

if [ -z "${CLEAN_MIG_OUT}" ] && [ "${MIG_001_STAT}" = "applied" ] && [ "${MIG_002_STAT}" = "applied" ] && \
   [ "${MIG_CONSTR_COUNT}" -eq 13 ] && [ "${MIG_TRIG_COUNT}" -eq 3 ] && [ -z "${DML_POS_ERR}" ] && \
   echo "${DML_NEG_UPD}" | grep -q "45000" && echo "${DML_NEG_CROSS}" | grep -q "1452"; then
    record_result "47" "Clean migration 001 -> 002 (Applied status, 13 constraints, 3 triggers & verified DML)" "PASS" ""
else
    record_result "47" "Clean migration 001 to 002" "FAIL" "Out: ${CLEAN_MIG_OUT}, Mig001: ${MIG_001_STAT}, Mig002: ${MIG_002_STAT}, Constraints: ${MIG_CONSTR_COUNT}/13, Triggers: ${MIG_TRIG_COUNT}/3, PosErr: '${DML_POS_ERR}', NegUpd: '${DML_NEG_UPD}', NegCross: '${DML_NEG_CROSS}'"
fi

# Test 48: Migration prevalidation: Cross-user holding
test_migration_failure "48" "Migration 002 aborts on cross-user holding" \
    "INSERT INTO users (id, email, password_hash, name, user_type) VALUES (1, 'u1@t.com', 'h', 'U1', 'student'), (2, 'u2@t.com', 'h', 'U2', 'business');
     INSERT INTO financial_accounts (id, user_id, account_name, account_type) VALUES (1, 1, 'Acc1', 'bank'), (2, 2, 'Acc2', 'bank');
     INSERT INTO portfolio_holdings (id, user_id, account_id, asset_name, asset_type, invested_amount, current_value) VALUES (1, 1, 2, 'H1', 'Stocks', 100, 100);" \
    "Found portfolio_holdings belonging to a different user"

# Test 49: Migration prevalidation: Cross-user transaction
test_migration_failure "49" "Migration 002 aborts on cross-user transaction" \
    "INSERT INTO users (id, email, password_hash, name, user_type) VALUES (1, 'u1@t.com', 'h', 'U1', 'student'), (2, 'u2@t.com', 'h', 'U2', 'business');
     INSERT INTO financial_accounts (id, user_id, account_name, account_type) VALUES (1, 1, 'Acc1', 'bank'), (2, 2, 'Acc2', 'bank');
     INSERT INTO transactions (id, user_id, account_id, transaction_type, transaction_status, gross_amount, net_amount, currency, transaction_date) VALUES (1, 1, 2, 'deposit', 'completed', 100, 100, 'INR', NOW());" \
    "Found transactions belonging to a different user than the account"

# Test 50: Migration prevalidation: Cross-user holding in transaction
test_migration_failure "50" "Migration 002 aborts on cross-user holding in transaction" \
    "INSERT INTO users (id, email, password_hash, name, user_type) VALUES (1, 'u1@t.com', 'h', 'U1', 'student'), (2, 'u2@t.com', 'h', 'U2', 'business');
     INSERT INTO financial_accounts (id, user_id, account_name, account_type) VALUES (1, 1, 'Acc1', 'bank'), (2, 2, 'Acc2', 'bank');
     INSERT INTO portfolio_holdings (id, user_id, account_id, asset_name, asset_type, invested_amount, current_value) VALUES (1, 2, 2, 'H2', 'Stocks', 100, 100);
     INSERT INTO transactions (id, user_id, account_id, holding_id, transaction_type, transaction_status, gross_amount, net_amount, currency, transaction_date) VALUES (1, 1, 1, 1, 'buy', 'completed', 100, -100, 'INR', NOW());" \
    "Found transactions referencing holdings owned by a different user"

# Test 51: Migration prevalidation: Holding-to-account mismatch in transaction
test_migration_failure "51" "Migration 002 aborts on holding-to-account mismatch" \
    "INSERT INTO users (id, email, password_hash, name, user_type) VALUES (1, 'u1@t.com', 'h', 'U1', 'student');
     INSERT INTO financial_accounts (id, user_id, account_name, account_type) VALUES (1, 1, 'Acc1', 'bank'), (2, 1, 'Acc2', 'bank');
     INSERT INTO portfolio_holdings (id, user_id, account_id, asset_name, asset_type, invested_amount, current_value) VALUES (1, 1, 1, 'H1', 'Stocks', 100, 100);
     INSERT INTO transactions (id, user_id, account_id, holding_id, transaction_type, transaction_status, gross_amount, net_amount, currency, transaction_date) VALUES (1, 1, 2, 1, 'dividend', 'completed', 100, 100, 'INR', NOW());" \
    "Found transactions referencing holdings that reside in a different account"

# Test 52: Migration prevalidation: Duplicate reversals
test_migration_failure "52" "Migration 002 aborts on duplicate reversals" \
    "INSERT INTO users (id, email, password_hash, name, user_type) VALUES (1, 'u1@t.com', 'h', 'U1', 'student');
     INSERT INTO financial_accounts (id, user_id, account_name, account_type) VALUES (1, 1, 'Acc1', 'bank');
     INSERT INTO transactions (id, user_id, account_id, transaction_type, transaction_status, gross_amount, net_amount, currency, transaction_date) VALUES (1, 1, 1, 'buy', 'completed', 100, -100, 'INR', NOW());
     INSERT INTO transactions (id, user_id, account_id, transaction_type, transaction_status, gross_amount, net_amount, currency, transaction_date, reversal_of_transaction_id) VALUES (2, 1, 1, 'reversal', 'completed', 100, 100, 'INR', NOW(), 1);
     INSERT INTO transactions (id, user_id, account_id, transaction_type, transaction_status, gross_amount, net_amount, currency, transaction_date, reversal_of_transaction_id) VALUES (3, 1, 1, 'reversal', 'completed', 100, 100, 'INR', NOW(), 1);" \
    "Found multiple reversals referencing the same original transaction"

# Test 53: Migration prevalidation: Chained reversals
test_migration_failure "53" "Migration 002 aborts on chained reversals" \
    "INSERT INTO users (id, email, password_hash, name, user_type) VALUES (1, 'u1@t.com', 'h', 'U1', 'student');
     INSERT INTO financial_accounts (id, user_id, account_name, account_type) VALUES (1, 1, 'Acc1', 'bank');
     INSERT INTO transactions (id, user_id, account_id, transaction_type, transaction_status, gross_amount, net_amount, currency, transaction_date) VALUES (1, 1, 1, 'buy', 'completed', 100, -100, 'INR', NOW());
     INSERT INTO transactions (id, user_id, account_id, transaction_type, transaction_status, gross_amount, net_amount, currency, transaction_date, reversal_of_transaction_id) VALUES (2, 1, 1, 'reversal', 'completed', 100, 100, 'INR', NOW(), 1);
     INSERT INTO transactions (id, user_id, account_id, transaction_type, transaction_status, gross_amount, net_amount, currency, transaction_date, reversal_of_transaction_id) VALUES (3, 1, 1, 'reversal', 'completed', 100, -100, 'INR', NOW(), 2);" \
    "Found a reversal referencing another reversal"

# Test 54: Migration prevalidation: Cross-user reversals
test_migration_failure "54" "Migration 002 aborts on cross-user reversals" \
    "INSERT INTO users (id, email, password_hash, name, user_type) VALUES (1, 'u1@t.com', 'h', 'U1', 'student'), (2, 'u2@t.com', 'h', 'U2', 'business');
     INSERT INTO financial_accounts (id, user_id, account_name, account_type) VALUES (1, 1, 'Acc1', 'bank'), (2, 2, 'Acc2', 'bank');
     INSERT INTO transactions (id, user_id, account_id, transaction_type, transaction_status, gross_amount, net_amount, currency, transaction_date) VALUES (1, 1, 1, 'buy', 'completed', 100, -100, 'INR', NOW());
     INSERT INTO transactions (id, user_id, account_id, transaction_type, transaction_status, gross_amount, net_amount, currency, transaction_date, reversal_of_transaction_id) VALUES (2, 2, 2, 'reversal', 'completed', 100, 100, 'INR', NOW(), 1);" \
    "Found a reversal referencing an original transaction from a different user"

# Test 55: Migration prevalidation: Cross-account reversals
test_migration_failure "55" "Migration 002 aborts on cross-account reversals" \
    "INSERT INTO users (id, email, password_hash, name, user_type) VALUES (1, 'u1@t.com', 'h', 'U1', 'student');
     INSERT INTO financial_accounts (id, user_id, account_name, account_type) VALUES (1, 1, 'Acc1', 'bank'), (2, 1, 'Acc2', 'bank');
     INSERT INTO transactions (id, user_id, account_id, transaction_type, transaction_status, gross_amount, net_amount, currency, transaction_date) VALUES (1, 1, 1, 'buy', 'completed', 100, -100, 'INR', NOW());
     INSERT INTO transactions (id, user_id, account_id, transaction_type, transaction_status, gross_amount, net_amount, currency, transaction_date, reversal_of_transaction_id) VALUES (2, 1, 2, 'reversal', 'completed', 100, 100, 'INR', NOW(), 1);" \
    "Found a reversal referencing an original transaction from a different account"

# Test 56: Migration prevalidation: Reversal amount mismatch
test_migration_failure "56" "Migration 002 aborts on reversal amount mismatch" \
    "INSERT INTO users (id, email, password_hash, name, user_type) VALUES (1, 'u1@t.com', 'h', 'U1', 'student');
     INSERT INTO financial_accounts (id, user_id, account_name, account_type) VALUES (1, 1, 'Acc1', 'bank');
     INSERT INTO transactions (id, user_id, account_id, transaction_type, transaction_status, gross_amount, fee_amount, tax_amount, net_amount, currency, transaction_date) VALUES (1, 1, 1, 'buy', 'completed', 100.00, 10.00, 0.00, -110.00, 'INR', NOW());
     INSERT INTO transactions (id, user_id, account_id, transaction_type, transaction_status, gross_amount, fee_amount, tax_amount, net_amount, currency, transaction_date, reversal_of_transaction_id) VALUES (2, 1, 1, 'reversal', 'completed', 100.00, 0.00, 0.00, 110.00, 'INR', NOW(), 1);" \
    "Found a reversal whose gross, fee, tax, or net amounts do not mirror the original transaction"

# Test 57: Migration prevalidation: Invalid accounting net formula
test_migration_failure "57" "Migration 002 aborts on invalid accounting net formula" \
    "INSERT INTO users (id, email, password_hash, name, user_type) VALUES (1, 'u1@t.com', 'h', 'U1', 'student');
     INSERT INTO financial_accounts (id, user_id, account_name, account_type) VALUES (1, 1, 'Acc1', 'bank');
     INSERT INTO transactions (id, user_id, account_id, transaction_type, transaction_status, gross_amount, fee_amount, tax_amount, net_amount, currency, transaction_date) VALUES (1, 1, 1, 'buy', 'completed', 100.00, 10.00, 5.00, 50.00, 'INR', NOW());" \
    "Found transactions violating accounting sign conventions"

# ----------------------------------------------------------------------------
# GROUP 9: CASCADING PARENT-KEY UPDATE PROTECTIONS (Tests 58 - 62)
# Verifies that primary key updates on parent tables (users, financial_accounts,
# portfolio_holdings, transactions) are rejected by ON UPDATE RESTRICT and triggers,
# preventing silent cascading mutations of immutable transaction records.
# ----------------------------------------------------------------------------

# Test 58: Attempt to update parent user_id — must be blocked by FK RESTRICT
OUT=$(run_sql_err "UPDATE users SET id = 999 WHERE id = ${U_STU};")
if echo "${OUT}" | grep -q "1451"; then
    record_result "58" "Direct UPDATE of parent users.id (Blocked by FK RESTRICT on accounts/holdings/txns)" "PASS" ""
else
    record_result "58" "Direct UPDATE of parent users.id" "FAIL" "${OUT}"
fi

# Test 59: Attempt to update parent financial_accounts.id — must be blocked by FK RESTRICT
OUT=$(run_sql_err "UPDATE financial_accounts SET id = 999 WHERE id = ${ACC_STU_DEMAT};")
if echo "${OUT}" | grep -q "1451"; then
    record_result "59" "Direct UPDATE of parent financial_accounts.id (Blocked by FK RESTRICT on holdings/txns)" "PASS" ""
else
    record_result "59" "Direct UPDATE of parent financial_accounts.id" "FAIL" "${OUT}"
fi

# Test 60: Attempt to update parent portfolio_holdings.id — must be blocked by FK RESTRICT
OUT=$(run_sql_err "UPDATE portfolio_holdings SET id = 999 WHERE id = ${HOLD_STU_NIFTY};")
if echo "${OUT}" | grep -q "1451"; then
    record_result "60" "Direct UPDATE of parent portfolio_holdings.id (Blocked by FK RESTRICT on transactions)" "PASS" ""
else
    record_result "60" "Direct UPDATE of parent portfolio_holdings.id" "FAIL" "${OUT}"
fi

# Test 61: Attempt to update parent transactions.id — must be blocked by BEFORE UPDATE trigger and FK RESTRICT
OUT=$(run_sql_err "UPDATE transactions SET id = 999 WHERE id = ${PARENT_TXN_ID};")
if echo "${OUT}" | grep -q "45000" && echo "${OUT}" | grep -q "Transactions are immutable"; then
    record_result "61" "Direct UPDATE of parent transactions.id (Blocked by BEFORE UPDATE trigger)" "PASS" ""
else
    record_result "61" "Direct UPDATE of parent transactions.id" "FAIL" "${OUT}"
fi

# Test 62: Verify historical transaction data is completely unchanged after attempted cascades
HIST_CHECK=$(run_sql -N -e "
    SELECT COUNT(*) FROM transactions
    WHERE id = ${PARENT_TXN_ID}
      AND user_id = ${U_STU}
      AND account_id = ${ACC_STU_DEMAT}
      AND gross_amount = 2000.00
      AND net_amount = -2030.00;
")
if [ "${HIST_CHECK}" = "1" ]; then
    record_result "62" "Historical transaction row verified 100% unchanged after failed cascade attempts" "PASS" ""
else
    record_result "62" "Historical transaction row integrity after cascade attempts" "FAIL" "Count: ${HIST_CHECK}"
fi

# ----------------------------------------------------------------------------
# GROUP 10: TEST RESET SCRIPT SAFETY BY DEFAULT (Tests 63 - 65)
# ----------------------------------------------------------------------------

# Test 63: test_reset.sql refuses execution without explicit confirmation variable
OUT_NO_CONFIRM=$("${MYSQL_BIN}" -S "${TEST_SOCK}" -u root < "${REPO_DIR}/database/test_reset.sql" 2>&1 || true)
if echo "${OUT_NO_CONFIRM}" | grep -q "45000" && echo "${OUT_NO_CONFIRM}" | grep -q "Missing confirmation @CONFIRM_DESTRUCTIVE_RESET"; then
    record_result "63" "test_reset.sql refuses to run without explicit confirmation variable" "PASS" ""
else
    record_result "63" "test_reset.sql unconfirmed execution" "FAIL" "${OUT_NO_CONFIRM}"
fi

# Test 64: test_reset.sql refuses execution targeting finsight_db (permanent database name)
OUT_TARGET_PROD=$(sed 's/`finsight_test_db`/`finsight_db`/g; s/finsight_test_db/finsight_db/g' "${REPO_DIR}/database/test_reset.sql" | "${MYSQL_BIN}" -S "${TEST_SOCK}" -u root 2>&1 || true)
if echo "${OUT_TARGET_PROD}" | grep -q "45000" && echo "${OUT_TARGET_PROD}" | grep -q "FATAL: test_reset.sql refused to execute against permanent database finsight_db"; then
    record_result "64" "test_reset.sql refuses execution against permanent database finsight_db" "PASS" ""
else
    record_result "64" "test_reset.sql permanent db target refusal" "FAIL" "${OUT_TARGET_PROD}"
fi

# Test 65: test_reset.sql executes cleanly on finsight_test_db when properly confirmed
"${MYSQL_BIN}" -S "${TEST_SOCK}" -u root -e "DROP DATABASE IF EXISTS finsight_test_db; CREATE DATABASE finsight_test_db CHARACTER SET utf8mb4 COLLATE utf8mb4_unicode_ci;"
T65_SCHEMA_ERR=$(sed 's/`finsight_db`/`finsight_test_db`/g; s/finsight_db/finsight_test_db/g' "${REPO_DIR}/database/schema.sql" | "${MYSQL_BIN}" -S "${TEST_SOCK}" -u root finsight_test_db 2>&1 || true)
T65_SEED_ERR=$(sed 's/`finsight_db`/`finsight_test_db`/g; s/finsight_db/finsight_test_db/g' "${REPO_DIR}/database/seed.sql" | "${MYSQL_BIN}" -S "${TEST_SOCK}" -u root finsight_test_db 2>&1 || true)
BEFORE_RESET_COUNT=$("${MYSQL_BIN}" -S "${TEST_SOCK}" -u root finsight_test_db -N -e "SELECT COUNT(*) FROM users;" 2>&1 || echo "0")

# Execute test_reset.sql with explicit confirmation
T65_RESET_OUT=$((echo "SET @CONFIRM_DESTRUCTIVE_RESET = 'YES_I_AM_IN_A_TEST_ENVIRONMENT_AND_WANT_TO_TRUNCATE';"; cat "${REPO_DIR}/database/test_reset.sql") | "${MYSQL_BIN}" -S "${TEST_SOCK}" -u root 2>&1 || true)

AFTER_RESET_COUNT=$("${MYSQL_BIN}" -S "${TEST_SOCK}" -u root finsight_test_db -N -e "SELECT COUNT(*) FROM users;" 2>&1 || echo "-1")
"${MYSQL_BIN}" -S "${TEST_SOCK}" -u root -e "DROP DATABASE IF EXISTS finsight_test_db;"

if [ "${BEFORE_RESET_COUNT}" = "3" ] && [ "${AFTER_RESET_COUNT}" = "0" ]; then
    record_result "65" "test_reset.sql executes safely on finsight_test_db with confirmation (Users: ${BEFORE_RESET_COUNT} -> 0)" "PASS" ""
else
    record_result "65" "test_reset.sql confirmed execution" "FAIL" "Before: ${BEFORE_RESET_COUNT}, After: ${AFTER_RESET_COUNT}, SchemaErr: ${T65_SCHEMA_ERR}, SeedErr: ${T65_SEED_ERR}, ResetOut: ${T65_RESET_OUT}"
fi

# ----------------------------------------------------------------------------
# GROUP 11: MIGRATION TRACKING & REPLAY PREVENTION (Tests 66 - 67)
# ----------------------------------------------------------------------------

# Test 66: Migration 002 aborts safely if baseline migration 001 is missing from schema_migrations
"${MYSQL_BIN}" -S "${TEST_SOCK}" -u root -e "CREATE DATABASE IF NOT EXISTS finsight_mig_no001;"
"${MYSQL_BIN}" -S "${TEST_SOCK}" -u root finsight_mig_no001 < "${REPO_DIR}/database/migrations/001_initial_schema.sql"
# Remove migration 001 record
"${MYSQL_BIN}" -S "${TEST_SOCK}" -u root finsight_mig_no001 -e "DELETE FROM schema_migrations WHERE version = '001';"
OUT_NO_001=$("${MYSQL_BIN}" -S "${TEST_SOCK}" -u root finsight_mig_no001 < "${REPO_DIR}/database/migrations/002_integrity_hardening.sql" 2>&1 || true)
"${MYSQL_BIN}" -S "${TEST_SOCK}" -u root -e "DROP DATABASE finsight_mig_no001;"

if echo "${OUT_NO_001}" | grep -q "45000" && echo "${OUT_NO_001}" | grep -q "Baseline migration 001 is missing"; then
    record_result "66" "Migration 002 aborts when baseline migration 001 is not marked applied" "PASS" ""
else
    record_result "66" "Migration 002 missing baseline check" "FAIL" "${OUT_NO_001}"
fi

# Test 67: Migration 002 aborts safely if already applied (Replay prevention)
"${MYSQL_BIN}" -S "${TEST_SOCK}" -u root -e "CREATE DATABASE IF NOT EXISTS finsight_mig_replay;"
"${MYSQL_BIN}" -S "${TEST_SOCK}" -u root finsight_mig_replay < "${REPO_DIR}/database/migrations/001_initial_schema.sql"
"${MYSQL_BIN}" -S "${TEST_SOCK}" -u root finsight_mig_replay < "${REPO_DIR}/database/migrations/002_integrity_hardening.sql" >/dev/null 2>&1
# Attempt to replay migration 002
OUT_REPLAY=$("${MYSQL_BIN}" -S "${TEST_SOCK}" -u root finsight_mig_replay < "${REPO_DIR}/database/migrations/002_integrity_hardening.sql" 2>&1 || true)
"${MYSQL_BIN}" -S "${TEST_SOCK}" -u root -e "DROP DATABASE finsight_mig_replay;"

if echo "${OUT_REPLAY}" | grep -q "45000" && echo "${OUT_REPLAY}" | grep -q "Migration 002 has already been applied"; then
    record_result "67" "Migration 002 rejects replay attempt when already applied" "PASS" ""
else
    record_result "67" "Migration 002 replay prevention" "FAIL" "${OUT_REPLAY}"
fi

# ----------------------------------------------------------------------------
# GROUP 12: ATOMIC SEED TRANSACTION ROLLBACK (Test 68)
# ----------------------------------------------------------------------------

# Test 68: Seed procedure rolls back completely on SQLEXCEPTION leaving zero partial records across all 11 tables
"${MYSQL_BIN}" -S "${TEST_SOCK}" -u root -e "CREATE DATABASE IF NOT EXISTS finsight_atomic_seed_test CHARACTER SET utf8mb4 COLLATE utf8mb4_unicode_ci;"
sed 's/`finsight_db`/`finsight_atomic_seed_test`/g; s/finsight_db/finsight_atomic_seed_test/g' "${REPO_DIR}/database/schema.sql" | "${MYSQL_BIN}" -S "${TEST_SOCK}" -u root finsight_atomic_seed_test
# Alter table to add an impossible check constraint so midway through seeding transactions it fails
"${MYSQL_BIN}" -S "${TEST_SOCK}" -u root finsight_atomic_seed_test -e "
    ALTER TABLE transactions ADD CONSTRAINT chk_test_impossible CHECK (gross_amount > 999999999.00);
"
# Attempt to run seed.sql — must fail and catch SQLEXCEPTION, executing ROLLBACK
OUT_ATOMIC_SEED=$(sed 's/`finsight_db`/`finsight_atomic_seed_test`/g; s/finsight_db/finsight_atomic_seed_test/g' "${REPO_DIR}/database/seed.sql" | "${MYSQL_BIN}" -S "${TEST_SOCK}" -u root finsight_atomic_seed_test 2>&1 || true)

# Verify that ROLLBACK occurred: zero demo users, profiles, accounts, holdings, transactions, and peripheral records across all 11 tables
CNT_USERS=$("${MYSQL_BIN}" -S "${TEST_SOCK}" -u root finsight_atomic_seed_test -N -e "SELECT COUNT(*) FROM users;")
CNT_PROFILES=$("${MYSQL_BIN}" -S "${TEST_SOCK}" -u root finsight_atomic_seed_test -N -e "SELECT COUNT(*) FROM user_profiles;")
CNT_ACCOUNTS=$("${MYSQL_BIN}" -S "${TEST_SOCK}" -u root finsight_atomic_seed_test -N -e "SELECT COUNT(*) FROM financial_accounts;")
CNT_HOLDINGS=$("${MYSQL_BIN}" -S "${TEST_SOCK}" -u root finsight_atomic_seed_test -N -e "SELECT COUNT(*) FROM portfolio_holdings;")
CNT_TXNS=$("${MYSQL_BIN}" -S "${TEST_SOCK}" -u root finsight_atomic_seed_test -N -e "SELECT COUNT(*) FROM transactions;")
CNT_GOALS=$("${MYSQL_BIN}" -S "${TEST_SOCK}" -u root finsight_atomic_seed_test -N -e "SELECT COUNT(*) FROM financial_goals;")
CNT_ALLOCS=$("${MYSQL_BIN}" -S "${TEST_SOCK}" -u root finsight_atomic_seed_test -N -e "SELECT COUNT(*) FROM target_allocations;")
CNT_HIST=$("${MYSQL_BIN}" -S "${TEST_SOCK}" -u root finsight_atomic_seed_test -N -e "SELECT COUNT(*) FROM portfolio_value_history;")
CNT_BIZ=$("${MYSQL_BIN}" -S "${TEST_SOCK}" -u root finsight_atomic_seed_test -N -e "SELECT COUNT(*) FROM business_financial_details;")
CNT_TECH=$("${MYSQL_BIN}" -S "${TEST_SOCK}" -u root finsight_atomic_seed_test -N -e "SELECT COUNT(*) FROM technology_expenditure;")
CNT_PREFS=$("${MYSQL_BIN}" -S "${TEST_SOCK}" -u root finsight_atomic_seed_test -N -e "SELECT COUNT(*) FROM user_preferences;")

"${MYSQL_BIN}" -S "${TEST_SOCK}" -u root -e "DROP DATABASE finsight_atomic_seed_test;"

if echo "${OUT_ATOMIC_SEED}" | grep -q "3819" && \
   [ "${CNT_USERS}" -eq 0 ] && [ "${CNT_PROFILES}" -eq 0 ] && \
   [ "${CNT_ACCOUNTS}" -eq 0 ] && [ "${CNT_HOLDINGS}" -eq 0 ] && \
   [ "${CNT_TXNS}" -eq 0 ] && [ "${CNT_GOALS}" -eq 0 ] && \
   [ "${CNT_ALLOCS}" -eq 0 ] && [ "${CNT_HIST}" -eq 0 ] && \
   [ "${CNT_BIZ}" -eq 0 ] && [ "${CNT_TECH}" -eq 0 ] && \
   [ "${CNT_PREFS}" -eq 0 ]; then
    record_result "68" "Atomic seed rollback on SQLEXCEPTION (Zero records across all 11 tables: users=${CNT_USERS}, profiles=${CNT_PROFILES}, accounts=${CNT_ACCOUNTS}, holdings=${CNT_HOLDINGS}, txns=${CNT_TXNS}, goals=${CNT_GOALS}, allocs=${CNT_ALLOCS}, hist=${CNT_HIST}, biz=${CNT_BIZ}, tech=${CNT_TECH}, prefs=${CNT_PREFS})" "PASS" ""
else
    record_result "68" "Atomic seed rollback test" "FAIL" "Out: ${OUT_ATOMIC_SEED}, users=${CNT_USERS}, profiles=${CNT_PROFILES}, accounts=${CNT_ACCOUNTS}, holdings=${CNT_HOLDINGS}, txns=${CNT_TXNS}, goals=${CNT_GOALS}, allocs=${CNT_ALLOCS}, hist=${CNT_HIST}, biz=${CNT_BIZ}, tech=${CNT_TECH}, prefs=${CNT_PREFS}"
fi

# ----------------------------------------------------------------------------
# GROUP 13: LOCALHOST-ONLY NETWORKING BINDING (Test 69)
# ----------------------------------------------------------------------------

# Test 69: Verify disposable mysqld is bound strictly to 127.0.0.1 (not 0.0.0.0 or wildcard)
BIND_ADDR=$(run_sql -N -e "SELECT @@bind_address;")
if [ "${BIND_ADDR}" = "127.0.0.1" ]; then
    record_result "69" "Disposable mysqld server bound strictly to 127.0.0.1 (localhost-only)" "PASS" ""
else
    record_result "69" "Localhost network binding verification" "FAIL" "bind_address=@@${BIND_ADDR}"
fi

# ----------------------------------------------------------------------------
# GROUP 14: POST-VALIDATION CHECK CONSTRAINT & MIGRATION STATUS PROTECTION (Tests 70 - 72)
# ----------------------------------------------------------------------------

# Test 70: Migration 002 post-validation refuses when chk_transactions_accounting_net is missing
"${MYSQL_BIN}" -S "${TEST_SOCK}" -u root -e "CREATE DATABASE IF NOT EXISTS finsight_postval_test CHARACTER SET utf8mb4 COLLATE utf8mb4_unicode_ci;"
"${MYSQL_BIN}" -S "${TEST_SOCK}" -u root finsight_postval_test < "${REPO_DIR}/database/migrations/001_initial_schema.sql"

# Generate modified migration 002 omitting chk_transactions_accounting_net to test post-validation failure
python3 -c "
with open('${REPO_DIR}/database/migrations/002_integrity_hardening.sql') as f:
    sql = f.read()
import re
sql = re.sub(r',\s*ADD CONSTRAINT \x60chk_transactions_accounting_net\x60 CHECK \([^;]+\);', ';', sql)
sql = sql.replace('\x60finsight_db\x60', '\x60finsight_postval_test\x60')
with open('/tmp/mig_002_no_check.sql', 'w') as f:
    f.write(sql)
"

OUT_POSTVAL=$("${MYSQL_BIN}" -S "${TEST_SOCK}" -u root finsight_postval_test < /tmp/mig_002_no_check.sql 2>&1 || true)
rm -f /tmp/mig_002_no_check.sql

POSTVAL_STATUS=$("${MYSQL_BIN}" -S "${TEST_SOCK}" -u root finsight_postval_test -N -e "SELECT status FROM schema_migrations WHERE version = '002';" 2>/dev/null || true)
POSTVAL_CHK_EXISTS=$("${MYSQL_BIN}" -S "${TEST_SOCK}" -u root finsight_postval_test -N -e "SELECT COUNT(*) FROM information_schema.table_constraints WHERE table_schema = 'finsight_postval_test' AND constraint_name = 'chk_transactions_accounting_net';" 2>/dev/null || true)

"${MYSQL_BIN}" -S "${TEST_SOCK}" -u root -e "DROP DATABASE finsight_postval_test;"

if echo "${OUT_POSTVAL}" | grep -q "45000" && echo "${OUT_POSTVAL}" | grep -q "Post-migration validation failed" && \
   [ "${POSTVAL_STATUS}" = "failed" ] && [ "${POSTVAL_CHK_EXISTS}" -eq 0 ]; then
    record_result "70" "Migration 002 post-validation rejects when chk_transactions_accounting_net is missing (status marked 'failed')" "PASS" ""
else
    record_result "70" "Migration 002 post-validation check constraint test" "FAIL" "Out: ${OUT_POSTVAL}, Status: ${POSTVAL_STATUS}, ChkExists: ${POSTVAL_CHK_EXISTS}"
fi

# Test 71: Verify schema.sql rerun preserves 'in_progress' status in schema_migrations (INSERT IGNORE protection)
"${MYSQL_BIN}" -S "${TEST_SOCK}" -u root -e "CREATE DATABASE IF NOT EXISTS finsight_status_test CHARACTER SET utf8mb4 COLLATE utf8mb4_unicode_ci;"

# Pre-populate schema_migrations with in_progress status for migration 002
"${MYSQL_BIN}" -S "${TEST_SOCK}" -u root finsight_status_test -e "
    CREATE TABLE schema_migrations (
        version VARCHAR(32) NOT NULL PRIMARY KEY,
        name VARCHAR(255) NOT NULL,
        applied_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
        status ENUM('in_progress', 'applied', 'failed') NOT NULL DEFAULT 'in_progress'
    );
    INSERT INTO schema_migrations (version, name, status) VALUES ('001', '001_initial_schema', 'applied');
    INSERT INTO schema_migrations (version, name, status) VALUES ('002', '002_integrity_hardening', 'in_progress');
"

# Rerun schema.sql initialization logic on this database
sed 's/`finsight_db`/`finsight_status_test`/g; s/finsight_db/finsight_status_test/g' "${REPO_DIR}/database/schema.sql" | "${MYSQL_BIN}" -S "${TEST_SOCK}" -u root finsight_status_test >/dev/null 2>&1 || true

STATUS_IN_PROGRESS=$("${MYSQL_BIN}" -S "${TEST_SOCK}" -u root finsight_status_test -N -e "SELECT status FROM schema_migrations WHERE version = '002';")

if [ "${STATUS_IN_PROGRESS}" = "in_progress" ]; then
    record_result "71" "Rerunning schema.sql preserves existing 'in_progress' status in schema_migrations (INSERT IGNORE)" "PASS" ""
else
    record_result "71" "schema.sql in_progress status preservation" "FAIL" "Status was overwritten to: ${STATUS_IN_PROGRESS}"
fi

# Test 72: Verify schema.sql rerun preserves 'failed' status in schema_migrations (INSERT IGNORE protection)
"${MYSQL_BIN}" -S "${TEST_SOCK}" -u root finsight_status_test -e "
    UPDATE schema_migrations SET status = 'failed' WHERE version = '002';
"

# Rerun schema.sql initialization logic on this database again
sed 's/`finsight_db`/`finsight_status_test`/g; s/finsight_db/finsight_status_test/g' "${REPO_DIR}/database/schema.sql" | "${MYSQL_BIN}" -S "${TEST_SOCK}" -u root finsight_status_test >/dev/null 2>&1 || true

STATUS_FAILED=$("${MYSQL_BIN}" -S "${TEST_SOCK}" -u root finsight_status_test -N -e "SELECT status FROM schema_migrations WHERE version = '002';")

"${MYSQL_BIN}" -S "${TEST_SOCK}" -u root -e "DROP DATABASE finsight_status_test;"

if [ "${STATUS_FAILED}" = "failed" ]; then
    record_result "72" "Rerunning schema.sql preserves existing 'failed' status in schema_migrations (INSERT IGNORE)" "PASS" ""
else
    record_result "72" "schema.sql failed status preservation" "FAIL" "Status was overwritten to: ${STATUS_FAILED}"
fi

echo ""
echo "================================================================="
echo "  FINAL TEST SUITE SUMMARY: ${PASS_COUNT} PASSED, ${FAIL_COUNT} FAILED"
echo "================================================================="

if [ "${FAIL_COUNT}" -eq 0 ]; then
    echo "SUCCESS: All 72 integrity, ownership, accounting, ledger & migration tests passed!"
    exit 0
else
    echo "FAILURE: ${FAIL_COUNT} tests failed!"
    exit 1
fi
