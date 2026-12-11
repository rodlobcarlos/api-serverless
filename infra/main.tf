locals {
  # Nombres simples y consistentes para un proyecto junior/portfolio.
  name_prefix         = lower(replace("${var.project_name}-${var.environment}", "_", "-"))
  resource_group_name = "rg-${local.name_prefix}"
  log_analytics_name  = "log-${local.name_prefix}"
  cae_name            = "cae-${local.name_prefix}"
  app_name            = "ca-${local.name_prefix}"
  identity_name       = "id-${local.name_prefix}"

  # Configuración fija para mantener el ejemplo fácil de entender.
  min_replicas = 0 # Escala a cero: serverless (ahorra recursos cuando no hay tráfico).
  max_replicas = 1

  tags = {
    project     = var.project_name
    environment = var.environment
    managed_by  = "terraform"
  }
}

data "azurerm_client_config" "current" {}

# Sufijo para evitar colisiones en nombres globales (Key Vault).
resource "random_string" "suffix" {
  length  = 6
  upper   = false
  special = false
}

resource "azurerm_resource_group" "main" {
  name     = local.resource_group_name
  location = var.location
  tags     = local.tags
}

# Log Analytics es necesario para que Container Apps Environment envíe logs.
resource "azurerm_log_analytics_workspace" "main" {
  name                = local.log_analytics_name
  location            = azurerm_resource_group.main.location
  resource_group_name = azurerm_resource_group.main.name
  sku                 = "PerGB2018"
  retention_in_days   = 30
  tags                = local.tags
}

resource "azurerm_container_app_environment" "main" {
  name                       = local.cae_name
  location                   = azurerm_resource_group.main.location
  resource_group_name        = azurerm_resource_group.main.name
  log_analytics_workspace_id = azurerm_log_analytics_workspace.main.id
  tags                       = local.tags
}

# Key Vault guarda el secreto de la app (API_SECRET_KEY).
# El nombre debe ser globalmente único y tener entre 3-24 caracteres.
resource "azurerm_key_vault" "main" {
  name                       = substr("kv${replace(local.name_prefix, "-", "")}${random_string.suffix.result}", 0, 24)
  location                   = azurerm_resource_group.main.location
  resource_group_name        = azurerm_resource_group.main.name
  tenant_id                  = data.azurerm_client_config.current.tenant_id
  sku_name                   = "standard"
  soft_delete_retention_days = 7
  purge_protection_enabled   = false

  # Usamos RBAC (en vez de access policies) para gestionar permisos de forma moderna.
  rbac_authorization_enabled = true

  tags = local.tags
}

# Permiso para que el usuario/identidad que ejecuta Terraform pueda crear el secreto.
resource "azurerm_role_assignment" "terraform_kv_secrets_officer" {
  scope                = azurerm_key_vault.main.id
  role_definition_name = "Key Vault Secrets Officer"
  principal_id         = data.azurerm_client_config.current.object_id
}

# El valor se pasa por variable de Terraform para simplificar el aprendizaje.
# Nota: en proyectos reales hay que tener cuidado porque el valor puede quedar en el state.
resource "azurerm_key_vault_secret" "api_secret_key" {
  name         = "api-secret-key"
  value        = var.api_secret_value
  key_vault_id = azurerm_key_vault.main.id

  depends_on = [azurerm_role_assignment.terraform_kv_secrets_officer]
}

# Identidad administrada por el usuario (UAI) para la Container App.
# Se usa UAI para que el permiso al Key Vault exista antes de crear la app,
# evitando problemas al resolver la referencia al secreto durante el despliegue.
resource "azurerm_user_assigned_identity" "container_app" {
  name                = local.identity_name
  location            = azurerm_resource_group.main.location
  resource_group_name = azurerm_resource_group.main.name
  tags                = local.tags
}

# Permiso de solo lectura de secretos para la identidad de la Container App.
resource "azurerm_role_assignment" "app_kv_secrets_user" {
  scope                = azurerm_key_vault.main.id
  role_definition_name = "Key Vault Secrets User"
  principal_id         = azurerm_user_assigned_identity.container_app.principal_id
}

resource "azurerm_container_app" "main" {
  name                         = local.app_name
  container_app_environment_id = azurerm_container_app_environment.main.id
  resource_group_name          = azurerm_resource_group.main.name
  revision_mode                = "Single"
  tags                         = local.tags

  identity {
    type         = "UserAssigned"
    identity_ids = [azurerm_user_assigned_identity.container_app.id]
  }

  # La imagen en GHCR es pública, por eso no configuramos credenciales de registry.
  # El secreto de la app se obtiene desde Key Vault usando la identidad de la app.
  secret {
    name                = "api-secret-key"
    key_vault_secret_id = azurerm_key_vault_secret.api_secret_key.id
    identity            = azurerm_user_assigned_identity.container_app.id
  }

  template {
    min_replicas = local.min_replicas
    max_replicas = local.max_replicas

    container {
      name   = "api"
      image  = var.container_image
      cpu    = 0.25
      memory = "0.5Gi"

      env {
        name  = "APP_VERSION"
        value = var.app_version
      }

      env {
        name        = "API_SECRET_KEY"
        secret_name = "api-secret-key"
      }
    }
  }

  ingress {
    external_enabled = true
    target_port      = var.container_port

    traffic_weight {
      latest_revision = true
      percentage      = 100
    }
  }

  # Asegura que el permiso de lectura al Key Vault exista antes de crear la app.
  depends_on = [azurerm_role_assignment.app_kv_secrets_user]
}
