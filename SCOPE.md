# SCOPE.md — terraform-aci-multi-site

## Design intent

This module manages an ACI **Multi-Site site-association container** together with the individual
**remote-site associations** hung under it, as one coherent unit. The container
(`aci_associated_site`, class `fvSiteAssociated`, DN `{parent_dn}/stAsc`) is the keystone: it is the
per-object anchor that ACI Multi-Site creates when a local, tenant-scoped object — a bridge domain,
application EPG, VRF, or external EPG — is shadowed into one or more remote fabrics. Each remote-site
entry (`aci_remote_site`, class `fvRemoteId`, DN `{associated_site DN}/site-{site_id}`) is meaningless
without that container, so it lives here as a `for_each` child keyed by the remote site's identifier.
The local object being shadowed is owned by its own module and consumed by reference.

## In scope

- `aci_associated_site.this` — the site-association container (single keystone), class `fvSiteAssociated`,
  including the metadata tail (`annotation`, `name_alias`, `description`, `owner_key`, `owner_tag`), the
  local `site_id`, and the `annotations` / `tags` key-value lists.
- `aci_remote_site.this` — remote-site associations (class `fvRemoteId`), `for_each` over a typed
  `remote_sites` map keyed by remote site identifier (`site_id`).

## Out of scope / consumed by DN

- The local object being shadowed into remote sites — a bridge domain (`terraform-aci-bridge-domain`), an
  application EPG (`terraform-aci-application-epg`), a VRF (`terraform-aci-vrf`), or an external EPG (owned by
  `terraform-aci-l3-outside`) — is owned by its own module and consumed as this module's `parent_dn`.
- The remote site definitions themselves (the fabric-level Multi-Site/Nexus-Dashboard-Orchestrator site
  registry) are configured at the Multi-Site Orchestrator layer, outside this module and outside a single
  APIC's object model; this module only creates the per-object association that references a remote
  `site_id` that already exists at the fabric level.

## Consumes

| Input | Type | Source module |
|---|---|---|
| `parent_dn` | string (DN) | terraform-aci-bridge-domain \| terraform-aci-application-epg \| terraform-aci-vrf \| terraform-aci-l3-outside (external EPG) |
| `associated_site` | `object({...})` | caller (container metadata + optional local `site_id`) |
| `remote_sites` | `map(object({...}))` | caller (keyed by remote `site_id`) |

## 🔑 Required APIC Roles & Privileges

- Role `tenant-admin` (or a custom role with **tenant-networking** write privilege) scoped to the tenant's
  security domain, to create/modify the site-association container and its remote-site entries — the
  associated object (BD, EPG, VRF, external EPG) always lives inside a tenant.
- Read on the parent object named by `parent_dn`.
- Enrolling the fabric and its remote sites into a Multi-Site domain is a fabric-wide administrative action
  performed through Nexus Dashboard Orchestrator / Multi-Site Orchestrator, not through this module or a
  single APIC's RBAC model.

## Cisco ACI Prerequisites

- A reachable APIC (`ACI_URL`) with the provider configured and authenticated by the caller (never in this
  module); in production, `insecure = false` with proper CA trust.
- The parent object named by `parent_dn` (bridge domain, application EPG, VRF, or external EPG) already
  exists so the provider's DN validation passes.
- The fabric is already enrolled in a Multi-Site domain (via Nexus Dashboard Orchestrator / Multi-Site
  Orchestrator) and every `site_id` referenced in `remote_sites` corresponds to a remote site already known
  to that domain — this module creates the per-object association, not the site registration itself.
- The target APIC release compatible with the `~> 2.20` provider supports Multi-Site site association for
  the chosen parent object type.

## Emits

| Output | Description | Consumed by |
|---|---|---|
| `id` | Site-association container DN (`{parent_dn}/stAsc`) | audits / downstream reference |
| `name` | Container name, if set | composition / audit |
| `site_id` | Local site identifier of the container | composition / audit |
| `remote_site_dns` | Map of remote `site_id` → remote-site association DN | audits / downstream reference |

## Provider gotchas

- `parent_dn` accepts four different underlying object types (bridge domain, application EPG, VRF, external
  EPG) — the provider exposes no type discriminator, so this module validates only the DN *shape*, not the
  live object type.
- `aci_associated_site` also exposes an inline `remote_sites` nested-set attribute that duplicates the shape
  of the separate `aci_remote_site` resource. This module manages remote-site entries exclusively as
  separate `aci_remote_site.this` children and leaves the inline attribute unmanaged — using both
  mechanisms for the same `site_id` would fight over the same underlying object.
- `remote_vrf_pc_tag` (on `aci_remote_site`) is documented as present only when the associated object is a
  VRF (`uni/tn-{tenant}/ctx-{name}`); leave it `null` for bridge-domain/EPG/external-EPG-scoped associations.
- `remote_pc_tag` and `remote_vrf_pc_tag` are ordinarily provider-computed (learned pcTag values); this
  module exposes them as inputs only for advanced reconciliation scenarios — leave both `null` in the
  common case.
- Both `aci_associated_site` and `aci_remote_site` are migrated (plugin-framework) resources: `annotations`
  / `tags` are typed `{key, value}` sets, assigned with `=`, not HCL blocks.
- `site_id` is typed as a string in the provider though it represents an integer; this module validates it
  is numeric (both the container's own `site_id` and every `remote_sites` map key) at plan time.
- Neither resource in this module carries a `relation_to_*` typed relation — both are DN-parented objects,
  not relationship attributes — but `parent_dn` (and, for `aci_remote_site`, the container's own DN) must
  already exist for `validate_relation_dn`-style parent checks to pass at apply.

## Design decisions

- Per this module suite's composite convention, the keystone is `aci_associated_site.this` and remote-site
  entries are a `for_each` map keyed by a stable natural key (`site_id`), never `count`, so adding or
  removing one remote site never churns the others.
- **Correction versus the initial resource-role assumption:** the live provider docs show
  `aci_remote_site.parent_dn` pointing at an `aci_associated_site` DN (`{associated_site DN}/site-{id}`),
  not the reverse — `aci_associated_site` is structurally the parent in the ACI Management Information Tree.
  This module therefore treats `aci_associated_site` as the single keystone and `aci_remote_site` as its
  `for_each` child, matching the live DN hierarchy rather than resource-name intuition.
- Per this suite's secure-by-default convention, the minimal call preserves the `orchestrator:terraform`
  annotation and forces no local `site_id` or remote associations — nothing is created by default beyond
  the container itself.
- Per this suite's type-is-the-contract convention, `parent_dn` is validated against all four supported DN
  shapes, every `site_id` is validated numeric, and `annotations` / `tags` are accepted as `{key = value}`
  maps and converted to the provider's list shape.
- Per this suite's scope convention, the module takes only the local object's DN as its parent input and no
  provider configuration — authentication is the caller's concern.
