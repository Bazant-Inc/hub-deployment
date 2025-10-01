variable "subscription_id" {
  type = string
  description = "Azure subscription ID, access via 'az account list'"
  default = "525e1271-305c-457f-84b0-93ba16724bbe"
}

variable "resource_group_name_prefix" {
  type        = string
  description = "A prefix for the resource group name."
  default     = "aks-demo-project"
}

variable "location" {
  type        = string
  description = "The Azure region where resources will be created."
  default     = "eastus2"
}

variable "aks_cluster_name" {
  type        = string
  description = "The name for the AKS cluster."
  default     = "test-aks-cluster"
}

variable "acr_name" {
  type = string
  description = "Unique name to ACR (it will be in domain url)."
  default = "acr1for1my1aks1demo1project"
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
