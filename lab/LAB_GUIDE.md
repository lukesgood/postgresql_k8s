# PostgreSQL on Kubernetes with MinIO Integration - Lab Guide

## Lab Overview
This hands-on lab will guide you through deploying, configuring, and operating PostgreSQL on Kubernetes with MinIO for backup storage. You'll learn practical skills for managing a production-ready database stack.

## Lab Objectives
By the end of this lab, you will be able to:
- Deploy PostgreSQL on Kubernetes using StatefulSets
- Configure MinIO as S3-compatible object storage
- Set up automated backup and recovery systems
- Monitor and troubleshoot the database stack
- Perform common operational tasks

## Lab Environment Requirements
- Kubernetes cluster (any distribution)
- kubectl configured and connected
- At least 30GB available storage
- Terminal access with bash
- Basic text editor (nano, vim, or VS Code)

---

## Lab Exercise 1: Environment Setup and Validation

### Objective
Verify your Kubernetes environment and prepare for deployment.

### Steps

1. **Verify Kubernetes Access**
```bash
# Check kubectl version
kubectl version --short

# Verify cluster connection
kubectl cluster-info

# Check available nodes
kubectl get nodes

# Check available storage classes
kubectl get storageclass
```

**Expected Output**: You should see cluster information and at least one ready node.

2. **Check Resource Availability**
```bash
# Check node resources
kubectl top nodes 2>/dev/null || echo "Metrics server not available (optional)"

# Check available storage
kubectl get pv
```

3. **Clone Lab Materials**
```bash
# If not already done, navigate to the project directory
cd /home/luke/postgresql_k8s

# Verify all lab files are present
ls -la
```

**Checkpoint**: ✅ Kubernetes cluster is accessible and lab files are available.

---

## Lab Exercise 2: Deploy the Namespace and Storage

### Objective
Create the foundational resources for our PostgreSQL and MinIO deployment.

### Steps

1. **Examine the Namespace Configuration**
```bash
# Review the namespace configuration
cat 01-namespace.yaml
```

**Questions to Consider**:
- What namespace will be created?
- What storage class is defined?
- What labels are applied?

2. **Deploy the Namespace**
```bash
# Apply the namespace configuration
kubectl apply -f 01-namespace.yaml

# Verify namespace creation
kubectl get namespace postgres-minio

# Check the storage class
kubectl get storageclass postgres-storage
```

3. **Explore the Namespace**
```bash
# Switch context to the new namespace (optional)
kubectl config set-context --current --namespace=postgres-minio

# Verify current context
kubectl config get-contexts
```

**Lab Task**: Create a test pod in the namespace to verify it's working:
```bash
kubectl run test-pod --image=busybox --rm -it --restart=Never -n postgres-minio -- /bin/sh
# Inside the pod, run: echo "Namespace is working!" && exit
```

**Checkpoint**: ✅ Namespace and storage class are created and functional.

---

## Lab Exercise 3: Deploy MinIO Object Storage

### Objective
Deploy and configure MinIO as the backup storage solution.

### Steps

1. **Examine MinIO Configuration**
```bash
# Review the MinIO deployment
cat 02-minio.yaml
```

**Analysis Questions**:
- What credentials are configured?
- How much storage is allocated?
- What ports are exposed?
- What health checks are configured?

2. **Deploy MinIO**
```bash
# Deploy MinIO
kubectl apply -f 02-minio.yaml

# Watch the deployment progress
kubectl get pods -n postgres-minio -w
# Press Ctrl+C when pod is Running
```

3. **Verify MinIO Deployment**
```bash
# Check deployment status
kubectl get deployment -n postgres-minio minio

# Check pod logs
kubectl logs -n postgres-minio deployment/minio

# Check service
kubectl get svc -n postgres-minio minio-service
```

4. **Test MinIO Connectivity**
```bash
# Port forward to access MinIO
kubectl port-forward -n postgres-minio svc/minio-service 9001:9001 &
PF_PID=$!

# Wait a moment for port forward to establish
sleep 5

# Test MinIO health endpoint
curl -s http://localhost:9000/minio/health/live || echo "Health check via port 9000"

# Kill port forward
kill $PF_PID 2>/dev/null || true
```

**Lab Task**: Access MinIO Console
```bash
# Start port forwarding for MinIO console
kubectl port-forward -n postgres-minio svc/minio-service 9001:9001

# Open browser to http://localhost:9001
# Login with: minioadmin / minioadmin123
# Explore the interface, then close the port forward
```

**Checkpoint**: ✅ MinIO is deployed and accessible via web console.

---

## Lab Exercise 4: Deploy PostgreSQL Database

### Objective
Deploy PostgreSQL as a StatefulSet with persistent storage and custom configuration.

### Steps

1. **Examine PostgreSQL Configuration**
```bash
# Review PostgreSQL secrets
kubectl get secret -n postgres-minio postgres-credentials -o yaml

# Decode credentials (for learning purposes)
kubectl get secret -n postgres-minio postgres-credentials -o jsonpath='{.data.POSTGRES_USER}' | base64 -d && echo
kubectl get secret -n postgres-minio postgres-credentials -o jsonpath='{.data.POSTGRES_PASSWORD}' | base64 -d && echo

# Review PostgreSQL configuration
cat 03-postgresql.yaml | grep -A 20 "postgresql.conf:"
```

2. **Deploy PostgreSQL**
```bash
# Deploy PostgreSQL
kubectl apply -f 03-postgresql.yaml

# Watch StatefulSet creation
kubectl get statefulset -n postgres-minio -w
# Press Ctrl+C when ready
```

3. **Verify PostgreSQL Deployment**
```bash
# Check StatefulSet status
kubectl get statefulset -n postgres-minio postgresql

# Check pod status
kubectl get pods -n postgres-minio -l app=postgresql

# Check persistent volume claims
kubectl get pvc -n postgres-minio
```

4. **Test PostgreSQL Connectivity**
```bash
# Test database connectivity
kubectl exec -n postgres-minio postgresql-0 -- pg_isready -U postgres

# Connect to database and run basic commands
kubectl exec -it -n postgres-minio postgresql-0 -- psql -U postgres -d myapp
```

**Inside PostgreSQL shell, run these commands**:
```sql
-- Check PostgreSQL version
SELECT version();

-- Create a test table
CREATE TABLE lab_test (
    id SERIAL PRIMARY KEY,
    name VARCHAR(100),
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP
);

-- Insert test data
INSERT INTO lab_test (name) VALUES ('Lab Exercise 4'), ('PostgreSQL Test');

-- Query the data
SELECT * FROM lab_test;

-- Exit
\q
```

**Lab Task**: Check PostgreSQL configuration
```bash
# View current PostgreSQL settings
kubectl exec -n postgres-minio postgresql-0 -- psql -U postgres -c "SHOW shared_buffers;"
kubectl exec -n postgres-minio postgresql-0 -- psql -U postgres -c "SHOW max_connections;"
```

**Checkpoint**: ✅ PostgreSQL is deployed and accepting connections.

---

## Lab Exercise 5: Configure Backup Integration

### Objective
Set up automated backup system that stores PostgreSQL backups in MinIO.

### Steps

1. **Examine Backup Configuration**
```bash
# Review backup scripts
kubectl get configmap -n postgres-minio backup-scripts -o yaml

# Look at the backup script specifically
kubectl get configmap -n postgres-minio backup-scripts -o jsonpath='{.data.backup_database\.sh}' | head -20
```

2. **Deploy Backup Integration**
```bash
# Deploy backup integration
kubectl apply -f 04-backup-integration.yaml

# Check CronJob creation
kubectl get cronjobs -n postgres-minio
```

3. **Test Manual Backup**
```bash
# Create a manual backup job
kubectl create job -n postgres-minio manual-backup-$(date +%s) --from=cronjob/postgres-backup

# Check job status
kubectl get jobs -n postgres-minio

# Wait for job completion
kubectl wait --for=condition=complete --timeout=300s job -l job-name --selector=job-name -n postgres-minio

# Check job logs
BACKUP_JOB=$(kubectl get jobs -n postgres-minio --sort-by=.metadata.creationTimestamp -o name | tail -1)
kubectl logs -n postgres-minio $BACKUP_JOB
```

4. **Verify Backup in MinIO**
```bash
# Use MinIO client to check backups
kubectl run -n postgres-minio mc-client --image=minio/mc:latest --rm -i --restart=Never -- /bin/sh -c "
mc alias set minio http://minio-service:9000 minioadmin minioadmin123 &&
mc ls minio/postgres-backups/full_backups/ || echo 'No backups found yet'
"
```

**Lab Task**: Create test data and backup
```bash
# Add more test data
kubectl exec -n postgres-minio postgresql-0 -- psql -U postgres -d myapp -c "
INSERT INTO lab_test (name) VALUES ('Before Backup Test');
SELECT COUNT(*) as total_records FROM lab_test;
"

# Run another manual backup
kubectl create job -n postgres-minio test-backup-with-data --from=cronjob/postgres-backup

# Monitor the backup
kubectl logs -n postgres-minio job/test-backup-with-data -f
```

**Checkpoint**: ✅ Backup system is configured and creating backups in MinIO.

---

## Lab Exercise 6: Set Up Monitoring and Health Checks

### Objective
Implement monitoring and automated health checks for the entire stack.

### Steps

1. **Examine Monitoring Configuration**
```bash
# Review monitoring scripts
kubectl get configmap -n postgres-minio monitoring-scripts -o yaml

# Look at the health check script
kubectl get configmap -n postgres-minio monitoring-scripts -o jsonpath='{.data.health_check\.sh}' | head -30
```

2. **Deploy Monitoring**
```bash
# Deploy monitoring
kubectl apply -f 05-monitoring.yaml

# Check CronJob creation
kubectl get cronjobs -n postgres-minio
```

3. **Run Manual Health Check**
```bash
# Create manual health check job
kubectl create job -n postgres-minio manual-health-check --from=cronjob/health-check

# Wait for completion
kubectl wait --for=condition=complete --timeout=180s job/manual-health-check -n postgres-minio

# Check health check results
kubectl logs -n postgres-minio job/manual-health-check
```

4. **Analyze Health Check Output**
The health check should report:
- PostgreSQL connection status
- MinIO connectivity
- Storage usage
- Recent backup files

**Lab Task**: Interpret health check results
```bash
# Run health check and analyze output
kubectl create job -n postgres-minio health-analysis --from=cronjob/health-check
kubectl logs -n postgres-minio job/health-analysis

# Clean up test jobs
kubectl delete job -n postgres-minio manual-health-check health-analysis
```

**Checkpoint**: ✅ Monitoring system is operational and providing health status.

---

## Lab Exercise 7: Operational Tasks and Troubleshooting

### Objective
Learn common operational tasks and troubleshooting techniques.

### Steps

1. **Database Operations**
```bash
# Connect to database for operational tasks
kubectl exec -it -n postgres-minio postgresql-0 -- psql -U postgres -d myapp
```

**Inside PostgreSQL, practice these operations**:
```sql
-- Check database size
SELECT pg_size_pretty(pg_database_size('myapp'));

-- Check table sizes
SELECT schemaname,tablename,pg_size_pretty(pg_total_relation_size(schemaname||'.'||tablename)) as size 
FROM pg_tables WHERE schemaname='public';

-- Check active connections
SELECT count(*) FROM pg_stat_activity;

-- Create an index for performance
CREATE INDEX idx_lab_test_created_at ON lab_test(created_at);

-- Check index usage
\d lab_test

-- Exit
\q
```

2. **Backup and Recovery Operations**
```bash
# List available backups
kubectl run -n postgres-minio list-backups --image=minio/mc:latest --rm -i --restart=Never -- /bin/sh -c "
mc alias set minio http://minio-service:9000 minioadmin minioadmin123 &&
echo 'Available backups:' &&
mc ls minio/postgres-backups/full_backups/
"

# Simulate data loss and recovery
kubectl exec -n postgres-minio postgresql-0 -- psql -U postgres -d myapp -c "
INSERT INTO lab_test (name) VALUES ('Data before simulated loss');
SELECT COUNT(*) FROM lab_test;
"

# Note the count, then simulate data loss
kubectl exec -n postgres-minio postgresql-0 -- psql -U postgres -d myapp -c "
DELETE FROM lab_test WHERE name LIKE '%simulated%';
SELECT COUNT(*) FROM lab_test;
"
```

3. **Monitoring and Alerting**
```bash
# Check resource usage
kubectl top pods -n postgres-minio 2>/dev/null || echo "Metrics server not available"

# Check persistent volume usage
kubectl exec -n postgres-minio postgresql-0 -- df -h /var/lib/postgresql/data

# Check PostgreSQL logs
kubectl logs -n postgres-minio postgresql-0 --tail=20
```

4. **Scaling Operations**
```bash
# Check current replica count
kubectl get statefulset -n postgres-minio postgresql

# Note: PostgreSQL StatefulSet is typically single-replica for this setup
# But you can check the configuration
kubectl describe statefulset -n postgres-minio postgresql | grep Replicas
```

**Lab Task**: Performance Testing
```bash
# Create performance test data
kubectl exec -n postgres-minio postgresql-0 -- psql -U postgres -d myapp -c "
CREATE TABLE performance_test AS 
SELECT 
    generate_series(1,10000) as id,
    'Test data ' || generate_series(1,10000) as description,
    NOW() - (random() * interval '365 days') as created_date;

SELECT COUNT(*) FROM performance_test;
"

# Test query performance
kubectl exec -n postgres-minio postgresql-0 -- psql -U postgres -d myapp -c "
\timing on
SELECT COUNT(*) FROM performance_test WHERE created_date > NOW() - interval '30 days';
\timing off
"
```

**Checkpoint**: ✅ You can perform common operational tasks and troubleshooting.

---

## Lab Exercise 8: Disaster Recovery Simulation

### Objective
Practice disaster recovery procedures using the backup system.

### Steps

1. **Create Recovery Scenario**
```bash
# Create important data
kubectl exec -n postgres-minio postgresql-0 -- psql -U postgres -d myapp -c "
CREATE TABLE critical_data (
    id SERIAL PRIMARY KEY,
    business_data VARCHAR(200),
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP
);

INSERT INTO critical_data (business_data) VALUES 
('Important business record 1'),
('Critical customer data'),
('Financial transaction record');

SELECT * FROM critical_data;
"

# Create a backup with this critical data
kubectl create job -n postgres-minio pre-disaster-backup --from=cronjob/postgres-backup
kubectl wait --for=condition=complete --timeout=300s job/pre-disaster-backup -n postgres-minio
```

2. **Simulate Disaster**
```bash
# Simulate accidental data deletion
kubectl exec -n postgres-minio postgresql-0 -- psql -U postgres -d myapp -c "
DROP TABLE critical_data;
-- Try to select from the dropped table
SELECT * FROM critical_data;
"
```

3. **Recovery Process**
```bash
# List available backups
kubectl run -n postgres-minio recovery-list --image=minio/mc:latest --rm -i --restart=Never -- /bin/sh -c "
mc alias set minio http://minio-service:9000 minioadmin minioadmin123 &&
mc ls minio/postgres-backups/full_backups/ | tail -5
"

# For this lab, we'll demonstrate the recovery process
# In a real scenario, you would:
# 1. Stop the application
# 2. Restore from backup
# 3. Restart the application

echo "Recovery process demonstrated - in production you would restore from the backup file"
```

**Lab Task**: Document Recovery Procedure
Create a recovery runbook based on what you've learned.

**Checkpoint**: ✅ You understand the disaster recovery process.

---

## Lab Exercise 9: Security and Best Practices

### Objective
Implement security best practices and understand security considerations.

### Steps

1. **Review Security Configuration**
```bash
# Check secrets
kubectl get secrets -n postgres-minio

# Review secret contents (base64 encoded)
kubectl get secret -n postgres-minio postgres-credentials -o yaml

# Check service accounts
kubectl get serviceaccounts -n postgres-minio
```

2. **Network Security**
```bash
# Check services and their exposure
kubectl get svc -n postgres-minio

# Check if services are exposed externally
kubectl get svc -n postgres-minio -o wide
```

3. **Access Control Testing**
```bash
# Test database access with wrong credentials
kubectl run -n postgres-minio access-test --image=postgres:15-alpine --rm -i --restart=Never -- /bin/sh -c "
PGPASSWORD=wrongpassword psql -h postgresql-service -U postgres -d myapp -c 'SELECT 1;' || echo 'Access denied - security working'
"

# Test with correct credentials
kubectl run -n postgres-minio access-test-correct --image=postgres:15-alpine --rm -i --restart=Never -- /bin/sh -c "
PGPASSWORD=postgres123 psql -h postgresql-service -U postgres -d myapp -c 'SELECT 1;' && echo 'Access granted with correct credentials'
"
```

**Lab Task**: Security Checklist
- [ ] Secrets are not stored in plain text
- [ ] Services are not exposed externally unless needed
- [ ] Database requires authentication
- [ ] Backup data is stored securely

**Checkpoint**: ✅ Security measures are in place and functioning.

---

## Lab Exercise 10: Cleanup and Resource Management

### Objective
Learn proper cleanup procedures and resource management.

### Steps

1. **Resource Inventory**
```bash
# List all resources in the namespace
kubectl get all -n postgres-minio

# Check persistent volumes
kubectl get pv | grep postgres-minio

# Check storage usage
kubectl get pvc -n postgres-minio
```

2. **Selective Cleanup**
```bash
# Clean up test jobs
kubectl delete jobs -n postgres-minio --selector=job-name

# Clean up completed jobs
kubectl get jobs -n postgres-minio
kubectl delete job -n postgres-minio $(kubectl get jobs -n postgres-minio -o name | head -3) 2>/dev/null || echo "No jobs to clean"
```

3. **Full Cleanup (Optional)**
```bash
# If you want to completely remove the deployment
# WARNING: This will delete all data!

# Use the cleanup script
# ./deploy.sh cleanup

# Or manual cleanup:
# kubectl delete namespace postgres-minio
```

**Lab Task**: Create a maintenance schedule
Document when and how you would perform regular maintenance tasks.

**Checkpoint**: ✅ You understand resource management and cleanup procedures.

---

## Lab Summary and Assessment

### What You've Accomplished
- ✅ Deployed PostgreSQL on Kubernetes with persistent storage
- ✅ Configured MinIO as S3-compatible backup storage
- ✅ Set up automated backup and recovery systems
- ✅ Implemented monitoring and health checks
- ✅ Performed operational tasks and troubleshooting
- ✅ Practiced disaster recovery procedures
- ✅ Applied security best practices
- ✅ Learned resource management and cleanup

### Key Skills Developed
1. **Kubernetes Operations**: StatefulSets, Services, ConfigMaps, Secrets
2. **Database Administration**: PostgreSQL configuration, backup, recovery
3. **Object Storage**: MinIO deployment and management
4. **Automation**: CronJobs for backups and monitoring
5. **Troubleshooting**: Log analysis, health checks, performance monitoring
6. **Security**: Access control, credential management
7. **Disaster Recovery**: Backup strategies, recovery procedures

### Next Steps
1. **Production Deployment**: Apply these skills to a production environment
2. **Advanced Configuration**: Explore PostgreSQL tuning and MinIO clustering
3. **Integration**: Connect applications to your PostgreSQL deployment
4. **Monitoring**: Implement advanced monitoring with Prometheus/Grafana
5. **Automation**: Create CI/CD pipelines for database deployments

### Lab Validation
Run the comprehensive test suite to validate your deployment:
```bash
./test_integration.sh
```

### Additional Resources
- PostgreSQL Documentation: https://www.postgresql.org/docs/
- MinIO Documentation: https://docs.min.io/
- Kubernetes Documentation: https://kubernetes.io/docs/
- Project Repository: https://github.com/lukesgood/postgresql_k8s

---

## Troubleshooting Guide

### Common Issues and Solutions

**Issue**: Pod stuck in Pending state
```bash
# Check events
kubectl describe pod -n postgres-minio <pod-name>
# Look for storage or resource issues
```

**Issue**: PostgreSQL connection refused
```bash
# Check pod logs
kubectl logs -n postgres-minio postgresql-0
# Verify service endpoints
kubectl get endpoints -n postgres-minio
```

**Issue**: MinIO not accessible
```bash
# Check MinIO logs
kubectl logs -n postgres-minio deployment/minio
# Verify port forwarding
kubectl port-forward -n postgres-minio svc/minio-service 9001:9001
```

**Issue**: Backup job failing
```bash
# Check backup job logs
kubectl logs -n postgres-minio job/<backup-job-name>
# Verify MinIO connectivity from PostgreSQL pod
```

### Getting Help
- Check the main project documentation
- Review Kubernetes events: `kubectl get events -n postgres-minio`
- Examine pod logs: `kubectl logs -n postgres-minio <pod-name>`
- Use the health check job for system status

---

**Congratulations! You have completed the PostgreSQL on Kubernetes with MinIO Integration Lab!**
