# Copyright 2026 Google LLC
#
# Licensed under the Apache License, Version 2.0 (the "License");
# you may not use this file except in compliance with the License.
# You may obtain a copy of the License at
#
#     https://www.apache.org/licenses/LICENSE-2.0
#
# Unless required by applicable law or agreed to in writing, software
# distributed under the License is distributed on an "AS IS" BASIS,
# WITHOUT WARRANTIES OR CONDITIONS OF ANY KIND, either express or implied.
# See the License for the specific language governing permissions and
# limitations under the License.

mock_provider "google" {}
mock_provider "google-beta" {}

variables {
  project_id          = "test-project"
  name                = "test-api"
  region              = "europe-west2"
  managed_revision    = false
  deletion_protection = false
  containers          = { app = { image = "i:1" } }
  service_account_config = {
    create = false
    email  = "sa@test-project.iam.gserviceaccount.com"
  }
}

run "service_min_is_sent" {
  command = plan
  variables {
    service_config = { scaling = { service_min_instance_count = 2 } }
  }
  assert {
    condition     = google_cloud_run_v2_service.service_unmanaged[0].scaling[0].min_instance_count == 2
    error_message = "The service-level minimum must be sent without a service-level maximum."
  }
}

run "both_service_level_values" {
  command = plan
  variables {
    service_config = {
      scaling = { service_min_instance_count = 2, service_max_instance_count = 5 }
    }
  }
  assert {
    condition = (
      length(google_cloud_run_v2_service.service_unmanaged[0].scaling) == 1 &&
      google_cloud_run_v2_service.service_unmanaged[0].scaling[0].min_instance_count == 2 &&
      google_cloud_run_v2_service.service_unmanaged[0].scaling[0].max_instance_count == 5
    )
    error_message = "Both service-level values must be sent in one scaling block."
  }
}

run "revision_name_first" {
  command = apply
  variables {
    revision = { name = "00001-aaa" }
  }
  assert {
    condition     = google_cloud_run_v2_service.service_unmanaged[0].template[0].revision == "test-api-00001-aaa"
    error_message = "The revision name must be prefixed with the service name."
  }
}

run "revision_name_changes" {
  command = apply
  variables {
    revision = { name = "00002-bbb" }
  }
  assert {
    condition     = endswith(google_cloud_run_v2_service.service_unmanaged[0].template[0].revision, "00002-bbb")
    error_message = "A new revision name must reach an existing unmanaged service."
  }
}

run "managed_service_min_is_sent" {
  command = plan
  variables {
    managed_revision = true
    service_config   = { scaling = { service_min_instance_count = 2 } }
  }
  assert {
    condition     = google_cloud_run_v2_service.service[0].scaling[0].min_instance_count == 2
    error_message = "The service-level minimum must be sent for managed revisions."
  }
}
