variable "region" {
  description = "Región por defecto para los recursos"
  type        = string
  default     = "us-east-1"
}

variable "db_password" {
  description = "Contraseña para base de datos - debe ser provista de forma segura"
  type        = string
  sensitive   = true
  # Removed default value for security - must be provided via terraform.tfvars or environment variable
}

variable "project_prefix" {
  description = "Prefijo para nombrado de recursos"
  type        = string
  default     = "iac-secure"
}

variable "environment" {
  description = "Ambiente de despliegue"
  type        = string
  default     = "dev"
  
  validation {
    condition     = contains(["dev", "staging", "prod"], var.environment)
    error_message = "Environment must be one of: dev, staging, prod."
  }
}

variable "allowed_cidr_blocks" {
  description = "Bloques CIDR permitidos para acceso HTTP"
  type        = list(string)
  default     = ["10.0.0.0/8", "172.16.0.0/12", "192.168.0.0/16"]  # Solo redes privadas por defecto
  
  validation {
    condition = length(var.allowed_cidr_blocks) > 0
    error_message = "At least one CIDR block must be specified."
  }
}
