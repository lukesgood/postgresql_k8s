#!/bin/bash

# PostgreSQL + MinIO Integration Test Script
# This script performs comprehensive testing of the deployed stack

set -e

# Colors for output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m' # No Color

print_status() {
    echo -e "${BLUE}[TEST]${NC} $1"
}

print_success() {
    echo -e "${GREEN}[PASS]${NC} $1"
}

print_error() {
    echo -e "${RED}[FAIL]${NC} $1"
}

# Test counter
TESTS_PASSED=0
TESTS_FAILED=0

run_test() {
    local test_name="$1"
    local test_command="$2"
    
    print_status "Running: $test_name"
    
    if eval "$test_command"; then
        print_success "$test_name"
        ((TESTS_PASSED++))
        return 0
    else
        print_error "$test_name"
        ((TESTS_FAILED++))
        return 1
    fi
}

# Test 1: Verify all pods are running
test_pods_running() {
    local pods_ready=$(kubectl get pods -n postgres-minio --no-headers | grep -c "Running\|Completed")
    local total_pods=$(kubectl get pods -n postgres-minio --no-headers | wc -l)
    
    if [ "$pods_ready" -eq "$total_pods" ] && [ "$total_pods" -gt 0 ]; then
        return 0
    else
        echo "Only $pods_ready out of $total_pods pods are ready"
        return 1
    fi
}

# Test 2: PostgreSQL connectivity
test_postgresql_connectivity() {
    kubectl exec -n postgres-minio postgresql-0 -- pg_isready -U postgres > /dev/null 2>&1
}

# Test 3: PostgreSQL database operations
test_postgresql_operations() {
    # Create test table and insert data
    kubectl exec -n postgres-minio postgresql-0 -- psql -U postgres -d myapp -c "
    CREATE TABLE IF NOT EXISTS test_table (
        id SERIAL PRIMARY KEY,
        name VARCHAR(100),
        created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP
    );" > /dev/null 2>&1 &&
    
    kubectl exec -n postgres-minio postgresql-0 -- psql -U postgres -d myapp -c "
    INSERT INTO test_table (name) VALUES ('Test Entry $(date +%s)');" > /dev/null 2>&1 &&
    
    kubectl exec -n postgres-minio postgresql-0 -- psql -U postgres -d myapp -c "
    SELECT COUNT(*) FROM test_table;" > /dev/null 2>&1
}

# Test 4: MinIO connectivity
test_minio_connectivity() {
    kubectl exec -n postgres-minio deployment/minio -- curl -s http://localhost:9000/minio/health/live > /dev/null 2>&1
}

# Test 5: MinIO bucket operations
test_minio_operations() {
    # Create a test pod with MinIO client
    kubectl run -n postgres-minio test-minio --image=minio/mc:latest --rm -i --restart=Never -- /bin/sh -c "
    mc alias set minio http://minio-service:9000 minioadmin minioadmin123 &&
    mc mb minio/test-bucket 2>/dev/null || true &&
    echo 'test content' | mc pipe minio/test-bucket/test-file.txt &&
    mc cat minio/test-bucket/test-file.txt &&
    mc rm minio/test-bucket/test-file.txt &&
    mc rb minio/test-bucket
    " > /dev/null 2>&1
}

# Test 6: Backup functionality
test_backup_functionality() {
    # Create a manual backup job
    kubectl create job -n postgres-minio test-backup-$(date +%s) --from=cronjob/postgres-backup > /dev/null 2>&1
    
    # Wait for job to complete (with timeout)
    local job_name=$(kubectl get jobs -n postgres-minio --sort-by=.metadata.creationTimestamp -o name | tail -1 | cut -d'/' -f2)
    
    if kubectl wait --for=condition=complete --timeout=180s job/$job_name -n postgres-minio > /dev/null 2>&1; then
        # Cleanup test job
        kubectl delete job -n postgres-minio $job_name > /dev/null 2>&1
        return 0
    else
        kubectl delete job -n postgres-minio $job_name > /dev/null 2>&1 || true
        return 1
    fi
}

# Test 7: Service accessibility
test_service_accessibility() {
    # Test PostgreSQL service
    kubectl run -n postgres-minio test-pg-client --image=postgres:15-alpine --rm -i --restart=Never -- /bin/sh -c "
    PGPASSWORD=postgres123 pg_isready -h postgresql-service -p 5432 -U postgres
    " > /dev/null 2>&1 &&
    
    # Test MinIO service
    kubectl run -n postgres-minio test-minio-client --image=curlimages/curl --rm -i --restart=Never -- /bin/sh -c "
    curl -s http://minio-service:9000/minio/health/live
    " > /dev/null 2>&1
}

# Test 8: Persistent storage
test_persistent_storage() {
    # Check if PVCs are bound
    local bound_pvcs=$(kubectl get pvc -n postgres-minio --no-headers | grep -c "Bound")
    local total_pvcs=$(kubectl get pvc -n postgres-minio --no-headers | wc -l)
    
    if [ "$bound_pvcs" -eq "$total_pvcs" ] && [ "$total_pvcs" -gt 0 ]; then
        return 0
    else
        return 1
    fi
}

# Test 9: Configuration integrity
test_configuration_integrity() {
    # Check if secrets exist and are not empty
    kubectl get secret -n postgres-minio postgres-credentials -o jsonpath='{.data.POSTGRES_USER}' | base64 -d > /dev/null 2>&1 &&
    kubectl get secret -n postgres-minio minio-credentials -o jsonpath='{.data.MINIO_ROOT_USER}' | base64 -d > /dev/null 2>&1 &&
    
    # Check if configmaps exist
    kubectl get configmap -n postgres-minio postgres-config > /dev/null 2>&1 &&
    kubectl get configmap -n postgres-minio backup-scripts > /dev/null 2>&1
}

# Test 10: Health check functionality
test_health_checks() {
    # Create a manual health check job
    kubectl create job -n postgres-minio test-health-$(date +%s) --from=cronjob/health-check > /dev/null 2>&1
    
    # Wait for job to complete
    local job_name=$(kubectl get jobs -n postgres-minio --sort-by=.metadata.creationTimestamp -o name | tail -1 | cut -d'/' -f2)
    
    if kubectl wait --for=condition=complete --timeout=120s job/$job_name -n postgres-minio > /dev/null 2>&1; then
        kubectl delete job -n postgres-minio $job_name > /dev/null 2>&1
        return 0
    else
        kubectl delete job -n postgres-minio $job_name > /dev/null 2>&1 || true
        return 1
    fi
}

# Performance test
test_performance() {
    print_status "Running performance tests..."
    
    # PostgreSQL performance test
    kubectl exec -n postgres-minio postgresql-0 -- psql -U postgres -d myapp -c "
    CREATE TABLE IF NOT EXISTS perf_test (
        id SERIAL PRIMARY KEY,
        data TEXT,
        created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP
    );
    
    INSERT INTO perf_test (data) 
    SELECT 'Performance test data ' || generate_series(1, 1000);
    
    SELECT COUNT(*) as total_records FROM perf_test;
    
    DROP TABLE perf_test;
    " > /dev/null 2>&1
}

# Main test execution
main() {
    echo "========================================"
    echo "PostgreSQL + MinIO Integration Tests"
    echo "========================================"
    echo
    
    # Check if deployment exists
    if ! kubectl get namespace postgres-minio > /dev/null 2>&1; then
        print_error "Namespace postgres-minio not found. Please deploy the stack first."
        exit 1
    fi
    
    print_status "Starting comprehensive integration tests..."
    echo
    
    # Run all tests
    run_test "Pod Status Check" "test_pods_running"
    run_test "PostgreSQL Connectivity" "test_postgresql_connectivity"
    run_test "PostgreSQL Operations" "test_postgresql_operations"
    run_test "MinIO Connectivity" "test_minio_connectivity"
    run_test "MinIO Operations" "test_minio_operations"
    run_test "Service Accessibility" "test_service_accessibility"
    run_test "Persistent Storage" "test_persistent_storage"
    run_test "Configuration Integrity" "test_configuration_integrity"
    run_test "Backup Functionality" "test_backup_functionality"
    run_test "Health Check Functionality" "test_health_checks"
    
    # Performance test (separate from pass/fail)
    test_performance
    print_success "Performance test completed"
    
    echo
    echo "========================================"
    echo "Test Results Summary"
    echo "========================================"
    echo "Tests Passed: $TESTS_PASSED"
    echo "Tests Failed: $TESTS_FAILED"
    echo "Total Tests: $((TESTS_PASSED + TESTS_FAILED))"
    
    if [ $TESTS_FAILED -eq 0 ]; then
        print_success "All tests passed! The integration is working correctly."
        exit 0
    else
        print_error "Some tests failed. Please check the deployment."
        exit 1
    fi
}

# Run main function
main "$@"
