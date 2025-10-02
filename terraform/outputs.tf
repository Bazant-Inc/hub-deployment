output "resource_group_name" {
  value = azurerm_resource_group.rg.name
}

output "aks_cluster_name" {
  value = azurerm_kubernetes_cluster.aks_cluster.name
}

output "kube_config_raw" {
  description = "Raw Kubeconfig content for the AKS cluster. Use with kubectl."
  value       = azurerm_kubernetes_cluster.aks_cluster.kube_config_raw
  sensitive   = true
}

output "function_app_name" {
  value = azurerm_function_app_flex_consumption.function_app.name
}

output "function_app_hostname" {
  value = azurerm_function_app_flex_consumption.function_app.default_hostname
}