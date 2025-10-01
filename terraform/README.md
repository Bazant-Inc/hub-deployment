# Automation tools

## Requirements
- Azure CLI - [Link](https://docs.microsoft.com/en-us/cli/azure/install-azure-cli)
- Terraform - [Link](https://learn.hashicorp.com/tutorials/terraform/install-cli)
- kubectl - [Link](https://kubernetes.io/docs/tasks/tools/install-kubectl/)

## Setup
```bash
terraform init
```
```bash
terraform plan
terraform apply
```
Login to ACR
```bash
az acr login --name <your-acr-name>
```
(Optional backup plan for access denied)
```bash
# Get the resource ID of your ACR (replace <your-acr-name> with the actual name)
ACR_ID=$(az acr show --name <your-acr-name> --query "id" --output tsv)

# Assign the 'AcrPush' role to your currently signed-in Azure user
az role assignment create --assignee $(az ad signed-in-user show --query id -o tsv) --scope $ACR_ID --role "AcrPush"
```

Tag docker image (ex. frontend) (acr_login_server must be in tag name before image name)
```bash
docker tag frontend-test:1.0 <acr_login_server>/frontend-test:1.0
```

Connect to AKS cluster
```bash
az aks get-credentials --resource-group <resource-group-name> --name <cluster-name>
```

Apply manifest (ex. frontend)
```bash
kubectl apply -f frontend.yaml
```

Verify pods
```bash
kubectl get pods
```

Check services
```bash
kubectl get services
```

## Cleaning
```bash
kubectl delete -f frontend.yaml
kubectl delete -f backend.yaml
```
```bash
terraform destroy
```