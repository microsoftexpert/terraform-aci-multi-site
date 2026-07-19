# 💙 Cisco ACI **Multi-Site Association** Terraform Module

> Manage an ACI **Multi-Site site-association container** and its remote-site entries (classes `fvSiteAssociated` / `fvRemoteId`, DN `{parent_dn}/stAsc` and `{parent_dn}/stAsc/site-{site_id}`) — the per-object anchor that shadows a bridge domain, application EPG, VRF, or external EPG into one or more remote fabrics — as a typed, secure-by-default building block targeting `CiscoDevNet/aci ~> 2.20`.

![Terraform](https://img.shields.io/badge/Terraform-%3E%3D1.3.0-7B42BC?logo=terraform&logoColor=white)
![Provider](https://img.shields.io/badge/CiscoDevNet%2Faci-~%3E%202.20-00BCEB?logo=cisco&logoColor=white)
![Module Version](https://img.shields.io/badge/module-v1.0.0-1F6FEB)
![Type](https://img.shields.io/badge/type-composite-8957E5)
![Resources](https://img.shields.io/badge/resources-2-2E7D32)

## 🧩 Overview

This module manages the ACI Multi-Site site-association container and its remote-site entries as one coherent, secure-by-default unit:

- 🌐 **The site-association container** (`aci_associated_site.this`) — the per-object anchor (`fvSiteAssociated`) that ACI Multi-Site creates directly under a local, tenant-scoped object (a bridge domain, application EPG, VRF, or external EPG), addressed by the Distinguished Name `{parent_dn}/stAsc`.
- 🔁 **Remote-site entries** (`aci_remote_site.this`) — one `fvRemoteId` object per remote fabric the local object is shadowed into, keyed by the remote site's identifier and created with `for_each` so adding or removing a site never disturbs the others.
- 🏷️ **The ACI metadata tail** — `annotation` (preserved as `orchestrator:terraform` so Terraform-managed objects are identifiable in APIC), `name_alias`, `description`, `owner_key` / `owner_tag`, and the `annotations` / `tags` key-value lists on both the container and each remote-site entry.
- 🔑 **A polymorphic parent, not credentials** — `parent_dn` accepts any of the four object types ACI Multi-Site can shadow; authentication and the APIC URL remain the caller's provider concern and are never module variables.

> 💡 **Why it matters:** ACI Multi-Site lets a single tenant policy object span fabrics without re-authoring it per site. The site-association container and its remote-site entries are the concrete APIC objects behind that behavior — modeling them as one versioned, reviewable unit keeps a multi-fabric footprint auditable instead of scattered across ad hoc changes.

## ❤️ Support this project

If these Terraform modules have been helpful to you or your organization, I'd appreciate your support
in any of the following ways:

- ⭐ **Star this repository** to help others discover this Terraform module.
- 🤝 **Connect with me on LinkedIn:** [linkedin.com/in/microsoftexpert](https://www.linkedin.com/in/microsoftexpert)
- ☕ **Buy me a coffee:** [buymeacoffee.com/microsoftexpert](https://buymeacoffee.com/microsoftexpert)

Whether it's a star, a professional connection, or a coffee, every gesture helps keep these modules
actively maintained and continually improving. Thank you for being part of the community!

## 🗺️ Where this fits in the family

```mermaid
graph LR
  apic["Cisco APIC fabric (provider auth, out of band)"]:::ext
  bd["terraform-aci-bridge-domain"]:::sib
  epg["terraform-aci-application-epg"]:::sib
  vrf["terraform-aci-vrf"]:::sib
  l3out["terraform-aci-l3-outside (external EPG)"]:::sib
  ms["terraform-aci-multi-site (this module)"]:::this
  fv["aci_associated_site - class fvSiteAssociated - DN {parent_dn}/stAsc"]:::keystone

  apic -->|"provider configured by caller"| ms
  bd -->|"parent_dn"| ms
  epg -->|"parent_dn"| ms
  vrf -->|"parent_dn"| ms
  l3out -->|"parent_dn"| ms
  ms -->|"manages"| fv

  classDef this fill:#00BCEB,color:#fff,stroke:#00BCEB;
  classDef keystone fill:#0D274D,color:#fff,stroke:#0D274D;
  classDef sib fill:#f5f5f5,color:#333,stroke:#cccccc;
  classDef ext fill:#eeeeff,color:#333,stroke:#9999ff;
```

This module takes the DN of an existing bridge domain, application EPG, VRF, or external EPG as `parent_dn` — whichever local object is being shadowed into remote sites — and emits the site-association container's `id` for audit and downstream reference. No other module in this suite currently consumes that `id` as a parent DN; the remote-site entries are this module's own children.

## 🧬 What this module builds

```mermaid
graph TD
  pd["parent_dn (BD / EPG / VRF / external EPG)"]:::in
  as["associated_site (container metadata + local site_id)"]:::in
  rs["remote_sites (map, keyed by remote site_id)"]:::in
  this["aci_associated_site.this (keystone, fvSiteAssociated)"]:::this
  child["aci_remote_site.this (for_each, fvRemoteId)"]:::this
  oid["output: id (DN {parent_dn}/stAsc)"]:::out
  onm["output: name"]:::out
  osi["output: site_id"]:::out
  ord["output: remote_site_dns (map)"]:::out

  pd --> this
  as --> this
  this --> child
  rs --> child
  this --> oid
  this --> onm
  this --> osi
  child --> ord

  classDef this fill:#00BCEB,color:#fff,stroke:#00BCEB;
  classDef in fill:#f5f5f5,color:#333,stroke:#cccccc;
  classDef out fill:#eeeeff,color:#333,stroke:#9999ff;
```

**Resource inventory**

| Resource | Name | Cardinality | Role |
|---|---|---|---|
| `aci_associated_site` | `this` | 1 (keystone) | The site-association container (`fvSiteAssociated`), anchored under the local object. |
| `aci_remote_site` | `this` | 0..N (`for_each`) | Remote-site entries (`fvRemoteId`), one per shadowed remote site. |

## ✅ Provider / Versions

| Requirement | Value |
|---|---|
| Terraform | `>= 1.3.0` (uses `optional()` object defaults) |
| Provider | `CiscoDevNet/aci ~> 2.20` |
| Provider block | **None in this module** — the caller configures and authenticates the provider (username/password, X.509 signature, or login domain) out of band. |
| Scope | `parent_dn` — one local, tenant-scoped object (bridge domain, application EPG, VRF, or external EPG). |

**Schema notes that bite** (verified against the live provider schema):

- 🔒 **`aci_remote_site.parent_dn` points at the associated-site container, not the local object.** The live docs show `aci_remote_site` created with `parent_dn = aci_associated_site.this.id`; this module wires that directly, so `aci_associated_site` is the structural keystone and `aci_remote_site` is its `for_each` child, regardless of which name reads as more "important."
- ℹ️ **`parent_dn` is polymorphic.** It accepts a bridge domain, application EPG, VRF, or external EPG DN — the provider exposes no type discriminator, so this module validates DN *shape* only (one of four regex alternatives), not which object type is live at that DN.
- ⚠️ **Two ways to manage remote sites — pick one.** `aci_associated_site` also exposes an inline `remote_sites` nested-set attribute duplicating the shape of the separate `aci_remote_site` resource. This module manages remote sites exclusively through the separate `aci_remote_site.this` children and leaves the inline attribute unmanaged; do not also populate it out of band for the same `site_id`, or the two mechanisms will fight over the same object.
- ℹ️ **`remote_vrf_pc_tag` is VRF-only.** The live docs state it "can only be present when the object for site association is a VRF" — leave it `null` when `parent_dn` names a bridge domain, EPG, or external EPG.
- ℹ️ **Both resources are migrated (plugin-framework).** `annotations` and `tags` are typed `{ key, value }` sets on both `aci_associated_site` and `aci_remote_site`, assigned with `=`, not as HCL `block {}` stanzas.
- ℹ️ **`site_id` is a string that represents an integer.** Both the container's own `site_id` and every `remote_sites` map key are validated as numeric strings at plan time; the provider itself imposes no format constraint (confirmed live — an arbitrary string plans successfully), so this module's `validation {}` blocks are the only guardrail.
- ℹ️ **Neither resource requires a `name`.** Unlike a tenant or bridge domain, `aci_associated_site` and `aci_remote_site` accept an optional `name` with no required identity field beyond `parent_dn` (and, for the child, `site_id`).

## 🔑 Required APIC Roles & Privileges

Scope the caller's APIC login to the least privilege this module needs:

- **Create / modify the site-association container and its remote-site entries:** the `tenant-admin` role (or a custom role with **tenant-networking** write privilege) scoped to the tenant that owns the object named by `parent_dn`.
- **Read** on the object named by `parent_dn` (bridge domain, application EPG, VRF, or external EPG).
- **Fabric-level Multi-Site enrollment** (registering the fabric and its remote sites) is performed through Nexus Dashboard Orchestrator / Multi-Site Orchestrator, a separate administrative surface from APIC tenant RBAC and outside this module's scope.

The module never sees a credential — authentication is a provider/caller concern supplied out of band (e.g. `ACI_USERNAME` / `ACI_PASSWORD`, or `ACI_PRIVATE_KEY` / `ACI_CERT_NAME` for signature-based auth).

## Cisco ACI Prerequisites

- A reachable Cisco APIC (`ACI_URL`) whose version is compatible with the `~> 2.20` provider, with the provider configured and authenticated by the caller.
- In production, the provider should be configured with `insecure = false` and proper CA trust — the provider's own default (`insecure = true`, skip TLS verification) is not a safe steady state.
- The local object named by `parent_dn` (bridge domain, application EPG, VRF, or external EPG) already exists.
- The fabric is already enrolled in a Multi-Site domain (via Nexus Dashboard Orchestrator / Multi-Site Orchestrator), and every `site_id` referenced in `remote_sites` corresponds to a remote site already known to that domain — this module creates the per-object association, not the site registration itself.

## 📁 Module Structure

```
terraform-aci-multi-site/
├── providers.tf     # terraform{} + required_providers (aci ~> 2.20); no provider block
├── variables.tf     # parent_dn + associated_site object + remote_sites map — typed, secure defaults
├── main.tf          # aci_associated_site.this (keystone) + aci_remote_site.this (for_each children)
├── outputs.tf        # id (the DN) first, then name, site_id, remote_site_dns
├── README.md        # this document
├── SCOPE.md         # cross-module contract (scope, consumes/emits, roles, prerequisites)
├── LICENSE          # MIT
└── .gitignore       # canonical library ignore set
```

## ⚙️ Quick Start

```hcl
# The caller configures the provider (authentication is out of band).
provider "aci" {
  # username / password, or private_key + cert_name for signature auth;
  # url = "https://apic.example.com"; set insecure = false in production.
}

module "multi_site" {
  source = "git::https://github.com/microsoftexpert/terraform-aci-multi-site.git?ref=v1.0.0"

  parent_dn = "uni/tn-core-prod/BD-app-bd" # an existing bridge domain

  remote_sites = {
    "2" = {}
  }
}

output "associated_site_dn" {
  value = module.multi_site.id
}
```

## 🔌 Cross-Module Contract

**Consumes**

| Input | Type | Typical source |
|---|---|---|
| `parent_dn` | string (DN) | terraform-aci-bridge-domain \| terraform-aci-application-epg \| terraform-aci-vrf \| terraform-aci-l3-outside |
| `associated_site` | `object({...})` | caller (container metadata + optional local `site_id`) |
| `remote_sites` | `map(object({...}))` | caller (keyed by remote `site_id`) |

**Emits**

| Output | Description | Consumed by |
|---|---|---|
| `id` | Site-association container DN (`{parent_dn}/stAsc`) | audits / downstream reference |
| `name` | Container name, if set | composition / audit |
| `site_id` | Local site identifier of the container | composition / audit |
| `remote_site_dns` | Map of remote `site_id` → remote-site association DN | audits / downstream reference |

## 📚 Example Library

<details><summary><strong>1 · Minimal — a bridge domain shadowed into one remote site</strong></summary>

```hcl
module "multi_site" {
  source = "git::https://github.com/microsoftexpert/terraform-aci-multi-site.git?ref=v1.0.0"

  parent_dn = "uni/tn-core-prod/BD-app-bd"

  remote_sites = {
    "2" = {}
  }
}
```

> 💡 The minimal call creates the site-association container and one remote-site entry. `annotation` is preserved as `orchestrator:terraform` on both objects, and no permissive posture is introduced.
</details>

<details><summary><strong>2 · An application EPG shadowed into two remote sites</strong></summary>

```hcl
module "multi_site" {
  source = "git::https://github.com/microsoftexpert/terraform-aci-multi-site.git?ref=v1.0.0"

  parent_dn = "uni/tn-core-prod/ap-payments/epg-web"

  remote_sites = {
    "2" = {}
    "3" = {}
  }
}
```

> ℹ️ `remote_sites` is keyed by the remote site's identifier — adding site `"3"` here never touches site `"2"`'s entry.
</details>

<details><summary><strong>3 · A VRF shadowed into a remote site, with the VRF pcTag recorded</strong></summary>

```hcl
module "multi_site" {
  source = "git::https://github.com/microsoftexpert/terraform-aci-multi-site.git?ref=v1.0.0"

  parent_dn = "uni/tn-core-prod/ctx-core-vrf"

  remote_sites = {
    "2" = {
      remote_vrf_pc_tag = "16387"
    }
  }
}
```

> ⚠️ `remote_vrf_pc_tag` is meaningful only when `parent_dn` names a VRF, per the live provider docs. Leave it `null` for bridge-domain, EPG, or external-EPG associations.
</details>

<details><summary><strong>4 · An external EPG (L3Out) shadowed into a remote site</strong></summary>

```hcl
module "multi_site" {
  source = "git::https://github.com/microsoftexpert/terraform-aci-multi-site.git?ref=v1.0.0"

  parent_dn = "uni/tn-core-prod/out-internet/instP-default"

  remote_sites = {
    "4" = {}
  }
}
```

> ℹ️ `parent_dn` also accepts an external EPG DN (`uni/tn-{tenant}/out-{l3out}/instP-{name}`) — the fourth of the four supported shapes.
</details>

<details><summary><strong>5 · Container-level metadata (description, alias, ownership)</strong></summary>

```hcl
module "multi_site" {
  source = "git::https://github.com/microsoftexpert/terraform-aci-multi-site.git?ref=v1.0.0"

  parent_dn = "uni/tn-core-prod/BD-app-bd"

  associated_site = {
    name_alias  = "app-bd Multi-Site"
    description = "Multi-Site shadow for the payments application bridge domain"
    owner_key   = "cmdb-9931"
    owner_tag   = "network-automation"
  }

  remote_sites = {
    "2" = {}
  }
}
```

> ℹ️ `owner_key` / `owner_tag` let external systems correlate this object with their own records — neither carries security posture.
</details>

<details><summary><strong>6 · Per-remote-site metadata and classification tags</strong></summary>

```hcl
module "multi_site" {
  source = "git::https://github.com/microsoftexpert/terraform-aci-multi-site.git?ref=v1.0.0"

  parent_dn = "uni/tn-core-prod/BD-app-bd"

  remote_sites = {
    "2" = {
      description = "DR site — East region"
      tags        = { "region" = "east", "role" = "dr" }
    }
    "3" = {
      description = "DR site — West region"
      tags        = { "region" = "west", "role" = "dr" }
    }
  }
}
```

> ℹ️ `tags` maps to the ACI `tagTag` list on each remote-site entry — use it for per-site classification distinct from the free-form `description`.
</details>

<details><summary><strong>7 · A custom annotation marker</strong></summary>

```hcl
module "multi_site" {
  source = "git::https://github.com/microsoftexpert/terraform-aci-multi-site.git?ref=v1.0.0"

  parent_dn = "uni/tn-core-prod/BD-app-bd"

  associated_site = {
    annotation = "orchestrator:terraform:platform-team"
  }

  remote_sites = {
    "2" = { annotation = "orchestrator:terraform:platform-team" }
  }
}
```

> 🔒 Keep the `orchestrator:terraform` prefix so Terraform-managed objects stay identifiable in APIC. This suite defaults `annotation` to `orchestrator:terraform`; override it only to extend, not to erase, that marker.
</details>

<details><summary><strong>8 · User metadata via the annotations (tagAnnotation) list</strong></summary>

```hcl
module "multi_site" {
  source = "git::https://github.com/microsoftexpert/terraform-aci-multi-site.git?ref=v1.0.0"

  parent_dn = "uni/tn-core-prod/BD-app-bd"

  associated_site = {
    annotations = {
      "cost-center" = "CC-4021"
      "environment" = "production"
    }
  }

  remote_sites = {
    "2" = {}
  }
}
```

> ℹ️ `annotations` is given as an ergonomic `{ key = value }` map and rendered as the ACI `tagAnnotation` `{key, value}` list. Keys are unique by construction.
</details>

<details><summary><strong>9 · Removing a remote site (shrink the map)</strong></summary>

```hcl
module "multi_site" {
  source = "git::https://github.com/microsoftexpert/terraform-aci-multi-site.git?ref=v1.0.0"

  parent_dn = "uni/tn-core-prod/BD-app-bd"

  # Site "3" removed from the map — only its aci_remote_site entry is
  # destroyed; site "2" is left untouched because remote_sites is keyed
  # (for_each), not an ordered list.
  remote_sites = {
    "2" = {}
  }
}
```

> 💡 Because `remote_sites` is a `for_each` map keyed by `site_id`, removing an entry only destroys that one remote-site association — never the whole set.
</details>

<details><summary><strong>10 · Least-privilege operating model (documentation variant)</strong></summary>

```hcl
# Configure the provider with a login scoped to tenant-networking write on the
# tenant that owns the shadowed object — not a fabric-wide admin.
provider "aci" {
  # username    = "svc-tenant-admin"
  # private_key = var.apic_private_key  # signature auth avoids login-rate limits
  # cert_name   = "terraform-cert"
  # url         = "https://apic.example.com"
  # insecure    = false
}

module "multi_site" {
  source    = "git::https://github.com/microsoftexpert/terraform-aci-multi-site.git?ref=v1.0.0"
  parent_dn = "uni/tn-core-prod/BD-app-bd"
  remote_sites = {
    "2" = {}
  }
}
```

> 🔒 Fabric-level Multi-Site enrollment is a Nexus Dashboard Orchestrator action, out of scope for this module; day-2 changes to the association itself only need tenant-networking write.
</details>

<details><summary><strong>11 · Many objects shadowed from one definition (caller-side for_each)</strong></summary>

```hcl
locals {
  shadowed_objects = {
    "app-bd"  = { parent_dn = "uni/tn-core-prod/BD-app-bd", remote_sites = { "2" = {} } }
    "web-epg" = { parent_dn = "uni/tn-core-prod/ap-payments/epg-web", remote_sites = { "2" = {}, "3" = {} } }
  }
}

module "multi_site" {
  source   = "git::https://github.com/microsoftexpert/terraform-aci-multi-site.git?ref=v1.0.0"
  for_each = local.shadowed_objects

  parent_dn    = each.value.parent_dn
  remote_sites = each.value.remote_sites
}

output "associated_site_dns" {
  value = { for k, m in module.multi_site : k => m.id }
}
```

> 💡 Instantiate the module with `for_each` to manage a fleet of Multi-Site associations from a single, auditable map.
</details>

<details><summary><strong>12 · Reading outputs for downstream audit</strong></summary>

```hcl
module "multi_site" {
  source    = "git::https://github.com/microsoftexpert/terraform-aci-multi-site.git?ref=v1.0.0"
  parent_dn = "uni/tn-core-prod/BD-app-bd"
  remote_sites = {
    "2" = {}
    "3" = {}
  }
}

output "associated_site_dn" { value = module.multi_site.id }              # {parent_dn}/stAsc
output "remote_site_dns"    { value = module.multi_site.remote_site_dns } # { "2" = "...", "3" = "..." }
```

</details>

<details><summary><strong>13 · Wiring the local site_id alongside remote associations</strong></summary>

```hcl
module "multi_site" {
  source = "git::https://github.com/microsoftexpert/terraform-aci-multi-site.git?ref=v1.0.0"

  parent_dn = "uni/tn-core-prod/BD-app-bd"

  associated_site = {
    site_id = "1" # this fabric's own site identifier
  }

  remote_sites = {
    "2" = {}
  }
}
```

> ℹ️ `associated_site.site_id` records the *local* fabric's own identifier on the container; `remote_sites` keys are the identifiers of the *other* fabrics this object is shadowed into.
</details>

<details><summary><strong>14 · Wiring a VRF's DN from the VRF module directly</strong></summary>

```hcl
module "vrf" {
  source    = "git::https://github.com/microsoftexpert/terraform-aci-vrf.git?ref=v1.0.0"
  tenant_dn = module.tenant.id
  vrf       = { name = "core-vrf" }
}

module "multi_site" {
  source    = "git::https://github.com/microsoftexpert/terraform-aci-multi-site.git?ref=v1.0.0"
  parent_dn = module.vrf.id # <-- the VRF's DN becomes this module's parent_dn

  remote_sites = {
    "2" = { remote_vrf_pc_tag = "16387" }
  }
}
```

</details>

<details><summary><strong>15 · 🏗️ End-to-end composition — tenant → VRF → bridge domain → Multi-Site association</strong></summary>

```hcl
provider "aci" {
  # configured + authenticated by the caller; insecure = false in production
}

# 1) The keystone tenant — the root everything nests under.
module "tenant" {
  source = "git::https://github.com/microsoftexpert/terraform-aci-tenant.git?ref=v1.0.0"
  tenant = { name = "core-prod", description = "Core production tenant" }
}

# 2) A VRF in the tenant.
module "vrf" {
  source    = "git::https://github.com/microsoftexpert/terraform-aci-vrf.git?ref=v1.0.0"
  tenant_dn = module.tenant.id
  vrf       = { name = "core-vrf" }
}

# 3) A bridge domain bound to the VRF.
module "bd" {
  source        = "git::https://github.com/microsoftexpert/terraform-aci-bridge-domain.git?ref=v1.0.0"
  tenant_dn     = module.tenant.id
  bridge_domain = { name = "app-bd", relation_to_vrf = { vrf_name = "core-vrf" } }
  subnets       = { "10.0.1.1/24" = { ip = "10.0.1.1/24" } }
}

# 4) Shadow the bridge domain into two remote sites.
module "multi_site" {
  source    = "git::https://github.com/microsoftexpert/terraform-aci-multi-site.git?ref=v1.0.0"
  parent_dn = module.bd.id

  remote_sites = {
    "2" = { description = "DR site — East region" }
    "3" = { description = "DR site — West region" }
  }
}

output "associated_site_dn" { value = module.multi_site.id }
```

> 🏗️ One tenant, one VRF, one bridge domain in; a fabric-anchored, multi-site-shadowed bridge domain out. `module.bd.id` becomes this module's `parent_dn` — the same DN-composition pattern every sibling module uses.
</details>

## 📥 Inputs

| Name | Type | Required | Default | Description |
|---|---|:--:|---|---|
| `parent_dn` | `string` | ✅ | — | DN of the local object (bridge domain, application EPG, VRF, or external EPG) being shadowed into remote sites. |
| `associated_site` | `object({...})` | ❌ | `{}` | The site-association container's own metadata and optional local `site_id`. |
| `remote_sites` | `map(object({...}))` | ❌ | `{}` | Remote-site entries, keyed by remote `site_id`. |

<details><summary><strong>Full input schema (from <code>variables.tf</code>)</strong></summary>

```hcl
variable "parent_dn" {
  type = string # bridge domain | application EPG | VRF | external EPG DN
  # validation: matches one of the four supported DN shapes
}

variable "associated_site" {
  type = object({
    name        = optional(string, null)                     # optional display name
    site_id     = optional(string, null)                      # local/primary site identifier (numeric string)
    annotation  = optional(string, "orchestrator:terraform")  # ACI annotation marker (kept identifiable)
    name_alias  = optional(string, null)                      # GUI display alias
    description = optional(string, null)                      # free-form description
    owner_key   = optional(string, null)                      # client correlation key
    owner_tag   = optional(string, null)                      # client correlation tag
    annotations = optional(map(string), {})                   # tagAnnotation {key,value} pairs as a {key = value} map
    tags        = optional(map(string), {})                   # tagTag {key,value} pairs as a {key = value} map
  })
  default = {}
  # validation: name (if set) is 1-64 chars / ACI charset; site_id (if set) is numeric
}

variable "remote_sites" {
  type = map(object({
    annotation        = optional(string, "orchestrator:terraform")
    name              = optional(string, null)
    name_alias        = optional(string, null)
    description       = optional(string, null)
    owner_key         = optional(string, null)
    owner_tag         = optional(string, null)
    remote_pc_tag     = optional(string, null)                # normally provider-computed
    remote_vrf_pc_tag = optional(string, null)                # VRF-only per the live provider docs
    annotations       = optional(map(string), {})
    tags              = optional(map(string), {})
  }))
  default = {}
  # validation: every key (site_id) is numeric; every name (if set) is 1-64 chars / ACI charset
}
```

</details>

## 🧾 Outputs

| Output | Description | Notes |
|---|---|---|
| `id` | Site-association container DN (`{parent_dn}/stAsc`) | Primary reference for audits. |
| `name` | Container name, if set | For composition / audit. |
| `site_id` | Local site identifier of the container | For composition / audit. |
| `remote_site_dns` | Map of remote `site_id` → remote-site association DN | For audits / downstream reference. |

## 🧠 Architecture Notes

- **One keystone, one `for_each` child.** `aci_associated_site.this` is the single non-repeating resource; `aci_remote_site.this` is the repeating child, keyed by `site_id` so inserting or removing a remote site never disturbs the others.
- **The parent is polymorphic by design.** `parent_dn` accepts any of the four object types ACI Multi-Site supports; this module validates the DN's *shape* (one of four regex alternatives) since the provider itself exposes no type discriminator for the referenced object.
- **Two mechanisms, one chosen.** The provider lets `aci_associated_site` manage `remote_sites` either inline (a nested-set attribute) or as separate `aci_remote_site` resources. This module uses only the separate-resource form so callers get stable `for_each` addressing and a discoverable `remote_site_dns` output; it never populates the inline attribute.
- **`remote_vrf_pc_tag` is conditionally meaningful.** It only applies when `parent_dn` names a VRF; the module accepts it unconditionally (per the live schema) but documents the restriction rather than trying to enforce it in `validation {}`, since Terraform cannot see the live object type behind an arbitrary DN string.
- **Secure by omission.** The minimal call (a `parent_dn` and an empty `remote_sites` map) preserves the `orchestrator:terraform` annotation and creates no remote-site entries — nothing permissive is created by default.

## 🧱 Design Principles

| Concern | Secure default | How to opt out (deliberately) |
|---|---|---|
| `associated_site.annotation` / `remote_sites[*].annotation` | `orchestrator:terraform` — Terraform-managed objects stay identifiable in APIC | Extend the marker (e.g. add a team suffix); do not blank it. |
| `annotations` / `tags` (both resources) | `{}` — no user metadata managed, no spurious diffs | Populate the maps explicitly. |
| `remote_sites` | `{}` — no remote-site association forced | Add entries keyed by the remote `site_id`. |
| `associated_site.site_id` | `null` — no local site_id forced; provider default applies | Set it explicitly when the fabric's own site identifier matters to the caller. |
| Transport (provider) | This suite instructs callers to set `insecure = false` with CA trust | The provider default is `insecure = true`; do not keep it as a steady state. |
| Secrets | None accepted or emitted | n/a — neither object carries secret material; credentials are provider config. |

## 🚀 Runbook

```bash
# From the module directory (offline, no credentials, no backend):
terraform init -backend=false
terraform validate
terraform fmt -check
```

- Pin the module by immutable tag: `?ref=v1.0.0` — never a branch.
- This module is plan-only from the library's perspective. A human runs `terraform plan` / `apply` against a sub-production APIC from their own pipeline, with a login scoped to the permissions above. No cloud apply happens here.

## 🧪 Testing

The offline proof gate for this module:

- ✅ `terraform validate` — parses the module, resolves the `associated_site` and `remote_sites` object types, runs every `validation {}` block, and confirms every argument exists in the provider schema.
- ✅ `terraform fmt -check` — canonical formatting.
- ⛔ **Not exercised offline** (only a real `plan` / `apply` against an APIC covers these): whether `parent_dn` actually resolves to a bridge domain / EPG / VRF / external EPG (the regex checks shape only), whether the referenced `site_id` values are known to the fabric's Multi-Site domain, and the computed DNs returned as `id` / `remote_site_dns`.

## 💬 Example Output

```text
$ terraform output
id               = "uni/tn-core-prod/BD-app-bd/stAsc"
name             = ""
site_id          = "0"
remote_site_dns  = {
  "2" = "uni/tn-core-prod/BD-app-bd/stAsc/site-2"
  "3" = "uni/tn-core-prod/BD-app-bd/stAsc/site-3"
}
```

## 🔍 Troubleshooting

| Symptom | Cause | Fix |
|---|---|---|
| `parent_dn must be a bridge domain ... application EPG ... VRF ... or external EPG DN` | `parent_dn` doesn't match any of the four supported DN shapes | Pass the DN of an existing bridge domain, application EPG, VRF, or external EPG. |
| `remote_sites key (site_id) must be a non-negative integer` | A `remote_sites` map key isn't numeric | Key the map by the remote site's numeric identifier, e.g. `"2"`. |
| Apply fails creating `aci_remote_site` — parent not found | The site-association container (or the object at `parent_dn`) does not exist yet | Ensure the local object is created first (or in the same apply) before adding `remote_sites` entries. |
| Remote-site entry silently reverts or conflicts | The inline `remote_sites` attribute on `aci_associated_site` was also populated out of band | Manage remote sites only through this module's `remote_sites` map — never both mechanisms for the same `site_id`. |
| `Post ... 401` / authentication error | Provider not configured or wrong credentials | Configure the `aci` provider with valid credentials and `url`; prefer signature auth for automation. |
| TLS verification error against the APIC | `insecure = false` (correct) but no CA trust | Install the APIC's CA chain in the caller's trust store rather than reverting to `insecure = true`. |

## 🔗 Related Docs

- Cisco ACI provider — [`aci_associated_site`](https://registry.terraform.io/providers/CiscoDevNet/aci/latest/docs/resources/associated_site)
- Cisco ACI provider — [`aci_remote_site`](https://registry.terraform.io/providers/CiscoDevNet/aci/latest/docs/resources/remote_site)
- Cisco ACI provider — [provider configuration & authentication](https://registry.terraform.io/providers/CiscoDevNet/aci/latest/docs)
- Cisco APIC object model — classes `fvSiteAssociated` and `fvRemoteId` (ACI Multi-Site site association).
- Sibling modules: `terraform-aci-bridge-domain`, `terraform-aci-application-epg`, `terraform-aci-vrf`, `terraform-aci-l3-outside`.
- This module's `SCOPE.md` — the cross-module contract.

---

> 💙 *"Infrastructure as Code should be standardized, consistent, and secure."*
