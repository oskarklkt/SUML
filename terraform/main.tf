locals {
  github_owner      = split("/", var.github_repository)[0]
  github_repository = split("/", var.github_repository)[1]
}

resource "azurerm_resource_group" "app" {
  name     = "rg-${var.project_name}"
  location = var.location
  tags     = { project = "SUML", managed_by = "terraform" }
}

resource "azurerm_log_analytics_workspace" "app" {
  name                = "log-${var.project_name}"
  location            = azurerm_resource_group.app.location
  resource_group_name = azurerm_resource_group.app.name
  sku                 = "PerGB2018"
  retention_in_days   = 30
  daily_quota_gb      = 0.1
}

resource "azurerm_container_app_environment" "app" {
  name                       = "env-${var.project_name}"
  location                   = azurerm_resource_group.app.location
  resource_group_name        = azurerm_resource_group.app.name
  log_analytics_workspace_id = azurerm_log_analytics_workspace.app.id
  workload_profile {
    name                  = "Consumption"
    workload_profile_type = "Consumption"
    minimum_count         = 0
    maximum_count         = 0
  }
}

resource "azurerm_container_app" "app" {
  name                         = var.project_name
  resource_group_name          = azurerm_resource_group.app.name
  container_app_environment_id = azurerm_container_app_environment.app.id
  revision_mode                = "Single"
  workload_profile_name        = "Consumption"

  template {
    min_replicas = var.min_replicas
    max_replicas = 1
    http_scale_rule {
      name                = "http-scaler"
      concurrent_requests = "10"
    }
    container {
      name   = "streamlit"
      image  = var.container_image
      cpu    = 0.5
      memory = "1Gi"

      startup_probe {
        transport               = "HTTP"
        port                    = 8501
        path                    = "/_stcore/health"
        interval_seconds        = 5
        failure_count_threshold = 30
      }
      liveness_probe {
        transport        = "HTTP"
        port             = 8501
        path             = "/_stcore/health"
        interval_seconds = 30
      }
      readiness_probe {
        transport        = "HTTP"
        port             = 8501
        path             = "/_stcore/health"
        interval_seconds = 5
      }
    }
  }

  ingress {
    external_enabled           = true
    allow_insecure_connections = false
    target_port                = 8501
    transport                  = "http"
    traffic_weight {
      latest_revision = true
      percentage      = 100
    }
  }

  lifecycle {
    # Releases own the image. Azure omits default HTTP schemes, scale intervals
    # and Single-mode traffic from readback; AzureRM 4.81 reads them as empty/0.
    # Paths, ports, probe thresholds, resources and replica limits stay managed.
    ignore_changes = [
      template[0].container[0].image,
      ingress[0].traffic_weight,
      template[0].cooldown_period_in_seconds,
      template[0].polling_interval_in_seconds,
      template[0].container[0].startup_probe[0].transport,
      template[0].container[0].liveness_probe[0].transport,
      template[0].container[0].readiness_probe[0].transport,
    ]
  }
}

resource "azurerm_user_assigned_identity" "github" {
  name                = "id-${var.project_name}-github"
  location            = azurerm_resource_group.app.location
  resource_group_name = azurerm_resource_group.app.name
}

resource "azurerm_federated_identity_credential" "github" {
  name                      = "github-main"
  user_assigned_identity_id = azurerm_user_assigned_identity.github.id
  audience                  = ["api://AzureADTokenExchange"]
  issuer                    = "https://token.actions.githubusercontent.com"
  subject                   = "repo:${local.github_owner}@${var.github_owner_id}/${local.github_repository}@${var.github_repository_id}:ref:refs/heads/main"
}

resource "azurerm_role_assignment" "deploy" {
  scope                = azurerm_container_app.app.id
  role_definition_name = "Container Apps Contributor"
  principal_id         = azurerm_user_assigned_identity.github.principal_id
  principal_type       = "ServicePrincipal"
}
