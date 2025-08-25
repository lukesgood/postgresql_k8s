# PostgreSQL on Kubernetes with MinIO Integration

A production-ready deployment of PostgreSQL on Kubernetes with MinIO for backup storage and comprehensive monitoring.

## Quick Start

### Prerequisites
- Kubernetes cluster with kubectl configured
- At least 30GB available storage
- Basic Kubernetes knowledge

### Automated Deployment
```bash
# Deploy the complete stack
./deploy.sh

# Test the deployment
./test_integration.sh

# Check deployment status
./deploy.sh status
```

### Manual Deployment
```bash
# Step by step deployment
kubectl apply -f 01-namespace.yaml
kubectl apply -f 02-minio.yaml
kubectl apply -f 03-postgresql.yaml
kubectl apply -f 04-backup-integration.yaml
kubectl apply -f 05-monitoring.yaml
```

## Architecture

- **PostgreSQL**: StatefulSet with persistent storage
- **MinIO**: S3-compatible object storage for backups
- **Automated Backups**: Daily full backups + WAL archiving
- **Monitoring**: Health checks every 15 minutes
- **Security**: Secrets management and authentication

## Access Information

### Default Credentials (Change in Production)
- PostgreSQL: `postgres` / `postgres123` / database: `myapp`
- MinIO: `minioadmin` / `minioadmin123`

### Port Forwarding
```bash
# PostgreSQL
kubectl port-forward -n postgres-minio svc/postgresql-service 5432:5432

# MinIO Console
kubectl port-forward -n postgres-minio svc/minio-service 9001:9001

# MinIO API
kubectl port-forward -n postgres-minio svc/minio-service 9000:9000
```

## Files Overview

- `01-namespace.yaml` - Namespace and storage class
- `02-minio.yaml` - MinIO deployment with persistent storage
- `03-postgresql.yaml` - PostgreSQL StatefulSet with configuration
- `04-backup-integration.yaml` - Backup scripts and CronJob
- `05-monitoring.yaml` - Health checks and monitoring
- `deploy.sh` - Automated deployment script
- `test_integration.sh` - Comprehensive testing script
- `POSTGRESQL_K8S_MINIO_GUIDE.md` - Detailed step-by-step guide

## Features

✅ Production-ready PostgreSQL deployment  
✅ S3-compatible backup storage with MinIO  
✅ Automated daily backups with retention  
✅ Continuous WAL archiving  
✅ Health monitoring and alerting  
✅ Comprehensive testing suite  
✅ Security best practices  
✅ Easy scaling and maintenance  

## Cleanup

```bash
./deploy.sh cleanup
```

For detailed instructions and troubleshooting, see `POSTGRESQL_K8S_MINIO_GUIDE.md`.
