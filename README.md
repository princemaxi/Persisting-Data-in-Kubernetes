# 📦 Persisting Data in Kubernetes (EKS)

## 🚀 Project Overview

This project demonstrates how to implement data persistence in Kubernetes using:

- Ephemeral volumes (default behavior)
- AWS Elastic Block Store (EBS) volumes
- Persistent Volumes (PV) and Persistent Volume Claims (PVC)
- ConfigMaps for configuration persistence

It highlights the evolution from manual storage management to dynamic, cloud-native storage provisioning using Kubernetes best practices.

## 🎯 Objectives
- Understand Kubernetes storage concepts
- Deploy applications with and without persistence
- Use AWS EBS volumes for persistent storage
- Implement Persistent Volumes and Persistent Volume Claims
- Dynamically provision storage using StorageClasses
- Use ConfigMaps for configuration persistence
- Demonstrate real-world DevOps storage workflows

## 🏗️ Architecture Overview

The project is deployed on an Amazon EKS cluster and includes:

- Kubernetes cluster (EKS)
- Worker nodes (EC2 instances)
- AWS Elastic Block Store (EBS) for persistent storage
- Kubernetes objects:
  - Deployments
  - Pods
  - PersistentVolume (PV)
  - PersistentVolumeClaim (PVC)
  - ConfigMap

## 🧩 Stage 1: Deploying Stateless Nginx Application
Kubernetes pods are stateless by default. In this stage, we deploy an Nginx application without any persistent storage.

### Create a basic deployment:
```bash
cat <<EOF | tee nginx-deployment.yaml
apiVersion: apps/v1
kind: Deployment
metadata:
  name: nginx-deployment
spec:
  replicas: 3
  selector:
    matchLabels:
      app: nginx
  template:
    metadata:
      labels:
        app: nginx
    spec:
      containers:
      - name: nginx
        image: nginx:latest
        ports:
        - containerPort: 80
EOF
```
![alt text](/images/2.png)
### Apply it:
```bash
kubectl apply -f nginx-deployment.yaml
```

### 🔍 Verify:
```bash
kubectl get pods
kubectl logs <pod-name>
```

![alt text](/images/3.png)

**Exec into a pod:**
```bash
kubectl exec -it <pod-name> -- bash
cd /etc/nginx/conf.d
ls
```
![alt text](/images/4.png)

### Outcome
- Application runs successfully
- Data is ephemeral
- Any changes inside the container are lost when the pod restarts

## 🧩 Stage 2: Using AWS EBS Volume (Manual Persistence)
We manually create an AWS EBS volume and attach it to the Kubernetes pod.

Steps
### 1. Identify Node and Availability Zone
```bash
kubectl get pod <pod-name> -o wide
kubectl describe node <node-name>
```
Look for:
```
topology.kubernetes.io/zone=...
```
![alt text](/images/5.png)


### 2. Create EBS Volume
- Go to AWS EC2 Console
- Create a volume in the same Availability Zone as the node
- Copy the Volume ID
![alt text](/images/6.png)

### 3. Update Deployment with EBS Volume
```yaml
cat <<EOF | tee nginx-ebs.yaml
apiVersion: apps/v1
kind: Deployment
metadata:
  name: nginx-deployment
spec:
  replicas: 1
  selector:
    matchLabels:
      app: nginx
  template:
    metadata:
      labels:
        app: nginx
    spec:
      containers:
      - name: nginx
        image: nginx:latest
        ports:
        - containerPort: 80
        volumeMounts:
        - name: nginx-volume
          mountPath: /usr/share/nginx/
      volumes:
      - name: nginx-volume
        awsElasticBlockStore:
          volumeID: "<YOUR-VOLUME-ID>"
          fsType: ext4
EOF
```
![alt text](/images/7.png)

### 4. Apply Deployment
```bash
kubectl apply -f nginx-ebs.yaml
```
![alt text](/images/8.png)

### Outcome
- Volume is attached to the pod
- Data persists across pod restarts
- However, storage provisioning is manual and not scalable

### ⚠️ Limitations of EBS Direct Mount
- Manual volume creation required
- Must match Availability Zone
- Only supports single-node mounting
- Not DevOps-friendly for large-scale systems

## 🧩 Stage 3: Persistent Volumes (PV) & Persistent Volume Claims (PVC)
Kubernetes introduces abstraction using PV and PVC to automate storage management.

### 3.1 Create PersistentVolumeClaim (PVC)
```bash
cat <<EOF | tee pvc.yaml
apiVersion: v1
kind: PersistentVolumeClaim
metadata:
  name: nginx-pvc
spec:
  accessModes:
    - ReadWriteOnce
  resources:
    requests:
      storage: 2Gi
  storageClassName: gp3
EOF
```

Apply:
```bash
kubectl apply -f pvc.yaml
```

### 3.2 Verify PVC Status
```bash
kubectl get pvc
```

Expected state:
```bash
Pending → Bound
```

![alt text](/images/10.png)

### 3.3 Attach PVC to Deployment
```bash
cat <<EOF | tee nginx-pvc-deployment.yaml
apiVersion: apps/v1
kind: Deployment
metadata:
  name: nginx-deployment
spec:
  replicas: 1
  selector:
    matchLabels:
      app: nginx
  template:
    metadata:
      labels:
        app: nginx
    spec:
      containers:
      - name: nginx
        image: nginx:latest
        ports:
        - containerPort: 80
        volumeMounts:
        - name: nginx-storage
          mountPath: /tmp/data
      volumes:
      - name: nginx-storage
        persistentVolumeClaim:
          claimName: nginx-pvc
EOF
```

Apply:
```bash
kubectl apply -f nginx-pvc-deployment.yaml
```
![alt text](/images/11.png)
![alt text](/images/12.png)

### Outcome
- Kubernetes dynamically provisions a PersistentVolume
- PVC binds to the PV automatically
- Storage persists independently of the pod lifecycle

### 🧪 Test Persistence
```bash
kubectl exec -it <pod-name> -- bash
cd /tmp/data
echo "Hello DevOps" > test.txt
```
Restart pod:
```bash
kubectl delete pod <pod-name>
```

Check again:
```bash
cat /tmp/data/test.txt
```
✅ File still exists → SUCCESS

![alt text](/images/13.png)

## 🧩 Stage 4: ConfigMap for Configuration Persistence
ConfigMaps are used to store non-sensitive configuration data such as application settings or static files.

### 4.1 Create ConfigMap

```bash
cat <<EOF | tee configmap.yaml
apiVersion: v1
kind: ConfigMap
metadata:
  name: nginx-config
data:
  index.html: |
    <h1>Welcome to DevOps World 🚀</h1>
EOF
```

Apply:
```bash
kubectl apply -f configmap.yaml
```
![alt text](/images/14.png)

### 4.2 Mount ConfigMap
```bash
cat <<EOF | tee nginx-configmap-deploy.yaml
apiVersion: apps/v1
kind: Deployment
metadata:
  name: nginx-deployment
spec:
  replicas: 1
  selector:
    matchLabels:
      app: nginx
  template:
    metadata:
      labels:
        app: nginx
    spec:
      containers:
      - name: nginx
        image: nginx:latest
        volumeMounts:
        - name: config
          mountPath: /usr/share/nginx/html
      volumes:
      - name: config
        configMap:
          name: nginx-config
EOF
```

![alt text](/images/15.png)

Apply:
```bash
kubectl apply -f nginx-configmap-deploy.yaml
```

### 🧪 Test

**Port-forward:**
```bash
kubectl port-forward <pod-name> 8080:80
```
![alt text](/images/16.png)

**Open browser:**
```bash
http://localhost:8080
```
![alt text](/images/17.png)

### Outcome
- ConfigMap data is mounted as a file
- Nginx serves content from ConfigMap
- Changes to ConfigMap are reflected in pods after restart (or automatically in some cases)

### 🧪 Update ConfigMap
```bash
kubectl edit configmap nginx-config
```
Modify HTML content and save.

![alt text](/images/18.png)

Restart deployment:
```bash
kubectl rollout restart deployment nginx-deployment
```
![alt text](/images/19.png)

Verify updates via browser or curl.

![alt text](/images/20.png)

## 🔁 Lifecycle Summary
| Resource   | Scope        | Persistence | Use Case            |
| ---------- | ------------ | ----------- | ------------------- |
| Pod        | Ephemeral    | No          | Temporary workloads |
| EBS Volume | External     | Yes         | Manual storage      |
| PV         | Cluster-wide | Yes         | Storage abstraction |
| PVC        | Namespace    | Yes         | Storage request     |
| ConfigMap  | Namespace    | Yes         | Configuration data  |

## ⚙️ Key Concepts Learned
- Kubernetes is stateless by default
- Volumes enable data persistence within pods
- EBS provides block storage for AWS workloads
- PV and PVC abstract storage provisioning
- StorageClasses enable dynamic provisioning
- ConfigMaps manage non-sensitive configuration data
- Storage Object lifecycle is independent of pods

## ⚠️ Important Notes
- PVCs must match StorageClass and access modes
- EBS volumes must be in the same Availability Zone as the node
- Mounting a volume can overwrite existing container data
- PVs are cluster-wide, PVCs are namespace-scoped
- Dynamic provisioning requires a StorageClass

## 📌 Conclusion

This project demonstrates a complete progression from:

- Stateless containers → Manual persistence → Dynamic storage provisioning

It reflects real-world Kubernetes storage patterns and best practices used in production-grade systems.

## 🛠️ Technologies Used
- Kubernetes (EKS)
- AWS EC2 & EBS
- kubectl
- YAML manifests

## 📚 Future Improvements
- Implement StatefulSets for database workloads
- Add Helm charts for deployment automation
- Integrate CI/CD pipeline
- Use encrypted storage (KMS-backed EBS)
- Implement backup and disaster recovery strategies