#!/bin/bash

# PostgreSQL on Kubernetes with MinIO Integration - Lab Exercise Scripts
# This script provides interactive lab exercises with step-by-step guidance

set -e

# Colors for output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
CYAN='\033[0;36m'
NC='\033[0m' # No Color

# Function to print colored output
print_header() {
    echo -e "\n${CYAN}========================================${NC}"
    echo -e "${CYAN}$1${NC}"
    echo -e "${CYAN}========================================${NC}\n"
}

print_step() {
    echo -e "${BLUE}[STEP]${NC} $1"
}

print_success() {
    echo -e "${GREEN}[SUCCESS]${NC} $1"
}

print_warning() {
    echo -e "${YELLOW}[WARNING]${NC} $1"
}

print_error() {
    echo -e "${RED}[ERROR]${NC} $1"
}

print_info() {
    echo -e "${CYAN}[INFO]${NC} $1"
}

# Function to wait for user input
wait_for_user() {
    echo -e "\n${YELLOW}Press Enter to continue...${NC}"
    read
}

# Function to run command with explanation
run_command() {
    local description="$1"
    local command="$2"
    local wait_after="${3:-true}"
    
    print_step "$description"
    echo -e "${CYAN}Command:${NC} $command"
    
    if [[ "$wait_after" == "true" ]]; then
        wait_for_user
    fi
    
    echo "Executing..."
    eval "$command"
    
    if [ $? -eq 0 ]; then
        print_success "Command completed successfully"
    else
        print_error "Command failed"
        return 1
    fi
    
    if [[ "$wait_after" == "true" ]]; then
        wait_for_user
    fi
}

# Exercise 1: Environment Setup
exercise_1() {
    print_header "Lab Exercise 1: Environment Setup and Validation"
    
    print_info "This exercise will verify your Kubernetes environment."
    wait_for_user
    
    run_command "Check kubectl version" "kubectl version --short"
    run_command "Verify cluster connection" "kubectl cluster-info"
    run_command "Check available nodes" "kubectl get nodes"
    run_command "Check storage classes" "kubectl get storageclass"
    
    print_success "Exercise 1 completed! Your Kubernetes environment is ready."
}

# Exercise 2: Deploy Namespace
exercise_2() {
    print_header "Lab Exercise 2: Deploy Namespace and Storage"
    
    print_info "Let's examine and deploy the namespace configuration."
    wait_for_user
    
    run_command "Review namespace configuration" "cat 01-namespace.yaml"
    run_command "Deploy namespace and storage" "kubectl apply -f 01-namespace.yaml"
    run_command "Verify namespace creation" "kubectl get namespace postgres-minio"
    run_command "Check storage class" "kubectl get storageclass postgres-storage"
    
    print_info "Testing namespace with a temporary pod..."
    run_command "Test namespace functionality" "kubectl run test-pod --image=busybox --rm -i --restart=Never -n postgres-minio --command -- echo 'Namespace is working!'"
    
    print_success "Exercise 2 completed! Namespace and storage are ready."
}

# Exercise 3: Deploy MinIO
exercise_3() {
    print_header "Lab Exercise 3: Deploy MinIO Object Storage"
    
    print_info "Now we'll deploy MinIO for backup storage."
    wait_for_user
    
    run_command "Review MinIO configuration" "cat 02-minio.yaml | head -30"
    run_command "Deploy MinIO" "kubectl apply -f 02-minio.yaml"
    
    print_info "Waiting for MinIO to be ready..."
    run_command "Wait for MinIO deployment" "kubectl wait --for=condition=available --timeout=300s deployment/minio -n postgres-minio"
    
    run_command "Check MinIO deployment status" "kubectl get deployment -n postgres-minio minio"
    run_command "Check MinIO pod" "kubectl get pods -n postgres-minio -l app=minio"
    run_command "Check MinIO service" "kubectl get svc -n postgres-minio minio-service"
    
    print_info "Testing MinIO connectivity..."
    run_command "Test MinIO health" "kubectl exec -n postgres-minio deployment/minio -- curl -s http://localhost:9000/minio/health/live"
    
    print_success "Exercise 3 completed! MinIO is deployed and healthy."
}

# Exercise 4: Deploy PostgreSQL
exercise_4() {
    print_header "Lab Exercise 4: Deploy PostgreSQL Database"
    
    print_info "Time to deploy our PostgreSQL database with StatefulSet."
    wait_for_user
    
    run_command "Review PostgreSQL secrets" "kubectl get secret -n postgres-minio postgres-credentials -o yaml 2>/dev/null || echo 'Secrets will be created during deployment'"
    run_command "Deploy PostgreSQL" "kubectl apply -f 03-postgresql.yaml"
    
    print_info "Waiting for PostgreSQL to be ready (this may take a few minutes)..."
    run_command "Wait for PostgreSQL StatefulSet" "kubectl wait --for=condition=ready --timeout=300s pod -l app=postgresql -n postgres-minio"
    
    run_command "Check StatefulSet status" "kubectl get statefulset -n postgres-minio postgresql"
    run_command "Check PostgreSQL pod" "kubectl get pods -n postgres-minio -l app=postgresql"
    run_command "Check persistent volume claims" "kubectl get pvc -n postgres-minio"
    
    print_info "Testing PostgreSQL connectivity..."
    run_command "Test PostgreSQL connection" "kubectl exec -n postgres-minio postgresql-0 -- pg_isready -U postgres"
    
    print_info "Let's create some test data..."
    run_command "Create test table and data" "kubectl exec -n postgres-minio postgresql-0 -- psql -U postgres -d myapp -c \"
    CREATE TABLE IF NOT EXISTS lab_test (
        id SERIAL PRIMARY KEY,
        name VARCHAR(100),
        created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP
    );
    INSERT INTO lab_test (name) VALUES ('Lab Exercise 4'), ('PostgreSQL Test');
    SELECT * FROM lab_test;
    \""
    
    print_success "Exercise 4 completed! PostgreSQL is running with test data."
}

# Exercise 5: Configure Backups
exercise_5() {
    print_header "Lab Exercise 5: Configure Backup Integration"
    
    print_info "Setting up automated backup system with MinIO integration."
    wait_for_user
    
    run_command "Deploy backup integration" "kubectl apply -f 04-backup-integration.yaml"
    run_command "Check CronJob creation" "kubectl get cronjobs -n postgres-minio"
    
    print_info "Testing manual backup..."
    local backup_job="manual-backup-$(date +%s)"
    run_command "Create manual backup job" "kubectl create job -n postgres-minio $backup_job --from=cronjob/postgres-backup"
    
    print_info "Waiting for backup to complete..."
    run_command "Wait for backup completion" "kubectl wait --for=condition=complete --timeout=300s job/$backup_job -n postgres-minio"
    run_command "Check backup job logs" "kubectl logs -n postgres-minio job/$backup_job"
    
    print_info "Verifying backup in MinIO..."
    run_command "List backups in MinIO" "kubectl run -n postgres-minio mc-client --image=minio/mc:latest --rm -i --restart=Never -- /bin/sh -c \"
    mc alias set minio http://minio-service:9000 minioadmin minioadmin123 &&
    mc ls minio/postgres-backups/full_backups/ || echo 'Backup bucket will be created on first backup'
    \""
    
    # Cleanup test job
    kubectl delete job -n postgres-minio $backup_job 2>/dev/null || true
    
    print_success "Exercise 5 completed! Backup system is configured and working."
}

# Exercise 6: Setup Monitoring
exercise_6() {
    print_header "Lab Exercise 6: Set Up Monitoring and Health Checks"
    
    print_info "Implementing monitoring and health checks for the stack."
    wait_for_user
    
    run_command "Deploy monitoring" "kubectl apply -f 05-monitoring.yaml"
    run_command "Check monitoring CronJob" "kubectl get cronjobs -n postgres-minio health-check"
    
    print_info "Running manual health check..."
    local health_job="manual-health-check-$(date +%s)"
    run_command "Create health check job" "kubectl create job -n postgres-minio $health_job --from=cronjob/health-check"
    run_command "Wait for health check completion" "kubectl wait --for=condition=complete --timeout=180s job/$health_job -n postgres-minio"
    run_command "View health check results" "kubectl logs -n postgres-minio job/$health_job"
    
    # Cleanup test job
    kubectl delete job -n postgres-minio $health_job 2>/dev/null || true
    
    print_success "Exercise 6 completed! Monitoring system is operational."
}

# Exercise 7: Operational Tasks
exercise_7() {
    print_header "Lab Exercise 7: Operational Tasks and Troubleshooting"
    
    print_info "Learning common operational tasks."
    wait_for_user
    
    print_info "Checking database operations..."
    run_command "Check database size" "kubectl exec -n postgres-minio postgresql-0 -- psql -U postgres -d myapp -c \"SELECT pg_size_pretty(pg_database_size('myapp'));\""
    run_command "Check active connections" "kubectl exec -n postgres-minio postgresql-0 -- psql -U postgres -d myapp -c \"SELECT count(*) FROM pg_stat_activity;\""
    
    print_info "Adding performance test data..."
    run_command "Create performance test table" "kubectl exec -n postgres-minio postgresql-0 -- psql -U postgres -d myapp -c \"
    CREATE TABLE IF NOT EXISTS performance_test AS 
    SELECT 
        generate_series(1,1000) as id,
        'Test data ' || generate_series(1,1000) as description,
        NOW() - (random() * interval '365 days') as created_date;
    SELECT COUNT(*) FROM performance_test;
    \""
    
    print_info "Checking resource usage..."
    run_command "Check pod resource usage" "kubectl top pods -n postgres-minio 2>/dev/null || echo 'Metrics server not available'"
    run_command "Check storage usage" "kubectl exec -n postgres-minio postgresql-0 -- df -h /var/lib/postgresql/data"
    run_command "Check PostgreSQL logs" "kubectl logs -n postgres-minio postgresql-0 --tail=10"
    
    print_success "Exercise 7 completed! You've learned operational tasks."
}

# Exercise 8: Comprehensive Test
exercise_8() {
    print_header "Lab Exercise 8: Comprehensive Testing"
    
    print_info "Running the comprehensive test suite to validate everything."
    wait_for_user
    
    if [ -f "../test_integration.sh" ]; then
        run_command "Run comprehensive integration tests" "../test_integration.sh"
    else
        print_warning "Integration test script not found. Running manual validation..."
        run_command "Check all pods" "kubectl get pods -n postgres-minio"
        run_command "Check all services" "kubectl get svc -n postgres-minio"
        run_command "Check CronJobs" "kubectl get cronjobs -n postgres-minio"
        run_command "Test PostgreSQL connectivity" "kubectl exec -n postgres-minio postgresql-0 -- pg_isready -U postgres"
        run_command "Test MinIO health" "kubectl exec -n postgres-minio deployment/minio -- curl -s http://localhost:9000/minio/health/live"
    fi
    
    print_success "Exercise 8 completed! System validation finished."
}

# Main menu
show_menu() {
    print_header "PostgreSQL on Kubernetes with MinIO - Lab Exercises"
    echo "Choose an exercise to run:"
    echo "1. Environment Setup and Validation"
    echo "2. Deploy Namespace and Storage"
    echo "3. Deploy MinIO Object Storage"
    echo "4. Deploy PostgreSQL Database"
    echo "5. Configure Backup Integration"
    echo "6. Set Up Monitoring and Health Checks"
    echo "7. Operational Tasks and Troubleshooting"
    echo "8. Comprehensive Testing"
    echo "9. Run All Exercises (Full Lab)"
    echo "10. Show Current Status"
    echo "0. Exit"
    echo
}

# Show current status
show_status() {
    print_header "Current Lab Environment Status"
    
    echo "Namespace Status:"
    kubectl get namespace postgres-minio 2>/dev/null || echo "Namespace not found"
    echo
    
    echo "Pods Status:"
    kubectl get pods -n postgres-minio 2>/dev/null || echo "No pods found"
    echo
    
    echo "Services Status:"
    kubectl get svc -n postgres-minio 2>/dev/null || echo "No services found"
    echo
    
    echo "CronJobs Status:"
    kubectl get cronjobs -n postgres-minio 2>/dev/null || echo "No cronjobs found"
    echo
    
    echo "PVC Status:"
    kubectl get pvc -n postgres-minio 2>/dev/null || echo "No PVCs found"
}

# Run all exercises
run_all_exercises() {
    print_header "Running Complete Lab - All Exercises"
    print_info "This will run all exercises in sequence. Make sure you have time to complete the full lab."
    wait_for_user
    
    exercise_1
    exercise_2
    exercise_3
    exercise_4
    exercise_5
    exercise_6
    exercise_7
    exercise_8
    
    print_header "🎉 Congratulations! You have completed the full lab!"
    print_success "All exercises completed successfully. You now have a fully functional PostgreSQL on Kubernetes with MinIO integration."
}

# Main script logic
main() {
    # Check if we're in the right directory
    if [ ! -f "01-namespace.yaml" ]; then
        print_error "Lab files not found. Please run this script from the postgresql_k8s directory."
        exit 1
    fi
    
    while true; do
        show_menu
        read -p "Enter your choice (0-10): " choice
        
        case $choice in
            1) exercise_1 ;;
            2) exercise_2 ;;
            3) exercise_3 ;;
            4) exercise_4 ;;
            5) exercise_5 ;;
            6) exercise_6 ;;
            7) exercise_7 ;;
            8) exercise_8 ;;
            9) run_all_exercises ;;
            10) show_status ;;
            0) 
                print_info "Exiting lab exercises. Thank you!"
                exit 0
                ;;
            *)
                print_error "Invalid choice. Please enter a number between 0-10."
                ;;
        esac
        
        echo
        read -p "Press Enter to return to main menu..."
    done
}

# Run main function
main "$@"
