output "hub_vnet_name" {
  value = azurerm_virtual_network.vnet.name
}

output "hub_vnet_id" {
  value = azurerm_virtual_network.vnet.id
}

output "hub_location" {
  value = azurerm_resource_group.rg.location
}

output "acr_id" {
  value = azurerm_container_registry.acr.id
}

output "dns_zone_name" {
  value = azurerm_private_dns_zone.dns_zone.name
}

output "acr_login_server" {
  value = azurerm_container_registry.acr.login_server
}

# --- CURRENTLY OFF ---
# output "builder_identity_client_id" {
#   description = "The Client ID for the k8s builder User-Assigned Identity."
#   value       = azurerm_user_assigned_identity.builder_identity.client_id
# }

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
  value = "https://${azurerm_function_app_flex_consumption.function_app.default_hostname}"
}

output "mongo_connection_str" {
  value = azurerm_cosmosdb_account.cosmosdb.primary_mongodb_connection_string
  sensitive = true
}

output "ingress_domain" {
  value = azurerm_public_ip.nginx_ingress_ip.fqdn
}