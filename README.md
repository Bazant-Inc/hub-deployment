# Hub Deployment

Two directories

- **/terraform**: files to set up the hub infrastructure on Azure (resource group, Kubernetes cluster, ACR, function,
  VNETs etc.)
- **/kubernetes**: specs for all apps running in the AKS

## Requirements

- Azure CLI - [Link](https://docs.microsoft.com/en-us/cli/azure/install-azure-cli)
- Azure Developer CLI - [Link](https://learn.microsoft.com/en-us/azure/developer/azure-developer-cli/install-azd)
- Terraform - [Link](https://learn.hashicorp.com/tutorials/terraform/install-cli)
- kubectl - [Link](https://kubernetes.io/docs/tasks/tools/install-kubectl/)
- minikube (running the Kubernetes stuff locally) - [Link](https://minikube.sigs.k8s.io/docs/start/)

You also need Azure Function Core Tools - to get them you need to run `npm install -g azure-functions-core-tools@4`.
Then run `func` to ensure everything works properly.

## Steps (Azure infrastructure)

1. Make sure you're logged in to Azure CLI - `az login`
2. Run `az account list`, select the subscription for which you want all the resources to be created for and copy its "
   id"
3. Go to ./terraform/variables.tf, find the "subscription_id" variable and replace its default field with the copied
   subscription id
4. In the terraform directory run `terraform init`, then `terraform plan`
5. After verifying everything is OK, run `terraform apply`, then type in "Yes" when prompted to do so.
6. Wait, this will take a while.
7. After terraform has done its thing it will spit out necessary variables - note them somewhere, they'll be useful.
8. Run `az aks get-credentials --resource-group <resource-group-name> --name <cluster-name>`. From now on `kubectl`
   commands will work with the AKS cluster.

## Steps (minikube)

```bash
minikube start
minikube addons enable dashboard
minikube addons enable registry
```

## Deploying to the running function app

Go to configuration-service repository and run `func azure functionapp publish bazant-function`. If the command lists
all functions with the URLs, then everything went well. You can later put the base URL in the configmap for the Azure
deployment.

## Deploying apps to Kubernetes

Before you deploy, you need to add a secret:

```shell
kubectl create secret generic service-secret \
  --from-literal=POSTGRES_USER=postgres \
  --from-literal=POSTGRES_PASSWORD=postgres
```

If you're doing it locally with minikube, you need to build all necessary non-public images and load them to minikube
registry with `minikube load <image-tag>`.

If you're deploying it to AKS, you need to add another secret for dockerhub login so that it's able to pull private
images:

```shell
kubectl create secret docker-registry docker-secret \
  --docker-server=https://index.docker.io/v1/ \
  --docker-username=dockerhub-username \
  --docker-password=dockerhub-password-or-token \
  --docker-email=email@example.com
```

Then:

1. Login to ACR with `az acr login --name <acr-name>`
2. Tag any of your images you want to run in AKS - `docker tag <image>:<tag> <acr-name>/<image>:<label>`, then push it
   with `docker push <acr-name>/<image>:<tag>`

After those steps, you can deploy all necessary apps/images with a single command. For local deployment with minikube:
`kubectl apply -f /env/local`. For AKS deployment: `kubectl apply -f /env/azure`.

## Clearing

If there's anything running in the Kubernetes cluster, run `kubectl delete -k /env/azure` to get rid of it.

Then run `terraform destroy`. This could take a while.

CAUTION - sometimes the terraform command runs for 10+ minutes and end with an error message like so:

```text
Error: deleting Resource Group "bazant-rg": the Resource Group still contains Resources.
```

It's almost never anything that could clear your account, but just in case this happens, go to Azure Portal and remove
any remaining resource groups manually, it should work.

Locally run `kubectl delete -k /env/local`, then `minikube delete --all`.