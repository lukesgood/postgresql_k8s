#!/bin/bash

# PostgreSQL on Kubernetes with MinIO Integration - Lab Setup Script
# This script prepares the lab environment and validates prerequisites

set -e

# Colors for output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
CYAN='\033[0;36m'
NC='\033[0m' # No Color

print_header() {
    echo -e "\n${CYAN}========================================${NC}"
    echo -e "${CYAN}$1${NC}"
    echo -e "${CYAN}========================================${NC}\n"
}

print_success() {
    echo -e "${GREEN}✅ $1${NC}"
}

print_error() {
    echo -e "${RED}❌ $1${NC}"
}

print_warning() {
    echo -e "${YELLOW}⚠️  $1${NC}"
}

print_info() {
    echo -e "${BLUE}ℹ️  $1${NC}"
}

# Check prerequisites
check_prerequisites() {
    print_header "Checking Lab Prerequisites"
    
    local all_good=true
    
    # Check kubectl
    if command -v kubectl &> /dev/null; then
        print_success "kubectl is installed"
        kubectl version --short 2>/dev/null || print_warning "kubectl version check failed"
    else
        print_error "kubectl is not installed or not in PATH"
        all_good=false
    fi
    
    # Check cluster connectivity
    if kubectl cluster-info &> /dev/null; then
        print_success "Kubernetes cluster is accessible"
        
        # Check nodes
        local node_count=$(kubectl get nodes --no-headers 2>/dev/null | wc -l)
        if [ "$node_count" -gt 0 ]; then
            print_success "Found $node_count node(s) in the cluster"
        else
            print_error "No nodes found in the cluster"
            all_good=false
        fi
    else
        print_error "Cannot connect to Kubernetes cluster"
        all_good=false
    fi
    
    # Check storage classes
    local storage_classes=$(kubectl get storageclass --no-headers 2>/dev/null | wc -l)
    if [ "$storage_classes" -gt 0 ]; then
        print_success "Found $storage_classes storage class(es)"
        kubectl get storageclass 2>/dev/null | head -5
    else
        print_warning "No storage classes found - you may need to configure storage"
    fi
    
    # Check available resources
    print_info "Checking cluster resources..."
    kubectl top nodes 2>/dev/null || print_warning "Metrics server not available (optional)"
    
    # Check if namespace already exists
    if kubectl get namespace postgres-minio &> /dev/null; then
        print_warning "Namespace 'postgres-minio' already exists"
        print_info "You may want to clean up before starting the lab:"
        print_info "  kubectl delete namespace postgres-minio"
    else
        print_success "Namespace 'postgres-minio' is available"
    fi
    
    if [ "$all_good" = true ]; then
        print_success "All prerequisites met! You're ready to start the lab."
        return 0
    else
        print_error "Some prerequisites are not met. Please fix the issues above."
        return 1
    fi
}

# Validate lab files
validate_lab_files() {
    print_header "Validating Lab Files"
    
    local required_files=(
        "01-namespace.yaml"
        "02-minio.yaml"
        "03-postgresql.yaml"
        "04-backup-integration.yaml"
        "05-monitoring.yaml"
        "deploy.sh"
        "test_integration.sh"
    )
    
    local all_files_present=true
    
    for file in "${required_files[@]}"; do
        if [ -f "../$file" ]; then
            print_success "Found $file"
        else
            print_error "Missing $file"
            all_files_present=false
        fi
    done
    
    if [ "$all_files_present" = true ]; then
        print_success "All required lab files are present"
        return 0
    else
        print_error "Some lab files are missing"
        return 1
    fi
}

# Create lab environment info
create_lab_info() {
    print_header "Creating Lab Environment Information"
    
    cat > lab_environment.txt << EOF
PostgreSQL on Kubernetes with MinIO Integration - Lab Environment
================================================================

Lab Setup Date: $(date)
Kubernetes Version: $(kubectl version --short 2>/dev/null | head -1 || echo "Unknown")
Cluster Info: $(kubectl cluster-info 2>/dev/null | head -1 || echo "Unknown")

Nodes:
$(kubectl get nodes 2>/dev/null || echo "Unable to get nodes")

Storage Classes:
$(kubectl get storageclass 2>/dev/null || echo "Unable to get storage classes")

Lab Files Status:
- 01-namespace.yaml: $([ -f "../01-namespace.yaml" ] && echo "✅ Present" || echo "❌ Missing")
- 02-minio.yaml: $([ -f "../02-minio.yaml" ] && echo "✅ Present" || echo "❌ Missing")
- 03-postgresql.yaml: $([ -f "../03-postgresql.yaml" ] && echo "✅ Present" || echo "❌ Missing")
- 04-backup-integration.yaml: $([ -f "../04-backup-integration.yaml" ] && echo "✅ Present" || echo "❌ Missing")
- 05-monitoring.yaml: $([ -f "../05-monitoring.yaml" ] && echo "✅ Present" || echo "❌ Missing")
- deploy.sh: $([ -f "../deploy.sh" ] && echo "✅ Present" || echo "❌ Missing")
- test_integration.sh: $([ -f "../test_integration.sh" ] && echo "✅ Present" || echo "❌ Missing")

Lab Exercises:
1. Environment Setup and Validation
2. Deploy Namespace and Storage
3. Deploy MinIO Object Storage
4. Deploy PostgreSQL Database
5. Configure Backup Integration
6. Set Up Monitoring and Health Checks
7. Operational Tasks and Troubleshooting
8. Comprehensive Testing

Quick Start Commands:
- Start interactive lab: ./lab_exercises.sh
- Deploy everything: ../deploy.sh
- Run tests: ../test_integration.sh
- Check status: ../deploy.sh status
- Cleanup: ../deploy.sh cleanup

Default Credentials (CHANGE IN PRODUCTION):
- PostgreSQL: postgres / postgres123 / database: myapp
- MinIO: minioadmin / minioadmin123

Access Commands:
- PostgreSQL: kubectl port-forward -n postgres-minio svc/postgresql-service 5432:5432
- MinIO Console: kubectl port-forward -n postgres-minio svc/minio-service 9001:9001
- MinIO API: kubectl port-forward -n postgres-minio svc/minio-service 9000:9000

EOF
    
    print_success "Lab environment information saved to lab_environment.txt"
}

# Show lab instructions
show_lab_instructions() {
    print_header "Lab Instructions"
    
    echo "Welcome to the PostgreSQL on Kubernetes with MinIO Integration Lab!"
    echo
    echo "This lab consists of 8 hands-on exercises that will teach you:"
    echo "• How to deploy PostgreSQL on Kubernetes"
    echo "• How to configure MinIO for backup storage"
    echo "• How to set up automated backups and monitoring"
    echo "• How to perform operational tasks and troubleshooting"
    echo
    echo "Lab Options:"
    echo "1. Interactive Lab Exercises:"
    echo "   ./lab_exercises.sh"
    echo
    echo "2. Quick Deployment (for experienced users):"
    echo "   ../deploy.sh"
    echo
    echo "3. Manual Step-by-Step (following the guide):"
    echo "   Follow LAB_GUIDE.md for detailed instructions"
    echo
    echo "4. Comprehensive Testing:"
    echo "   ../test_integration.sh"
    echo
    print_info "Recommended: Start with the interactive lab exercises for the best learning experience."
}

# Cleanup function
cleanup_lab() {
    print_header "Lab Cleanup"
    
    if kubectl get namespace postgres-minio &> /dev/null; then
        print_warning "Found existing postgres-minio namespace"
        read -p "Do you want to clean it up before starting? (y/N): " cleanup_choice
        
        if [[ $cleanup_choice =~ ^[Yy]$ ]]; then
            print_info "Cleaning up existing deployment..."
            kubectl delete namespace postgres-minio
            print_success "Cleanup completed"
        else
            print_info "Keeping existing deployment"
        fi
    else
        print_success "No existing deployment found"
    fi
}

# Main menu
show_menu() {
    print_header "PostgreSQL on Kubernetes with MinIO - Lab Setup"
    echo "Choose an option:"
    echo "1. Check Prerequisites"
    echo "2. Validate Lab Files"
    echo "3. Create Lab Environment Info"
    echo "4. Show Lab Instructions"
    echo "5. Cleanup Existing Lab"
    echo "6. Full Setup (All of the above)"
    echo "7. Start Interactive Lab Exercises"
    echo "0. Exit"
    echo
}

# Full setup
full_setup() {
    print_header "Full Lab Setup"
    
    check_prerequisites || exit 1
    validate_lab_files || exit 1
    create_lab_info
    show_lab_instructions
    
    print_header "🎉 Lab Setup Complete!"
    print_success "You're ready to start the lab exercises."
    print_info "Run './lab_exercises.sh' to begin the interactive lab."
}

# Main script logic
main() {
    # Check if we're in the lab directory
    if [ ! -f "LAB_GUIDE.md" ]; then
        print_error "Please run this script from the lab directory."
        print_info "Expected location: postgresql_k8s/lab/"
        exit 1
    fi
    
    # If no arguments, show menu
    if [ $# -eq 0 ]; then
        while true; do
            show_menu
            read -p "Enter your choice (0-7): " choice
            
            case $choice in
                1) check_prerequisites ;;
                2) validate_lab_files ;;
                3) create_lab_info ;;
                4) show_lab_instructions ;;
                5) cleanup_lab ;;
                6) full_setup ;;
                7) 
                    if [ -f "lab_exercises.sh" ]; then
                        ./lab_exercises.sh
                    else
                        print_error "lab_exercises.sh not found"
                    fi
                    ;;
                0) 
                    print_info "Exiting lab setup. Good luck with your lab!"
                    exit 0
                    ;;
                *)
                    print_error "Invalid choice. Please enter a number between 0-7."
                    ;;
            esac
            
            echo
            read -p "Press Enter to return to main menu..."
        done
    else
        # Handle command line arguments
        case "$1" in
            "check") check_prerequisites ;;
            "validate") validate_lab_files ;;
            "info") create_lab_info ;;
            "instructions") show_lab_instructions ;;
            "cleanup") cleanup_lab ;;
            "setup") full_setup ;;
            "start") 
                if [ -f "lab_exercises.sh" ]; then
                    ./lab_exercises.sh
                else
                    print_error "lab_exercises.sh not found"
                fi
                ;;
            *)
                echo "Usage: $0 [check|validate|info|instructions|cleanup|setup|start]"
                echo "  check       - Check prerequisites"
                echo "  validate    - Validate lab files"
                echo "  info        - Create lab environment info"
                echo "  instructions- Show lab instructions"
                echo "  cleanup     - Cleanup existing lab"
                echo "  setup       - Full setup"
                echo "  start       - Start interactive lab exercises"
                echo "  (no args)   - Show interactive menu"
                ;;
        esac
    fi
}

# Run main function
main "$@"
