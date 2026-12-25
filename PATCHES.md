# THG patches for v56.2.0

This file describes every THG change on `thg/v56.2.0-custom` relative to
upstream `v56.2.0`. The branch carries 16 such changes, one commit each, released
as revisions `v56.2.0-thg-r1` to `v56.2.0-thg-r9`. Commits that only update this
file or the exports are not listed.

Each commit is also exported to [`PATCHES_v56.2.0/`](PATCHES_v56.2.0/) for
reference. The branch and its tags remain the source of truth.

## Summary

| # | Revision | Commit | Module | Change | In upstream v60.0.0? |
|---|---|---|---|---|---|
| [0001](#0001--regional-disk-access-mode) | r1 | `e28a23e6a` | `compute-vm` | Regional disk access mode and Hyperdisk performance | No |
| [0002](#0002--internal-addresses-keyed-by-region) | r1 | `7eba10aec` | `net-address` | Key `internal_addresses` by region and name | No |
| [0003](#0003--network-tag-binding-replacement-order) | r1 | `344f0bf9b` | `compute-vm` | Destroy network tag bindings before recreating them | No |
| [0004](#0004--ignore-boot-image-updates) | r1 | `e9d53b5cc` | `compute-vm` | Ignore boot disk image changes | No |
| [0005](#0005--disable-iap-on-a-backend) | r1 | `70b33352c` | `net-lb-app-*` | Allow IAP to be explicitly disabled | Different approach |
| [0006](#0006--key-revocation-comment) | r1 | `c5909c93d` | `compute-vm` | Comment only | Not needed |
| [0007](#0007--forwarding-rule-ip-version) | r1 | `3ccd62b5a` | `net-lb-app-ext`, `net-lb-ext`, `net-lb-int` | Stop deriving `ip_version` from the address | No |
| [0008](#0008--ignore-volumes-on-unmanaged-cloud-run) | r2 | `5977d057d` | `cloud-run-v2` | Ignore volumes on unmanaged services and worker pools | No |
| [0009](#0009--ignore-restored-disk-sources) | r3 | `203a7bed1` | `compute-vm` | Ignore disk source drift after a manual restore | No |
| [0010](#0010--tls-routes) | r4 | `0dc7751c5` | `net-lb-proxy-int-cross-region` | Optional TLS route | No |
| [0011](#0011--service-lb-policy-and-tls-route-proxy-mode) | r5 | `335c2ceba` | `net-lb-proxy-int-cross-region` | Service LB policy, TLS route proxy mode | No |
| [0012](#0012--health-check-count-known-at-plan-time) | r6 | `07baec39f` | `net-lb-proxy-int` | Keep the health check count known at plan time | No |
| [0013](#0013-and-0014--service-level-maximum-instances) | r7 | `caf14ba78` | `cloud-run-v2` | Service-level maximum instances | No |
| [0014](#0013-and-0014--service-level-maximum-instances) | r7 | `7fddb62af` | `cloud-run-v2` | README table of contents for 0013 | No |
| [0015](#0015--native-cloud-sql-maintenance-target) | r8 | `74e4d2f15` | `cloudsql-instance` | Native maintenance version | No |
| [0016](#0016--unmanaged-cloud-run-releases) | r9 | `bcbac47d0` | `cloud-run-v2` | Revision name, service-level minimum, concurrent change check | No |

## v56.2.0-thg-r1 — initial patch set

### 0001 — Regional disk access mode

- **Why:** upstream does not expose the access mode of regional disks.
- **Change:** adds a validated, nullable `attached_disks[*].access_mode`, and
  passes it to regional disks together with the existing Hyperdisk
  `provisioned_iops` and `provisioned_throughput` settings.
- **Callers:** no change by default. `access_mode` is accepted on zonal disks
  and instance templates too, but has no effect there.

### 0002 — Internal addresses keyed by region

- **Why:** upstream keys the `internal_addresses` output by name, which fails
  with a duplicate key when two regions use the same address name.
- **Change:** keys are now `<region>/<name>`.
- **Callers:** **breaking.** Use `internal_addresses["europe-west2/ilb"]`, not
  `internal_addresses["ilb"]`. Upstream examples in the `net-lb-proxy-int` and
  `net-swp` READMEs and in `modules/apigee/recipe-apigee-swp` still use the old
  keys and do not work on this branch.

### 0003 — Network tag binding replacement order

- **Why:** two bindings for the same tag key cannot coexist on a resource, so
  creating the new binding before removing the old one fails. See
  `thgingenuity-gcp-workload-factory#1268`.
- **Change:** sets `create_before_destroy = false` on
  `google_tags_location_tag_binding.network`.
- **Callers:** none. `false` is also Terraform's default, so confirm the patch
  is still needed before porting it.

### 0004 — Ignore boot image updates

- **Why:** a new image in an image family caused the boot disk, and so the VM,
  to be recreated.
- **Change:** ignores `image` changes on `google_compute_disk.boot`.
- **Callers:** changing the image of an existing boot disk no longer has any
  effect. Replace the disk explicitly to move to a new image. Extended by
  0009.

### 0005 — Disable IAP on a backend

- **Why:** upstream always enables IAP when `iap_config` is set, and omits the
  block otherwise, so there was no way to send an explicit "disabled".
- **Change:** adds `iap_config.enabled`, default `true`, to `net-lb-app-ext`,
  `net-lb-app-ext-regional`, `net-lb-app-int` and
  `net-lb-app-int-cross-region`. Extends the `net_lb_app_int` IAP test and
  adds it to the test suite.
- **Callers:** no change by default.
- **Upgrade:** from v59.0.0, upstream always sends the `iap` block and disables IAP
  when `iap_config` is null. Callers using `enabled = false` could omit
  `iap_config` there, making this patch a candidate to drop.

### 0006 — Key revocation comment

- **Why:** records that `key_revocation_action_type` must stay nullable, to
  avoid forcing VM replacement for callers that never set it.
- **Change:** adds a comment and realigns whitespace. Upstream `v56.2.0`
  already has the nullable default, so behaviour is unchanged.
- **Upgrade:** drop it.

### 0007 — Forwarding rule IP version

- **Why:** `ip_version` depended on whether an address was set. When the
  address came from a partially unknown context map, `ip_version` became
  unknown at plan time as well.
- **Change:** `ip_version` is `IPV6` when `ipv6 = true`, and null otherwise so
  that GCP infers it.
- **Callers:** rules without an address no longer send `IPV4`. Rules with an
  address and `ipv6 = true` now send `IPV6`, where upstream sends null.
- **Known gap:** the `net_lb_app_ext` and `net_lb_ext` test inventories on this
  branch still expect `IPV4`. They were corrected on the fork's `master` in
  `f40624ec7` (#17), which has not been backported.

## v56.2.0-thg-r2 — Cloud Run volumes

### 0008 — Ignore volumes on unmanaged Cloud Run

- **Why:** unmanaged variants ignored containers, including volume mounts, but
  not volumes. Terraform removed volumes added by a deploy pipeline and left
  their mounts, which the API rejects. See
  `thgingenuity-gcp-workload-factory#4997`.
- **Change:** ignores `template[0].volumes` on the unmanaged service and worker
  pool. Jobs already ignored the whole template.
- **Callers:** volume changes made in Terraform are not applied to existing
  unmanaged services and worker pools.

## v56.2.0-thg-r3 — restored disks

### 0009 — Ignore restored disk sources

- **Why:** restoring a disk manually from a snapshot changes its source fields.
  Terraform then planned to replace the disk, and with it the VM.
- **Change:** ignores `image`, `snapshot`, `source_disk` and
  `source_instant_snapshot` on boot and attached zonal disks. Regional disks
  ignore `snapshot` and `source_disk` only, as the 7.36.0 provider has no
  `source_instant_snapshot` for them.
- **Callers:** changing the source of an existing disk no longer has any
  effect. Replace the disk explicitly instead.

## v56.2.0-thg-r4 — TLS routes

### 0010 — TLS routes

- **Why:** upstream has no SNI-based routing for the cross-region internal
  proxy load balancer.
- **Change:** adds a nullable `tls_route_config` (`name`, `sni_host`), which
  creates a `google_network_services_tls_route` from the target proxy to the
  module's backend service.
- **Callers:** no change by default. Use r5 or later for TLS routes, as 0011
  changes how the proxy is configured for them.

## v56.2.0-thg-r5 — service LB policy

### 0011 — Service LB policy and TLS route proxy mode

- **Why:** a proxy using a TLS route must not also have a default backend
  service, and callers needed control over cross-region balancing and failover.
- **Change:**
  - leaves the proxy's `backend_service` unset when `tls_route_config` is set;
  - adds `backend_service_config.service_lb_policy_config`, covering the
    balancing algorithm, automatic capacity drain and failover threshold;
  - moves the target proxy to the `google-beta` provider and sets
    `load_balancing_scheme = "INTERNAL_MANAGED"`.
- **Callers:** the policy is only created when
  `service_lb_policy_config.enable = true`. The provider and scheme changes
  apply to every caller, so review the plan when moving from r4 or earlier.
- **Known gap:** `main.tf` and `variables.tf` are not `terraform fmt` clean, and
  the README variables table has outdated line links.

## v56.2.0-thg-r6 — health check count

### 0012 — Health check count known at plan time

- **Why:** the PSC backend check looked up `neg_configs` by backend group. An
  unknown group, such as an instance group being changed, made the health check
  count unknown and failed the plan with `Invalid count argument`.
- **Change:** iterates over `neg_configs`, whose keys are known, and matches
  them against the backend groups.
- **Callers:** none. The count can still be unknown if PSC NEGs are configured
  alongside unknown backend groups.

## v56.2.0-thg-r7 — Cloud Run service-level cap

### 0013 and 0014 — Service-level maximum instances

- **Why:** `max_instance_count` only sets the revision-level cap. Cloud Run also
  has a service-level cap, fixed at creation, so raising `max_instance_count`
  on an existing service had no effect.
- **Change:** adds a nullable `service_config.scaling.service_max_instance_count`
  to managed and unmanaged services. 0014 adds the new README section to the
  table of contents.
- **Callers:** no change by default. The lower of the two caps applies, so set
  both to the same value to keep them in step.

## v56.2.0-thg-r8 — native Cloud SQL maintenance target

### 0015 — Native Cloud SQL maintenance target

Adds nullable `maintenance_version` to `modules/cloudsql-instance` and passes it
to `google_sql_database_instance.primary` only. Exposes primary installed and
available maintenance-version outputs. Existing callers default to null;
replicas receive no independent target. Google handles associated replica
maintenance when the primary is updated.

The patch is based on `v56.2.0-thg-r7` on `thg/v56.2.0-custom`, preserving prior
THG patches. It does not change provider version requirements. Workload Factory
performs live target validation and reports disruption before apply.

Mocked Terraform tests cover explicit primary pass-through, default omission,
primary outputs and replica isolation. They do not submit live maintenance.

This patch is not on the fork's `master`, so port it from this branch.

## v56.2.0-thg-r9 — Cloud Run services deployed by app pipelines

### 0016 — Unmanaged Cloud Run releases

- **Why:** app pipelines deploy with `gcloud`, which can pin a revision name.
  Terraform ignored the name, so it sent its own changes under the old one and
  got a 409. It also removed app settings the pipeline had made, could not set a
  service-level minimum, and could revert a release made during an apply.
- **Change:**
  - stops ignoring `template[0].revision` on the unmanaged service, so the
    caller decides the name;
  - ignores all `template[0].annotations` (previously only the operation ID),
    `session_affinity` and `health_check_disabled` there. `encryption_key`,
    `node_selector`, `gpu_zonal_redundancy_disabled` and `service_mesh` stay
    managed;
  - adds `service_config.scaling.service_min_instance_count` to managed and
    unmanaged services, and renames the README section added by 0013 to
    "Service-level instance limits";
  - adds a nullable `concurrent_change_check`. A postcondition on the unmanaged
    service fails the apply when `identity` made the last change and
    `generation` rose by more than one.
- **Callers:** **breaking for unmanaged services.** They must now be passed the
  live revision name in `revision.name`, without the `<service>-` prefix, or
  they plan `revision -> null`. The other two inputs default to off.
- **Upgrade:** v60.0.0 still ignores `template[0].revision` and has no
  service-level minimum, so port this patch. It builds on 0008 and 0013.

This patch is not on the fork's `master`, so port it from this branch.

## Using the exported patches

Files in `PATCHES_v56.2.0/` are numbered in commit order, and each one records
its original commit hash, author and message. Applied in order to upstream
`v56.2.0`, they reproduce the tree of `bcbac47d0` exactly, which is
`v56.2.0-thg-r9` apart from later changes to this file and the exports:

```bash
git checkout -b <branch> v56.2.0
git am <path-to>/PATCHES_v56.2.0/*.patch
```

When porting to another upstream version, prefer `git cherry-pick` with the
commits above, and check the last column of the summary table first.

After adding a revision, describe it here and export each new patch commit,
continuing the numbering:

```bash
git format-patch -1 -N --no-signature --start-number 17 \
  -o PATCHES_v56.2.0 <commit>
```
