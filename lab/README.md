# PostgreSQL on Kubernetes with MinIO Integration - Lab

## 🎯 Lab Overview

This hands-on lab provides practical experience deploying and operating PostgreSQL on Kubernetes with MinIO for backup storage. Through 8 comprehensive exercises, you'll learn production-ready database management skills.

## 🚀 Quick Start

### Option 1: Interactive Lab (Recommended)
```bash
# Setup and validate environment
./lab_setup.sh

# Start interactive lab exercises
./lab_exercises.sh
```

### Option 2: Self-Paced Learning
```bash
# Read the comprehensive guide
cat LAB_GUIDE.md

# Follow step-by-step instructions manually
```

### Option 3: Quick Deployment
```bash
# For experienced users - deploy everything at once
../deploy.sh

# Run comprehensive tests
../test_integration.sh
```

## 📚 Lab Structure

### Lab Files
- **`LAB_GUIDE.md`** - Comprehensive step-by-step lab guide
- **`lab_setup.sh`** - Environment validation and setup
- **`lab_exercises.sh`** - Interactive guided exercises
- **`README.md`** - This file

### Lab Exercises
1. **Environment Setup** - Validate Kubernetes environment
2. **Namespace & Storage** - Create foundational resources
3. **MinIO Deployment** - Deploy object storage for backups
4. **PostgreSQL Deployment** - Deploy database with StatefulSet
5. **Backup Integration** - Configure automated backup system
6. **Monitoring Setup** - Implement health checks and monitoring
7. **Operational Tasks** - Learn troubleshooting and maintenance
8. **Comprehensive Testing** - Validate the complete system

## 🎓 Learning Objectives

By completing this lab, you will:
- ✅ Deploy PostgreSQL on Kubernetes using StatefulSets
- ✅ Configure MinIO as S3-compatible object storage
- ✅ Set up automated backup and recovery systems
- ✅ Implement monitoring and health checks
- ✅ Perform operational tasks and troubleshooting
- ✅ Apply security best practices
- ✅ Understand disaster recovery procedures

## 📋 Prerequisites

### Required
- Kubernetes cluster (any distribution)
- kubectl configured and connected
- At least 30GB available storage
- Terminal with bash support

### Recommended
- Basic Kubernetes knowledge
- Understanding of PostgreSQL concepts
- Familiarity with command line tools

## 🛠️ Lab Environment Setup

### 1. Validate Prerequisites
```bash
./lab_setup.sh check
```

### 2. Validate Lab Files
```bash
./lab_setup.sh validate
```

### 3. Full Setup
```bash
./lab_setup.sh setup
```

## 🎮 Lab Execution Options

### Interactive Mode (Best for Learning)
```bash
./lab_exercises.sh
```
- Guided step-by-step execution
- Explanations for each command
- Wait for user confirmation
- Built-in validation

### Menu-Driven Mode
```bash
./lab_exercises.sh
# Choose specific exercises from menu
```

### Command Line Mode
```bash
./lab_setup.sh start
```

## 📊 Lab Progress Tracking

### Check Current Status
```bash
# From lab directory
./lab_setup.sh

# From main directory
./deploy.sh status
```

### Validate Deployment
```bash
# Run comprehensive tests
../test_integration.sh
```

## 🔧 Troubleshooting

### Common Issues

**Issue**: kubectl not found
```bash
# Install kubectl or add to PATH
# Verify with: kubectl version --short
```

**Issue**: Cannot connect to cluster
```bash
# Check cluster connection
kubectl cluster-info
```

**Issue**: Insufficient storage
```bash
# Check available storage
kubectl get storageclass
kubectl get pv
```

**Issue**: Pods stuck in Pending
```bash
# Check events and resources
kubectl describe pod <pod-name> -n postgres-minio
```

### Getting Help
1. Check the detailed LAB_GUIDE.md
2. Review pod logs: `kubectl logs -n postgres-minio <pod-name>`
3. Check events: `kubectl get events -n postgres-minio`
4. Run health checks: `kubectl create job -n postgres-minio health-check --from=cronjob/health-check`

## 🧹 Lab Cleanup

### Clean Up Resources
```bash
# Remove all lab resources
../deploy.sh cleanup

# Or manually
kubectl delete namespace postgres-minio
```

### Reset Lab Environment
```bash
./lab_setup.sh cleanup
```

## 📖 Additional Resources

### Documentation
- [Main Project README](../README.md)
- [Detailed Implementation Guide](../POSTGRESQL_K8S_MINIO_GUIDE.md)
- [PostgreSQL Documentation](https://www.postgresql.org/docs/)
- [MinIO Documentation](https://docs.min.io/)
- [Kubernetes Documentation](https://kubernetes.io/docs/)

### Project Files
- `../01-namespace.yaml` - Namespace and storage configuration
- `../02-minio.yaml` - MinIO deployment
- `../03-postgresql.yaml` - PostgreSQL StatefulSet
- `../04-backup-integration.yaml` - Backup system
- `../05-monitoring.yaml` - Monitoring and health checks

## 🎯 Lab Success Criteria

### Completion Checklist
- [ ] All 8 exercises completed successfully
- [ ] PostgreSQL is running and accessible
- [ ] MinIO is deployed and functional
- [ ] Backup system is operational
- [ ] Monitoring is active
- [ ] All tests pass in test_integration.sh

### Skills Validation
- [ ] Can deploy PostgreSQL on Kubernetes
- [ ] Can configure automated backups
- [ ] Can troubleshoot common issues
- [ ] Can perform operational tasks
- [ ] Understands security considerations

## 🏆 Next Steps

After completing this lab:
1. **Production Deployment** - Apply skills to production environment
2. **Advanced Configuration** - Explore PostgreSQL tuning and MinIO clustering
3. **Integration** - Connect applications to your PostgreSQL deployment
4. **Monitoring** - Implement advanced monitoring with Prometheus/Grafana
5. **Automation** - Create CI/CD pipelines for database deployments

## 📞 Support

For issues or questions:
- Review the comprehensive LAB_GUIDE.md
- Check troubleshooting sections
- Examine pod logs and events
- Use the health check system

---

**Ready to start? Run `./lab_setup.sh` to begin your PostgreSQL on Kubernetes journey!** 🚀
