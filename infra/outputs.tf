output "resource_group_name" {
  description = "Nombre del resource group."
  value       = azurerm_resource_group.main.name
}

output "container_app_name" {
  description = "Nombre de la Container App."
  value       = azurerm_container_app.main.name
}

output "container_app_fqdn" {
  description = "FQDN público de la Container App."
  value       = azurerm_container_app.main.ingress[0].fqdn
}

output "container_app_url" {
  description = "URL base HTTPS de la API."
  value       = "https://${azurerm_container_app.main.ingress[0].fqdn}"
}

output "healthz_url" {
  description = "URL del endpoint de salud."
  value       = "https://${azurerm_container_app.main.ingress[0].fqdn}/healthz"
}

output "metrics_url" {
  description = "URL del endpoint de métricas Prometheus."
  value       = "https://${azurerm_container_app.main.ingress[0].fqdn}/metrics"
}

output "secret_check_url" {
  description = "URL del endpoint para validar la carga del secreto."
  value       = "https://${azurerm_container_app.main.ingress[0].fqdn}/secret-check"
}

output "key_vault_name" {
  description = "Nombre del Key Vault."
  value       = azurerm_key_vault.main.name
}

output "key_vault_uri" {
  description = "URI del Key Vault."
  value       = azurerm_key_vault.main.vault_uri
}
