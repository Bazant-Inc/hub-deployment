variable "subscription_id" {
  type        = string
  description = "Azure subscription ID, access via 'az account list'"
  default     = "62f5f523-4ada-4249-8bc3-4564ef6ecdd9"
}

variable "resource_group_name_prefix" {
  type        = string
  description = "A prefix for the resource group name."
  default     = "bazant-hub"
}

variable "location" {
  type        = string
  description = "The Azure region where resources will be created."
  default     = "eastus2"
}

variable "aks_cluster_name" {
  type        = string
  description = "The name for the AKS cluster."
  default     = "bazant-aks-cluster"
}

variable "acr_name" {
  type        = string
  description = "Unique name to ACR (it will be in domain url)."
  default     = "devbazantolej"
}

variable "kubernetes_version" {
  type        = string
  description = "The version of Kubernetes to use for the AKS cluster."
  default     = "1.32.6"
}

variable "node_vm_size" {
  type        = string
  description = "Type of VM in Azure."
  default     = "Standard_A2_v2"
}

variable "system_node_count" {
  type        = number
  description = "The number of nodes in the system node pool."
  default     = 2
}

variable "function_app_name" {
  type        = string
  description = "Globally unique name for the Azure Function App"
  default     = "devbazant-function"
}

variable "storage_account_name" {
  type        = string
  description = "Globally unique name for the Storage Account"
  default     = "devbazantfuncstorage"
}

variable "cosmosdb_account_name" {
  type        = string
  description = "Globally unique name for the Cosmos DB account."
  default     = "bazant-mongo-cosmosdb"
}

variable "service_plan_name" {
  type        = string
  description = "Globally unique name of the function's underlying App Service Plan"
  default     = "bazant-service-plan"
}

variable "storage_container_name" {
  type        = string
  description = "Globally unique name of the function's underlying Storage Container"
  default     = "bazant-storage-container"
}
