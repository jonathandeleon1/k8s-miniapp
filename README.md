# k8s-miniapp

Simple Nginx demo on Kubernetes.
-- can run apply on k8s and will load both and delete as well. 
-- Exectute minikube service miniapp-service when minikube start is running and will launch website

## Apply
```bash
kubectl apply -k k8s/
# or
kubectl apply -f k8s/deployment.yaml
kubectl apply -f k8s/service.yaml
