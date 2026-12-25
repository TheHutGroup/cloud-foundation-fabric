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
mock_provider "google-beta" {
  mock_resource "google_cloud_run_v2_service" {
    defaults = {
      generation    = "7"
      last_modifier = "apply@x"
    }
  }
}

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

# Must stay first: once the service is in state, the check fails at plan time
# and the run errors instead.
run "other_change_fails" {
  command = apply
  variables {
    concurrent_change_check = {
      generation    = 5
      identity      = "apply@x"
      error_message = "changed during apply"
    }
  }
  expect_failures = [google_cloud_run_v2_service.service_unmanaged]
}

run "one_update_passes" {
  command = apply
  variables {
    concurrent_change_check = {
      generation    = 6
      identity      = "apply@x"
      error_message = "changed during apply"
    }
  }
}

run "no_update_passes" {
  command = apply
  variables {
    concurrent_change_check = {
      generation    = 7
      identity      = "apply@x"
      error_message = "changed during apply"
    }
  }
}

run "other_modifier_passes" {
  command = apply
  variables {
    concurrent_change_check = {
      generation    = 5
      identity      = "other@x"
      error_message = "changed during apply"
    }
  }
}

run "no_check_passes" {
  command = apply
}
