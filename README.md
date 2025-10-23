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

## Azure ServicePrincipal commands
```bash
az ad sp create-for-rbac \
    --name "AutomationServicePrincipal" \
    --role Contributor \
    --scopes /subscriptions/<SUBSCRIPTION_ID>

# Grant the permission to change permissions (needed for acr)
az role assignment create \
    --assignee-object-id "1c370deb-baa1-41de-a633-222a57c1ce18" \
    --role "User Access Administrator" \
    --scope "/subscriptions/$SUB_ID/resourceGroups/bazant-rg"
```

Pipe to delete old ones
```bash
az ad sp list --display-name "AutomationServicePrincipal" --query "[].appId" --output tsv | xargs -I {} az ad sp delete --id {}
```

Show all with that name
```bash
az ad sp list --display-name "AutomationServicePrincipal" --query "[].appId" --output tsv
```

Reset
```bash
az ad sp credential reset --id "<id-placeholder>"
```
Delete
```bash
az ad sp delete --id ""
```

## Automatically steps (script)


1. Fill .env file (**Remember to have one empty line in .env!!**)
2. Fill kubernetes/apps/secrets.yaml file
3. Set properly config service address in kubernetes/env/azure/configmap.yaml
4. Give proper permissions to script
```bash
chmod +x deploy.sh
```
5. Run script
```bash
./deploy.sh
```
6. Insert documents to CosmoDB
```json
{
  "container_name": "tfstate",
  "account_name": "<name>",
  "sas_token": ""
}
```
```json
{
  "container_name": "spoke",
  "account_name": "<name>",
  "sas_token": ""
}
```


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

```shell
minikube start
minikube addons enable dashboard
minikube addons enable registry
```

## Deploying to the running function app

Go to configuration-service repository and run these commands:
```shell
npm i
npm run publish -- <func-name>
```
If the command lists all functions with the URLs, then everything went well. You can later put the base URL in the configmap for the Azure
deployment.

## Deploying apps to Kubernetes

Before you deploy, you need to add a secret in order to be able to pull all images from the private docker registry:

```shell
kubectl create secret docker-registry docker-secret \
  --docker-server=https://index.docker.io/v1/ \
  --docker-username=dockerhub-username \
  --docker-password=dockerhub-password-or-token \
  --docker-email=email@example.com
```

You also have to enter all empty secrets in the secrets.yaml file. After those steps, you can deploy all necessary
apps/images with a single command. For local deployment with minikube:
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