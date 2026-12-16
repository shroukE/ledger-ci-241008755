#!/usr/bin/env bash

failures=0

check_structure() {
    echo "Phase 1: Checking project structure..."

    for dir in batches scripts tests/sample_batches; do
        if [[ -d "$dir" ]]; then
            echo "[PASS] Directory $dir exists"
        else
            echo "[FAIL] Missing directory: $dir"
            ((failures++))
        fi
    done

    if [[ -f tests/expected_output.txt ]]; then
        echo "[PASS] Expected output exists"
    else
        echo "[FAIL] Missing expected_output.txt"
        ((failures++))
    fi
}

check_scripts() {
    echo "Phase 2: Checking scripts..."

    for script in scripts/*.sh; do
        [[ -f "$script" ]] || continue

        first_line=$(head -n 1 "$script")

        if [[ "$first_line" == "#!/usr/bin/env bash" || "$first_line" == "#!/bin/bash" ]]; then
            echo "[PASS] Valid shebang: $script"
        else
            echo "[FAIL] Invalid shebang: $script"
            ((failures++))
        fi

        if [[ -x "$script" ]]; then
            echo "[PASS] Executable: $script"
        else
            echo "[FAIL] Not executable: $script"
            ((failures++))
        fi

        if bash -n "$script"; then
            echo "[PASS] Syntax OK: $script"
        else
            echo "[FAIL] Syntax error: $script"
            ((failures++))
        fi
    done
}

check_secrets() {
    echo "Phase 3: Scanning for secrets..."

    if grep -rnE --exclude="check_ledger.sh" \
        'CARD_NUMBER=|CVV=|SECRET_KEY=' batches/ scripts/; then
        echo "[FAIL] Potential secret detected"
        ((failures++))
    else
        echo "[PASS] No secrets found"
    fi
}

check_batches() {
    echo "Phase 4: Validating CSV files..."

    for file in batches/*.csv; do
        if [[ ! -s "$file" ]]; then
            echo "[FAIL] Empty or missing CSV: $file"
            ((failures++))
            continue
        fi

        while IFS=, read -r tx_id category status amount extra; do
            if [[ -z "$tx_id" || -z "$category" || -n "$extra" ]]; then
                echo "[FAIL] Invalid columns in $file"
                ((failures++))
                continue
            fi

            if [[ ! "$status" =~ ^(APPROVED|DECLINED|FLAGGED)$ ]]; then
                echo "[FAIL] Invalid status in $file: $status"
                ((failures++))
            fi

            if [[ ! "$amount" =~ ^[0-9]+$ ]]; then
                echo "[FAIL] Invalid amount in $file: $amount"
                ((failures++))
            fi
        done < "$file"
    done
}

check_functional_test() {
    echo "Phase 5: Running functional test..."

    if diff -u <(./scripts/generate_ledger.sh tests/sample_batches) tests/expected_output.txt; then
        echo "[PASS] Functional test passed"
    else
        echo "[FAIL] Functional test failed"
        ((failures++))
    fi
}

check_structure
check_scripts
check_secrets
check_batches
check_functional_test

if (( failures == 0 )); then
    echo "RESULT: ALL CHECKS PASSED!"
    exit 0
else
    echo "RESULT: $failures CHECK(S) FAILED!" >&2
    exit 1
fi
