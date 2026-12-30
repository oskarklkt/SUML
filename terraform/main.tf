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
}

resource "azurerm_container_app" "app" {
  name                         = var.project_name
  resource_group_name          = azurerm_resource_group.app.name
  container_app_environment_id = azurerm_container_app_environment.app.id
  revision_mode                = "Single"

  template {
    min_replicas = var.min_replicas
    max_replicas = 1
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
    transport                  = "auto"
    traffic_weight {
      latest_revision = true
      percentage      = 100
    }
  }

  # Terraform owns infrastructure; GitHub Actions owns application releases.
  lifecycle {
    ignore_changes = [template[0].container[0].image]
  }
}

resource "azurerm_user_assigned_identity" "github" {
  name                = "id-${var.project_name}-github"
  location            = azurerm_resource_group.app.location
  resource_group_name = azurerm_resource_group.app.name
}

resource "azurerm_federated_identity_credential" "github" {
  name                = "github-main"
  resource_group_name = azurerm_resource_group.app.name
  parent_id           = azurerm_user_assigned_identity.github.id
  audience            = ["api://AzureADTokenExchange"]
  issuer              = "https://token.actions.githubusercontent.com"
  subject             = "repo:${var.github_repository}:ref:refs/heads/main"
}

resource "azurerm_role_assignment" "deploy" {
  scope                = azurerm_container_app.app.id
  role_definition_name = "Container Apps Contributor"
  principal_id         = azurerm_user_assigned_identity.github.principal_id
  principal_type       = "ServicePrincipal"
}
