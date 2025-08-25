# PostgreSQL on Kubernetes with MinIO - Lab Cheat Sheet

## 🚀 Quick Commands

### Lab Setup
```bash
# Setup lab environment
./lab_setup.sh setup

# Start interactive lab
./lab_exercises.sh

# Quick deployment
../deploy.sh

# Run tests
../test_integration.sh
```

### Deployment Commands
```bash
# Deploy step by step
kubectl apply -f ../01-namespace.yaml
kubectl apply -f ../02-minio.yaml
kubectl apply -f ../03-postgresql.yaml
kubectl apply -f ../04-backup-integration.yaml
kubectl apply -f ../05-monitoring.yaml

# Check status
../deploy.sh status

# Cleanup
../deploy.sh cleanup
```

## 🔍 Monitoring & Troubleshooting

### Check Pod Status
```bash
# All pods in namespace
kubectl get pods -n postgres-minio

# Specific pod details
kubectl describe pod -n postgres-minio <pod-name>

# Pod logs
kubectl logs -n postgres-minio <pod-name>

# Follow logs
kubectl logs -n postgres-minio <pod-name> -f
```

### PostgreSQL Operations
```bash
# Check PostgreSQL connectivity
kubectl exec -n postgres-minio postgresql-0 -- pg_isready -U postgres

# Connect to database
kubectl exec -it -n postgres-minio postgresql-0 -- psql -U postgres -d myapp

# Database size
kubectl exec -n postgres-minio postgresql-0 -- psql -U postgres -d myapp -c "SELECT pg_size_pretty(pg_database_size('myapp'));"

# Active connections
kubectl exec -n postgres-minio postgresql-0 -- psql -U postgres -d myapp -c "SELECT count(*) FROM pg_stat_activity;"
```

### MinIO Operations
```bash
# Check MinIO health
kubectl exec -n postgres-minio deployment/minio -- curl -s http://localhost:9000/minio/health/live

# List backups
kubectl run -n postgres-minio mc-client --image=minio/mc:latest --rm -i --restart=Never -- /bin/sh -c "
mc alias set minio http://minio-service:9000 minioadmin minioadmin123 &&
mc ls minio/postgres-backups/full_backups/
"
```

### Backup Operations
```bash
# Manual backup
kubectl create job -n postgres-minio manual-backup-$(date +%s) --from=cronjob/postgres-backup

# Check backup jobs
kubectl get jobs -n postgres-minio

# Check CronJobs
kubectl get cronjobs -n postgres-minio
```

### Health Checks
```bash
# Manual health check
kubectl create job -n postgres-minio health-check-$(date +%s) --from=cronjob/health-check

# View health check results
kubectl logs -n postgres-minio job/<health-check-job-name>
```

## 🔐 Access Information

### Default Credentials
- **PostgreSQL**: `postgres` / `postgres123` / database: `myapp`
- **MinIO**: `minioadmin` / `minioadmin123`

### Port Forwarding
```bash
# PostgreSQL Database
kubectl port-forward -n postgres-minio svc/postgresql-service 5432:5432

# MinIO Console (Web UI)
kubectl port-forward -n postgres-minio svc/minio-service 9001:9001

# MinIO API
kubectl port-forward -n postgres-minio svc/minio-service 9000:9000
```

## 📊 Resource Checks

### Storage
```bash
# Check PVCs
kubectl get pvc -n postgres-minio

# Check storage usage
kubectl exec -n postgres-minio postgresql-0 -- df -h /var/lib/postgresql/data
```

### Services
```bash
# List services
kubectl get svc -n postgres-minio

# Service details
kubectl describe svc -n postgres-minio <service-name>

# Endpoints
kubectl get endpoints -n postgres-minio
```

### ConfigMaps and Secrets
```bash
# List ConfigMaps
kubectl get configmap -n postgres-minio

# List Secrets
kubectl get secrets -n postgres-minio

# View secret (base64 encoded)
kubectl get secret -n postgres-minio postgres-credentials -o yaml
```

## 🧪 Testing Commands

### Database Testing
```bash
# Create test table
kubectl exec -n postgres-minio postgresql-0 -- psql -U postgres -d myapp -c "
CREATE TABLE test_table (
    id SERIAL PRIMARY KEY,
    name VARCHAR(100),
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP
);
"

# Insert test data
kubectl exec -n postgres-minio postgresql-0 -- psql -U postgres -d myapp -c "
INSERT INTO test_table (name) VALUES ('Test Entry');
"

# Query test data
kubectl exec -n postgres-minio postgresql-0 -- psql -U postgres -d myapp -c "
SELECT * FROM test_table;
"
```

### Performance Testing
```bash
# Create performance test data
kubectl exec -n postgres-minio postgresql-0 -- psql -U postgres -d myapp -c "
CREATE TABLE performance_test AS 
SELECT 
    generate_series(1,10000) as id,
    'Test data ' || generate_series(1,10000) as description,
    NOW() - (random() * interval '365 days') as created_date;
"

# Test query performance
kubectl exec -n postgres-minio postgresql-0 -- psql -U postgres -d myapp -c "
\timing on
SELECT COUNT(*) FROM performance_test WHERE created_date > NOW() - interval '30 days';
\timing off
"
```

## 🔧 Common SQL Queries

### Database Information
```sql
-- PostgreSQL version
SELECT version();

-- Database size
SELECT pg_size_pretty(pg_database_size('myapp'));

-- Table sizes
SELECT schemaname,tablename,pg_size_pretty(pg_total_relation_size(schemaname||'.'||tablename)) as size 
FROM pg_tables WHERE schemaname='public';

-- Active connections
SELECT count(*) FROM pg_stat_activity;

-- Cache hit ratio
SELECT 
    round(
        (sum(blks_hit) * 100.0 / sum(blks_hit + blks_read))::numeric, 2
    ) || '%' as cache_hit_ratio
FROM pg_stat_database 
WHERE datname = 'myapp';
```

### Maintenance Queries
```sql
-- Vacuum analyze
VACUUM ANALYZE;

-- Check table statistics
SELECT schemaname, tablename, n_tup_ins, n_tup_upd, n_tup_del 
FROM pg_stat_user_tables;

-- Check index usage
SELECT schemaname, tablename, indexname, idx_tup_read, idx_tup_fetch 
FROM pg_stat_user_indexes;
```

## 🚨 Emergency Commands

### Pod Recovery
```bash
# Restart PostgreSQL pod
kubectl delete pod -n postgres-minio postgresql-0

# Restart MinIO pod
kubectl delete pod -n postgres-minio $(kubectl get pods -n postgres-minio -l app=minio -o name)

# Scale down and up
kubectl scale statefulset -n postgres-minio postgresql --replicas=0
kubectl scale statefulset -n postgres-minio postgresql --replicas=1
```

### Backup Recovery
```bash
# List available backups
kubectl run -n postgres-minio list-backups --image=minio/mc:latest --rm -i --restart=Never -- /bin/sh -c "
mc alias set minio http://minio-service:9000 minioadmin minioadmin123 &&
mc ls minio/postgres-backups/full_backups/
"

# Download backup (example)
kubectl run -n postgres-minio download-backup --image=minio/mc:latest --rm -i --restart=Never -- /bin/sh -c "
mc alias set minio http://minio-service:9000 minioadmin minioadmin123 &&
mc cp minio/postgres-backups/full_backups/<backup-file> /tmp/
"
```

### Resource Cleanup
```bash
# Clean up failed jobs
kubectl delete jobs -n postgres-minio --field-selector status.successful=0

# Clean up completed jobs
kubectl delete jobs -n postgres-minio --field-selector status.successful=1

# Force delete stuck pods
kubectl delete pod -n postgres-minio <pod-name> --force --grace-period=0
```

## 📈 Performance Monitoring

### Resource Usage
```bash
# Pod resource usage
kubectl top pods -n postgres-minio

# Node resource usage
kubectl top nodes

# Persistent volume usage
kubectl exec -n postgres-minio postgresql-0 -- df -h
```

### Database Performance
```bash
# Check slow queries (if logging enabled)
kubectl exec -n postgres-minio postgresql-0 -- psql -U postgres -d myapp -c "
SELECT query, mean_time, calls 
FROM pg_stat_statements 
ORDER BY mean_time DESC 
LIMIT 10;
"

# Check locks
kubectl exec -n postgres-minio postgresql-0 -- psql -U postgres -d myapp -c "
SELECT * FROM pg_locks WHERE NOT granted;
"
```

## 🔄 Useful Aliases

Add these to your shell profile for convenience:
```bash
# Kubernetes aliases
alias k='kubectl'
alias kgp='kubectl get pods -n postgres-minio'
alias kgs='kubectl get svc -n postgres-minio'
alias kgpvc='kubectl get pvc -n postgres-minio'
alias klogs='kubectl logs -n postgres-minio'

# PostgreSQL aliases
alias pgconnect='kubectl exec -it -n postgres-minio postgresql-0 -- psql -U postgres -d myapp'
alias pgready='kubectl exec -n postgres-minio postgresql-0 -- pg_isready -U postgres'

# MinIO aliases
alias miniohealth='kubectl exec -n postgres-minio deployment/minio -- curl -s http://localhost:9000/minio/health/live'
```

## 📝 Lab Exercise Quick Reference

1. **Exercise 1**: Environment validation
2. **Exercise 2**: Namespace deployment
3. **Exercise 3**: MinIO deployment
4. **Exercise 4**: PostgreSQL deployment
5. **Exercise 5**: Backup configuration
6. **Exercise 6**: Monitoring setup
7. **Exercise 7**: Operational tasks
8. **Exercise 8**: Comprehensive testing

## 🎯 Success Indicators

- ✅ All pods in "Running" state
- ✅ PostgreSQL accepts connections
- ✅ MinIO health check passes
- ✅ Backup jobs complete successfully
- ✅ Health checks report "healthy"
- ✅ Integration tests pass

---

**Keep this cheat sheet handy during your lab exercises!** 📚
