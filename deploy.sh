#!/bin/bash

set -e

scripts_dir="./scripts"

echo "Loading all helper functions from $scripts_dir..."
for f in "$scripts_dir"/*.sh; do
  if [[ -f "$f" ]]; then
    echo "Sourcing $f..."
    source "$f"
  fi
done

echo ""

# ----------------------------------------------------

if ! command -v perl >/dev/null 2>&1; then
    echo "Error: Perl could not be found" >&2
    exit 1
fi

if ! command -v az >/dev/null 2>&1
then
    echo "Error: Azure CLI could not be found"
    exit 1
fi

if ! command -v terraform >/dev/null 2>&1
then
    echo "Error: Terraform CLI could not be found" >&2
    exit 1
fi

if ! command -v kubectl >/dev/null 2>&1
then
    echo "Error: Kubernetes CLI could not be found" >&2
    exit 1
fi

if ! command -v func >/dev/null 2>&1
then
    echo "Error: Azure Function Core Tools could not be found" >&2
    exit 1
fi

# ----------------------------------------------------

if ! docker info > /dev/null 2>&1; then
    echo "Error: Docker is not running or you lack permissions." >&2
    exit 1
fi

docker pull hello-world
docker tag hello-world bazantinc/bazant:auth-test

if ! docker push bazantinc/bazant:auth-test > /dev/null 2>&1; then
  echo "Error: Not logged in to private Docker registry." >&2
  exit 1
fi

# ----------------------------------------------------

env_file=".env"
echo "Sourcing $env_file file..."

if [[ ! -f "$env_file" ]]; then
    echo "Error: env file not found at $env_file" >&2
    exit 1
fi

echo "Loading variables from $env_file..."
while IFS= read -r line; do

    if [[ -z "$line" || "$line" =~ ^\s*# ]]; then
        echo "$line"
        continue
    fi

    # shellcheck disable=SC2163
    export "$line"
done < "$env_file"

echo "Checking if variables are set in $env_file..."
if ! check_vars "DOCKER_USERNAME" "DOCKER_EMAIL" "DOCKER_PASSWORD"; then
  echo "Error: One or more required variables are missing" >&2
  exit 1
fi
echo "Variables set"

echo "Checking if secrets are set in secrets.yml file..."
if ! check_secrets; then
  echo "Error: Some secrets are not set" >&2
  exit 1
fi
echo "Secrets set"
echo ""

# ----------------------------------------------------

echo "Creating temp dir"
temp_dir=$(mktemp -d ./tmp.XXXXXX)
trap 'echo "Script exiting. Cleaning up temp directory..."; rm -rf "$temp_dir"' EXIT SIGINT SIGHUP SIGTERM
echo ""

# ----------------------------------------------------

echo "Retrieving subscription id from Azure..."
tenant_names=()
subscription_ids=()

while IFS= read -r name; do
    tenant_names+=("$name")
done < <(az account list --query "[].tenantDisplayName" -o tsv)

while IFS= read -r id; do
    subscription_ids+=("$id")
done < <(az account list --query "[].id" -o tsv)

num_subscriptions="${#subscription_ids[@]}"

if [ "$num_subscriptions" -eq 0 ]; then
    printf "No subscriptions found. Please log in with 'az login'\n" >&2
    exit 1
fi

if [ "$num_subscriptions" -eq 1 ]; then
    echo "Found only one subscription: ${tenant_names[0]}"
    selected_sub_id="${subscription_ids[0]}"
else
    echo "Please select the subscription to activate"

    for i in "${!tenant_names[@]}"; do
        printf "  %d) %s\n" "$((i + 1))" "${tenant_names[$i]}"
    done

    while true; do
        read -rp "Enter number (1-$num_subscriptions): " choice
        if [[ "$choice" =~ ^[0-9]+$ ]] && [ "$choice" -ge 1 ] && [ "$choice" -le "$num_subscriptions" ]; then
            selected_index=$((choice - 1))
            selected_sub_id="${subscription_ids[$selected_index]}"
            break
        else
            printf "Invalid input. Please enter a number between 1 and %s\n" "$num_subscriptions"
        fi
    done
fi

echo "Persisting subscription ID to terraform.tfvars..."

cat <<EOF > ./terraform/terraform.tfvars
subscription_id = "$selected_sub_id"
EOF

# ----------------------------------------------------

cd terraform

if [ ! -d ".terraform" ]; then
  printf "'.terraform' directory not found. Running terraform init...\n"
  terraform init
fi

echo ""
echo "Applying terraform changes..."
terraform apply
echo ""
cd ..

# ----------------------------------------------------

echo ""
echo "Filling ConfigMap with necessary values..."
acr_login_server=$(get_tf_output "acr_login_server")
config_service_url=$(get_tf_output "function_app_hostname")
rg_name=$(get_tf_output "resource_group_name")
aks_cluster_name=$(get_tf_output "aks_cluster_name")
# builder_mgid=$(get_tf_output "builder_identity_client_id")

replace_kube_env "env/azure/configmap.yaml" "ACR_LOGIN_SERVER" "$acr_login_server"
replace_kube_env "env/azure/configmap.yaml" "CONFIG_SERVICE_URL" "$config_service_url"

# ----------------------------------------------------
# !! This section is still not properly working !!

# echo "Filling acr-job with acr name values..."
# sed -E -i "s|(\"registryName\":\s*\").*(\")|\1${acr_login_server}\2|" kubernetes/apps/jobs/acr-job.yaml
# sed -E -i "s|(azure.workload.identity/client-id:\s*\").*(\")|\1${builder_mgid}\2|" kubernetes/apps/jobs/acr-job.yaml
# sed -E -i "s|(image:\s*)[^/]+(/acr-builder-job:latest)|\1${acr_login_server}\2|" kubernetes/apps/jobs/acr-job.yaml

# echo "Creating federation link of builder-id to AKS..."
# aks_issuer=$(az aks show --resource-group $rg_name --name $aks_cluster_name --query "oidcIssuerProfile.issuerUrl" --output tsv)

# az identity federated-credential create \
#   --name "k8s-builder-federation" \
#   --identity-name "k8s-builder-identity" \
#   --resource-group "$rg_name" \
#   --issuer "$aks_issuer" \
#   --subject "system:serviceaccount:default:acr-builder-sa" \
#   --audience "api://AzureADTokenExchange"

# ----------------------------------------------------

# echo "Building and pushing acr-job image to ACR..."
# host_ip=$(curl ifconfig.me)
# az acr network-rule add --name $acr_login_server --ip-address $host_ip
# sleep 3
# az acr login --name $acr_login_server
# docker build -t $acr_login_server/acr-job:latest jobs/acr-job
# docker push $acr_login_server/acr-job:latest
# az acr network-rule remove --name $acr_login_server --ip-address $host_ip

# Docker way
# docker build -t bazantinc/bazant:acr-job jobs/acr-job
# docker push bazantinc/bazant:acr-job

# ----------------------------------------------------

mongo_conn_str=$(get_tf_output "mongo_connection_str")
storage_acc_name=$(get_tf_var "storage_account_name")

if [[ "$OSTYPE" == "darwin"* ]]; then
    sas_end=$(date -u -v+1y '+%Y-%m-%dT%H:%MZ')
else
    sas_end=$(date -u -d "1 year" '+%Y-%m-%dT%H:%MZ')
fi
tfstate_sas=$(az storage container generate-sas -n tfstate --account-name "$storage_acc_name" --permissions r --expiry "$sas_end" --https-only -o tsv)
spoke_sas=$(az storage container generate-sas -n spoke --account-name "$storage_acc_name" --permissions r --expiry "$sas_end" --https-only -o tsv)

echo "Generated SAS tokens for storage containers"

echo ""
echo "Populating Mongo/storage k8s secrets..."
replace_kube_env "apps/secrets.yaml" "MONGO_URI" "$mongo_conn_str"
replace_kube_env "apps/secrets.yaml" "STORAGE_ACC" "$storage_acc_name"
replace_kube_env "apps/secrets.yaml" "TFSTATE_SAS" "$tfstate_sas"
replace_kube_env "apps/secrets.yaml" "SPOKE_SAS" "$spoke_sas"
echo "Secrets populated!"

# ----------------------------------------------------

echo ""
echo "Building and pushing mongo-job container..."
docker buildx create --use --name multiarch-builder --driver docker-container 2>/dev/null || true
docker buildx build --platform linux/amd64 --tag bazantinc/bazant:mongo-job --push jobs/mongo-job

# ----------------------------------------------------

echo ""
echo "Connecting to Kubernetes cluster..."
resource_group=$(get_tf_var "resource_group_name")
aks_cluster_name=$(get_tf_var "aks_cluster_name")
az aks get-credentials --resource-group "$resource_group" --name "$aks_cluster_name"

echo ""
echo "Creating docker secrets in Kubernetes..."
kubectl create secret docker-registry docker-secret \
  "--docker-server=https://index.docker.io/v1/" \
  "--docker-username=$DOCKER_USERNAME" \
  "--docker-password=$DOCKER_PASSWORD" \
  "--docker-email=$DOCKER_EMAIL" \
  --dry-run=client -o yaml | kubectl apply -f -
echo "Docker - ok"

echo ""
echo "Setting up Kubernetes cert manager"
kubectl apply -f https://github.com/cert-manager/cert-manager/releases/download/v1.19.1/cert-manager.yaml

echo ""
echo "Waiting for cert-manager to be ready..."
kubectl wait --namespace cert-manager \
  --for=condition=available deployment/cert-manager-webhook \
  --timeout=120s

echo ""
echo "Setting up Kubernetes Strimzi operator"
kubectl create namespace kafka --dry-run=client -o yaml | kubectl apply -f -
kubectl apply --server-side -f 'https://strimzi.io/install/latest?namespace=kafka' -n kafka

echo ""
echo "Setting up Kubernetes cluster..."
cd kubernetes
kubectl apply -k env/azure
cd ..
echo "Kubernetes cluster up and running!"

# ----------------------------------------------------

echo ""
echo "Deploying Azure Function..."
function_name=$(get_tf_var "function_app_name")
deploy_config_service "$temp_dir" "$function_name"

echo ""
echo "Uploading necessary files to Storage Account..."
storage_push_files "$temp_dir" "$storage_acc_name"

# ----------------------------------------------------

echo ""
echo "Pushing Orchestrator to ACR..."
deploy_orchestrator_to_acr "$temp_dir" "$acr_login_server"

# ----------------------------------------------------

echo ""
echo "Finished"
