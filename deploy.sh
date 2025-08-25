#!/bin/bash

# PostgreSQL on Kubernetes with MinIO Integration - Deployment Script
# This script deploys the complete stack step by step with validation

set -e

# Colors for output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m' # No Color

# Function to print colored output
print_status() {
    echo -e "${BLUE}[INFO]${NC} $1"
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

# Function to wait for deployment to be ready
wait_for_deployment() {
    local deployment=$1
    local namespace=$2
    local timeout=${3:-300}
    
    print_status "Waiting for deployment $deployment to be ready..."
    if kubectl wait --for=condition=available --timeout=${timeout}s deployment/$deployment -n $namespace; then
        print_success "Deployment $deployment is ready"
        return 0
    else
        print_error "Deployment $deployment failed to become ready within ${timeout}s"
        return 1
    fi
}

# Function to wait for StatefulSet to be ready
wait_for_statefulset() {
    local statefulset=$1
    local namespace=$2
    local timeout=${3:-300}
    
    print_status "Waiting for StatefulSet $statefulset to be ready..."
    if kubectl wait --for=condition=ready --timeout=${timeout}s pod -l app=$statefulset -n $namespace; then
        print_success "StatefulSet $statefulset is ready"
        return 0
    else
        print_error "StatefulSet $statefulset failed to become ready within ${timeout}s"
        return 1
    fi
}

# Function to check if kubectl is available
check_kubectl() {
    if ! command -v kubectl &> /dev/null; then
        print_error "kubectl is not installed or not in PATH"
        exit 1
    fi
    
    if ! kubectl cluster-info &> /dev/null; then
        print_error "Cannot connect to Kubernetes cluster"
        exit 1
    fi
    
    print_success "kubectl is available and cluster is accessible"
}

# Main deployment function
deploy_stack() {
    print_status "Starting PostgreSQL + MinIO deployment on Kubernetes"
    echo
    
    # Check prerequisites
    check_kubectl
    
    # Step 1: Create namespace and storage class
    print_status "Step 1: Creating namespace and storage resources..."
    kubectl apply -f 01-namespace.yaml
    sleep 5
    print_success "Namespace and storage class created"
    echo
    
    # Step 2: Deploy MinIO
    print_status "Step 2: Deploying MinIO object storage..."
    kubectl apply -f 02-minio.yaml
    wait_for_deployment "minio" "postgres-minio"
    
    # Verify MinIO is accessible
    print_status "Verifying MinIO accessibility..."
    kubectl port-forward -n postgres-minio svc/minio-service 9000:9000 &
    PF_PID=$!
    sleep 10
    
    if curl -s http://localhost:9000/minio/health/live > /dev/null; then
        print_success "MinIO is accessible"
    else
        print_warning "MinIO health check failed, but continuing deployment"
    fi
    
    kill $PF_PID 2>/dev/null || true
    echo
    
    # Step 3: Deploy PostgreSQL
    print_status "Step 3: Deploying PostgreSQL database..."
    kubectl apply -f 03-postgresql.yaml
    wait_for_statefulset "postgresql" "postgres-minio"
    
    # Verify PostgreSQL is accessible
    print_status "Verifying PostgreSQL accessibility..."
    if kubectl exec -n postgres-minio postgresql-0 -- pg_isready -U postgres; then
        print_success "PostgreSQL is accepting connections"
    else
        print_error "PostgreSQL connection test failed"
        exit 1
    fi
    echo
    
    # Step 4: Deploy backup integration
    print_status "Step 4: Setting up backup integration..."
    kubectl apply -f 04-backup-integration.yaml
    print_success "Backup integration configured"
    echo
    
    # Step 5: Deploy monitoring
    print_status "Step 5: Setting up monitoring and health checks..."
    kubectl apply -f 05-monitoring.yaml
    print_success "Monitoring configured"
    echo
    
    # Final verification
    print_status "Running final system verification..."
    sleep 30
    
    # Check all pods are running
    print_status "Checking pod status..."
    kubectl get pods -n postgres-minio
    echo
    
    # Check services
    print_status "Checking services..."
    kubectl get svc -n postgres-minio
    echo
    
    # Run a test backup
    print_status "Testing backup functionality..."
    kubectl create job -n postgres-minio test-backup --from=cronjob/postgres-backup
    
    # Wait for backup job to complete
    sleep 60
    if kubectl wait --for=condition=complete --timeout=300s job/test-backup -n postgres-minio; then
        print_success "Test backup completed successfully"
    else
        print_warning "Test backup may have failed, check logs with: kubectl logs -n postgres-minio job/test-backup"
    fi
    
    # Cleanup test job
    kubectl delete job -n postgres-minio test-backup
    echo
    
    print_success "Deployment completed successfully!"
    echo
    print_status "Access information:"
    echo "  PostgreSQL: kubectl port-forward -n postgres-minio svc/postgresql-service 5432:5432"
    echo "  MinIO Console: kubectl port-forward -n postgres-minio svc/minio-service 9001:9001"
    echo "  MinIO API: kubectl port-forward -n postgres-minio svc/minio-service 9000:9000"
    echo
    print_status "Default credentials (CHANGE IN PRODUCTION):"
    echo "  PostgreSQL: postgres/postgres123"
    echo "  MinIO: minioadmin/minioadmin123"
    echo
    print_status "To run health checks manually:"
    echo "  kubectl create job -n postgres-minio manual-health-check --from=cronjob/health-check"
}

# Function to cleanup deployment
cleanup_stack() {
    print_status "Cleaning up PostgreSQL + MinIO deployment..."
    
    kubectl delete namespace postgres-minio --ignore-not-found=true
    
    print_success "Cleanup completed"
}

# Function to show status
show_status() {
    print_status "Current deployment status:"
    echo
    
    if kubectl get namespace postgres-minio &> /dev/null; then
        print_status "Namespace: postgres-minio exists"
        
        print_status "Pods:"
        kubectl get pods -n postgres-minio
        echo
        
        print_status "Services:"
        kubectl get svc -n postgres-minio
        echo
        
        print_status "PVCs:"
        kubectl get pvc -n postgres-minio
        echo
        
        print_status "CronJobs:"
        kubectl get cronjobs -n postgres-minio
        echo
    else
        print_warning "Namespace postgres-minio does not exist"
    fi
}

# Main script logic
case "${1:-deploy}" in
    "deploy")
        deploy_stack
        ;;
    "cleanup")
        cleanup_stack
        ;;
    "status")
        show_status
        ;;
    "help")
        echo "Usage: $0 [deploy|cleanup|status|help]"
        echo "  deploy  - Deploy the complete PostgreSQL + MinIO stack (default)"
        echo "  cleanup - Remove the entire deployment"
        echo "  status  - Show current deployment status"
        echo "  help    - Show this help message"
        ;;
    *)
        print_error "Unknown command: $1"
        echo "Use '$0 help' for usage information"
        exit 1
        ;;
esac
