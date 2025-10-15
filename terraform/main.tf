terraform {
  required_providers {
    azurerm = {
      source  = "hashicorp/azurerm"
      version = "~> 4.42.0"
    }
  }

  required_version = ">= 1.1.0"
}

provider "azurerm" {
  features {}

  subscription_id = var.subscription_id
}

# --- Azure Infrastructure with AKS ---

resource "azurerm_resource_group" "rg" {
  name     = "bazant-rg"
  location = var.location
}

# VNet for the AKS cluster
resource "azurerm_virtual_network" "vnet" {
  name                = "${var.resource_group_name_prefix}-vnet"
  address_space       = ["10.0.0.0/16"]
  location            = azurerm_resource_group.rg.location
  resource_group_name = azurerm_resource_group.rg.name
}

# Subnet for AKS cluster
resource "azurerm_subnet" "aks_subnet" {
  name                 = "aks-subnet"
  resource_group_name  = azurerm_resource_group.rg.name
  virtual_network_name = azurerm_virtual_network.vnet.name
  address_prefixes     = ["10.0.1.0/24"]
}

# Create the AKS cluster
resource "azurerm_kubernetes_cluster" "aks_cluster" {
  name                = var.aks_cluster_name
  location            = azurerm_resource_group.rg.location
  resource_group_name = azurerm_resource_group.rg.name
  dns_prefix          = var.aks_cluster_name

  default_node_pool {
    name           = "default"
    node_count     = var.system_node_count
    vm_size        = var.node_vm_size
    vnet_subnet_id = azurerm_subnet.aks_subnet.id
  }

  identity {
    type = "SystemAssigned"
  }

  network_profile {
    network_plugin = "azure"
    service_cidr   = "10.1.0.0/16"
    dns_service_ip = "10.1.0.10"
  }

  kubernetes_version = var.kubernetes_version
}


# --- Azure Container Registry (ACR) ---

resource "azurerm_container_registry" "acr" {
  name                = var.acr_name
  resource_group_name = azurerm_resource_group.rg.name
  location            = azurerm_resource_group.rg.location
  sku                 = "Basic"
  admin_enabled       = false
}

# --- AKS to ACR Integration ---

resource "azurerm_role_assignment" "aks_acr_pull" {
  scope                = azurerm_container_registry.acr.id
  role_definition_name = "AcrPull"
  principal_id         = azurerm_kubernetes_cluster.aks_cluster.kubelet_identity[0].object_id
}

# --- Helm ---
provider "helm" {
  kubernetes = {
    host                   = azurerm_kubernetes_cluster.aks_cluster.kube_config.0.host
    client_certificate     = base64decode(azurerm_kubernetes_cluster.aks_cluster.kube_config.0.client_certificate)
    client_key             = base64decode(azurerm_kubernetes_cluster.aks_cluster.kube_config.0.client_key)
    cluster_ca_certificate = base64decode(azurerm_kubernetes_cluster.aks_cluster.kube_config.0.cluster_ca_certificate)
  }
}

# --- Ingress NGINX Controller ---
resource "helm_release" "ingress-nginx" {
  name             = "ingress-nginx"
  namespace        = "ingress-nginx"
  create_namespace = true
  repository       = "https://kubernetes.github.io/ingress-nginx"
  chart            = "ingress-nginx"

  set = [
    {
      name = "controller.service.externalTrafficPolicy"
      value = "Local"
    },
    {
      name = "tcp.9092"
      value = "default/kafka:9092"
    },
    {
      name = "tcp.29092"
      value = "default/kafka:29092"
    },
    {
      name = "tcp.5432"
      value = "default/postgres:5432"
    }
  ]
}

# --- Azure Function Storage Account ---
resource "azurerm_storage_account" "function_storage" {
  account_replication_type = "LRS"
  account_tier             = "Standard"
  location                 = azurerm_resource_group.rg.location
  name                     = var.storage_account_name
  resource_group_name      = azurerm_resource_group.rg.name
}

# --- Insights for Azure Function ---
resource "azurerm_application_insights" "app_insights" {
  application_type    = "web"
  location            = azurerm_resource_group.rg.location
  name                = "${var.function_app_name}-insights"
  resource_group_name = azurerm_resource_group.rg.name
}

# --- Azure CosmosDB for MongoDB (Serverless) ---
resource "azurerm_cosmosdb_account" "cosmosdb" {
  location            = azurerm_resource_group.rg.location
  name                = var.cosmosdb_account_name
  offer_type          = "Standard"
  resource_group_name = azurerm_resource_group.rg.name
  kind                = "MongoDB"

  mongo_server_version = "7.0"

  capabilities {
    name = "EnableServerless"
  }

  capabilities {
    name = "EnableMongo"
  }

  consistency_policy {
    consistency_level = "Session"
  }

  geo_location {
    location          = azurerm_resource_group.rg.location
    failover_priority = 0
  }
}

# --- Cosmos DB Mongo Database and Collection ---
resource "azurerm_cosmosdb_mongo_database" "mongo-config-service-db" {
  name                = "config-service"
  resource_group_name = azurerm_resource_group.rg.name
  account_name        = azurerm_cosmosdb_account.cosmosdb.name
}

resource "azurerm_cosmosdb_mongo_collection" "mongo_workspaces_collection" {
  name                = "workspaces"
  resource_group_name = azurerm_resource_group.rg.name
  account_name        = azurerm_cosmosdb_account.cosmosdb.name
  database_name       = azurerm_cosmosdb_mongo_database.mongo-config-service-db.name
  shard_key           = "_id"

  index {
    keys   = ["_id"]
    unique = true
  }
}

resource "azurerm_cosmosdb_mongo_collection" "mongo_agents_collection" {
  name                = "agents"
  resource_group_name = azurerm_resource_group.rg.name
  account_name        = azurerm_cosmosdb_account.cosmosdb.name
  database_name       = azurerm_cosmosdb_mongo_database.mongo-config-service-db.name
  shard_key           = "_id"

  index {
    keys   = ["_id"]
    unique = true
  }
}

resource "azurerm_cosmosdb_mongo_collection" "mongo_storage_containers_collection" {
  name                = "storage_containers"
  resource_group_name = azurerm_resource_group.rg.name
  account_name        = azurerm_cosmosdb_account.cosmosdb.name
  database_name       = azurerm_cosmosdb_mongo_database.mongo-config-service-db.name
  shard_key           = "_id"

  index {
    keys   = ["_id"]
    unique = true
  }
}

# --- Azure Service Plan for Azure Function ---
resource "azurerm_service_plan" "service-plan" {
  name                = var.service_plan_name
  resource_group_name = azurerm_resource_group.rg.name
  location            = azurerm_resource_group.rg.location
  sku_name            = "FC1"
  os_type             = "Linux"
}

resource "azurerm_storage_container" "storage-container" {
  name                  = var.storage_container_name
  storage_account_id    = azurerm_storage_account.function_storage.id
  container_access_type = "private"
}

resource "azurerm_storage_container" "tfstate-container" {
  name                  = "tfstate"
  storage_account_id    = azurerm_storage_account.function_storage.id
  container_access_type = "private"
}

resource "azurerm_storage_container" "spoke-container" {
  name                  = "spoke"
  storage_account_id    = azurerm_storage_account.function_storage.id
  container_access_type = "private"
}

# --- Azure Function App (Flex Consumption Plan) ---
resource "azurerm_function_app_flex_consumption" "function_app" {
  location            = azurerm_resource_group.rg.location
  name                = var.function_app_name
  resource_group_name = azurerm_resource_group.rg.name

  runtime_name                = "node"
  runtime_version             = "22"
  service_plan_id             = azurerm_service_plan.service-plan.id
  storage_authentication_type = "StorageAccountConnectionString"
  storage_container_endpoint  = "${azurerm_storage_account.function_storage.primary_blob_endpoint}${azurerm_storage_container.storage-container.name}"
  storage_container_type      = "blobContainer"
  storage_access_key          = azurerm_storage_account.function_storage.primary_access_key
  public_network_access_enabled = false
  virtual_network_subnet_id = azurerm_virtual_network.vnet.id

  app_settings = {
    "AzureWebJobsStorage"                   = azurerm_storage_account.function_storage.primary_connection_string
    "APPLICATIONINSIGHTS_CONNECTION_STRING" = azurerm_application_insights.app_insights.connection_string
    "MONGODB_URI"                           = azurerm_cosmosdb_account.cosmosdb.primary_mongodb_connection_string
  }

  identity {
    type = "SystemAssigned"
  }

  site_config {}
}
