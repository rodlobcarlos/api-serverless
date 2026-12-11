variable "project_name" {
  description = "Nombre base para los recursos de Azure."
  type        = string
  default     = "api-serverless"
}

variable "environment" {
  description = "Entorno corto (ej: dev, prod)."
  type        = string
  default     = "dev"
}

variable "location" {
  description = "Región de Azure donde se desplegarán los recursos."
  type        = string
  default     = "Spain Central"
}

variable "container_image" {
  description = "Imagen completa del contenedor (ej: ghcr.io/<owner>/api-serverless:latest)."
  type        = string
}

variable "container_port" {
  description = "Puerto expuesto por la API dentro del contenedor."
  type        = number
  default     = 8000
}

variable "app_version" {
  description = "Versión de la aplicación expuesta por el endpoint /healthz."
  type        = string
  default     = "1.0.0"
}

variable "api_secret_value" {
  description = "Valor del secreto que se guardará en Key Vault y se inyectará como API_SECRET_KEY."
  type        = string
  sensitive   = true
}
