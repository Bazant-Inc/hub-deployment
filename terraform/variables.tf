variable "subscription_id" {
  type        = string
  description = "Azure subscription ID, access via 'az account list'"
  default     = "cc129243-68aa-4a93-921b-61dc59da94cb"
}

variable "resource_group_name" {
  type        = string
  description = "Resource group name."
  default     = "bazant-rg"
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
  default     = "bazantacr"
}

variable "kubernetes_version" {
  type        = string
  description = "The version of Kubernetes to use for the AKS cluster."
  default     = "1.36.0"
}

variable "node_vm_size" {
  type        = string
  description = "Type of VM in Azure."
  default     = "Standard_D2s_v3"
}

variable "system_node_count" {
  type        = number
  description = "The number of nodes in the system node pool."
  default     = 1
}

variable "function_app_name" {
  type        = string
  description = "Globally unique name for the Azure Function App"
  default     = "devbazantfuncfunctionne"
}

variable "storage_account_name" {
  type        = string
  description = "Globally unique name for the Storage Account"
  default     = "bazantfuncstorage"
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
