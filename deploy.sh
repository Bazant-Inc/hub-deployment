#!/bin/bash

set -e

SCRIPTS_DIR="./scripts"

echo "Loading all helper functions from $SCRIPTS_DIR..."
for f in "$SCRIPTS_DIR"/*.sh; do
  if [[ -f "$f" ]]; then
    echo "Sourcing $f..."
    source "$f"
  fi
done

# ----------------------------------------------------

if ! command -v az >/dev/null 2>&1
then
    echo "Azure CLI could not be found"
    exit 1
fi

if ! command -v terraform >/dev/null 2>&1
then
    echo "Terraform CLI could not be found"
    exit 1
fi

if ! command -v kubectl >/dev/null 2>&1
then
    echo "Kubernetes CLI could not be found"
    exit 1
fi

# ----------------------------------------------------

echo "Loading variables from env ..."
ENV_FILE=".env"

if [[ ! -f "$ENV_FILE" ]]; then
    echo "Error: .env file not found at $ENV_FILE" >&2
    exit 1
fi

# ----------------------------------------------------

echo "Loading variables from $ENV_FILE..."
while IFS= read -r line; do

    if [[ -z "$line" || "$line" =~ ^\s*# ]]; then
        echo $line
        continue
    fi
    
    export "$line"
done < "$ENV_FILE"

echo "Checking if variables are set in env file..."
if ! check_vars "DOCKER_USERNAME" "DOCKER_EMAIL" "DOCKER_PASSWORD"; then
  echo "One or more required variables are missing. Exiting."
  exit 1
fi
echo "Variables set"

echo "Checking if secrets are set in secrets.yml file..."
if ! check_secrets; then
  echo "Some secrets are not set"
  exit 1
fi
echo "Secrets set"

# ----------------------------------------------------

echo "Creating temp dir"
TEMP_DIR=$(mktemp -d ./tmp.XXXXXX)
trap 'echo "Script exiting. Cleaning up temp directory..."; rm -rf "$TEMP_DIR"' EXIT

# ----------------------------------------------------

echo "Retreiving subscription id from Azure..."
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
    echo -e "No subscriptions found. Please log in with 'az login'"
    exit 1
fi

if [ "$num_subscriptions" -eq 1 ]; then
    echo "Found only one subscription: ${tenant_names[0]}"
    selected_sub_id="${subscription_ids[0]}"
else
    echo -e "Please select the subscription to activate"

    for i in "${!tenant_names[@]}"; do
        printf "  %d) %s\n" "$((i + 1))" "${tenant_names[$i]}"
    done

    while true; do
        read -p "Enter number (1-$num_subscriptions): " choice
        if [[ "$choice" =~ ^[0-9]+$ ]] && [ "$choice" -ge 1 ] && [ "$choice" -le "$num_subscriptions" ]; then
            selected_index=$((choice - 1))
            selected_sub_id="${subscription_ids[$selected_index]}"
            break
        else
            echo -e "Invalid input. Please enter a number between 1 and $num_subscriptions"
        fi
    done
fi

echo "Target subscription id: $selected_sub_id"
sed -i '/variable "subscription_id"/,/\}/s/^\(\s*default\s*=\s*\)".*"/\1"'"$selected_sub_id"'"/' ./terraform/variables.tf

# ----------------------------------------------------

echo "Displaying plan for terraform"
cd terraform
terraform plan
read -r run_terraform

case "$run_terraform" in
    [yY][eE][sS]|[yY]|[oO][kK])
        echo "✅ OK, proceeding..."
        ;;
    *)
        echo "Operation cancelled, exiting..."
        exit 1
        ;;
esac

echo "Creating infrastructure..."
terraform apply

# ----------------------------------------------------

echo "Connecting to Kubernetes cluster..."
resource_group=$(echo "var.resource_group_name" | terraform console | tr -d '"')
aks_cluster_name=$(echo "var.aks_cluster_name" | terraform console | tr -d '"')
az aks get-credentials --resource-group $resource_group --name $aks_cluster_name


echo "Creating docker secrets in Kubernetes..."
kubectl create secret docker-registry docker-secret \
  "--docker-server=https://index.docker.io/v1/" \
  "--docker-username=$DOCKER_USERNAME" \
  "--docker-password=$DOCKER_PASSWORD" \
  "--docker-email=$DOCKER_EMAIL"
echo "Docker - ok"


echo "Running Kubernetes cluster..."
kubectl apply -f /env/azure.

# ----------------------------------------------------

echo "Deploying Azure Function..."
function_name=$(echo "var.function_app_name" | terraform console | tr -d '"') #TODO: move to func
deploy_config_service $TEMP_DIR $function_name

echo "Uploading necessary files to Storage Account..."
storage_acc_name=$(echo "var.storage_account_name" | terraform console | tr -d '"') #TODO: move to func
storage_push_files $TEMP_DIR $storage_acc_name

echo "Finished"
