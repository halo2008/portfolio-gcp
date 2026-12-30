# Cloud Run Service
resource "google_cloud_run_v2_service" "ks-portfolio" {
  name                = "ks-site"
  location            = var.region
  ingress             = "INGRESS_TRAFFIC_ALL"
  deletion_protection = false

  depends_on = [
    google_secret_manager_secret_version.cloud_scheduler_secret,
    google_secret_manager_secret_iam_member.accessor
  ]

  template {
    service_account = google_service_account.app_sa.email

    scaling {
      min_instance_count = 0
      max_instance_count = 3
    }

    containers {
      image = "${var.region}-docker.pkg.dev/${var.project_id}/${google_artifact_registry_repository.repo.repository_id}/ks-portfolio:latest"

      startup_probe {
        http_get {
          path = "/api/internal/status"
          port = 8080
        }
        initial_delay_seconds = 1
        period_seconds        = 10
        failure_threshold     = 3
      }

      env {
        name  = "FIRESTORE_DB"
        value = "(default)"
      }

      env {
        name  = "ALLOWED_CORS_ORIGINS"
        value = "https://ks-infra.dev"
      }

      dynamic "env" {
        for_each = google_secret_manager_secret.secrets
        content {
          name = env.key
          value_source {
            secret_key_ref {
              secret  = env.value.secret_id
              version = "latest"
            }
          }
        }
      }

      resources {
        cpu_idle          = true
        startup_cpu_boost = true
        limits = {
          cpu    = "1000m"
          memory = "512Mi"
        }
      }
    }
  }

  lifecycle {
    ignore_changes = [
      template[0].containers[0].image,
      client,
      client_version
    ]
  }
}

resource "google_cloud_run_service_iam_member" "public_access" {
  service  = google_cloud_run_v2_service.ks-portfolio.name
  location = google_cloud_run_v2_service.ks-portfolio.location
  role     = "roles/run.invoker"
  member   = "allUsers"
}

resource "google_cloud_run_domain_mapping" "default" {
  location = var.region
  name     = "ks-infra.dev"

  metadata {
    namespace = var.project_id
  }

  spec {
    route_name = google_cloud_run_v2_service.ks-portfolio.name
  }
}

resource "google_cloud_run_domain_mapping" "api" {
  location = var.region
  name     = "api.ks-infra.dev"

  metadata {
    namespace = var.project_id
  }

  spec {
    route_name = google_cloud_run_v2_service.ks-portfolio.name
  }

  depends_on = [cloudflare_dns_record.api]
}
