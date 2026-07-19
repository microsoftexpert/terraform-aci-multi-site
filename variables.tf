variable "parent_dn" {
  type        = string
  description = <<-EOT
    Distinguished Name (DN) of the local, tenant-scoped object this Multi-Site
    association is created under. ACI Multi-Site can shadow four object types
    into a remote site, so parent_dn accepts any one of:

      - a bridge domain    : uni/tn-{name}/BD-{name}             (module.bridge_domain.id)
      - an application EPG : uni/tn-{name}/ap-{name}/epg-{name}  (module.application_epg.id)
      - a VRF               : uni/tn-{name}/ctx-{name}            (module.vrf.id)
      - an external EPG     : uni/tn-{name}/out-{name}/instP-{name} (module.l3_outside external-EPG output)

    Wired to the associated-site keystone's parent_dn — the resource's only
    parent attribute; there is no tenant_dn alternative to prefer. Required —
    the site-association container cannot exist without one of these parents.
  EOT

  validation {
    condition     = can(regex("^uni/tn-[^/]+/(BD-[^/]+|ap-[^/]+/epg-[^/]+|ctx-[^/]+|out-[^/]+/instP-[^/]+)$", var.parent_dn))
    error_message = "parent_dn must be a bridge domain (uni/tn-{t}/BD-{n}), application EPG (uni/tn-{t}/ap-{a}/epg-{n}), VRF (uni/tn-{t}/ctx-{n}), or external EPG (uni/tn-{t}/out-{l3out}/instP-{n}) DN."
  }
}

variable "associated_site" {
  description = <<-EOT
    The Multi-Site site-association container to manage (resource
    aci_associated_site, class fvSiteAssociated, DN {parent_dn}/stAsc).

    This object is the keystone of the module: it is the per-object anchor
    that individual remote-site entries (var.remote_sites) attach to. The
    minimal call (an empty object) produces the safe default: the
    Terraform orchestrator annotation is preserved and no local site_id is
    forced (the provider's own default applies).

    object({
      name        = optional(string, null)                     # Optional display name; fvSiteAssociated does not require one.
      site_id     = optional(string, null)                      # Primary/local site identifier (numeric string). null leaves the provider default ("0" / no site).
      annotation  = optional(string, "orchestrator:terraform")  # ACI annotation marker; preserved so Terraform-managed objects are identifiable in APIC.
      name_alias  = optional(string, null)                      # Display alias shown in the APIC GUI.
      description = optional(string, null)                      # Free-form description.
      owner_key   = optional(string, null)                      # Client key for entity correlation.
      owner_tag   = optional(string, null)                      # Client tag (e.g. who/what created the object).
      annotations = optional(map(string), {})                   # ACI tagAnnotation {key,value} pairs, given as a {key = value} map. Empty manages none.
      tags        = optional(map(string), {})                   # ACI tagTag {key,value} pairs, given as a {key = value} map. Empty manages none.
    })
  EOT

  type = object({
    name        = optional(string, null)
    site_id     = optional(string, null)
    annotation  = optional(string, "orchestrator:terraform")
    name_alias  = optional(string, null)
    description = optional(string, null)
    owner_key   = optional(string, null)
    owner_tag   = optional(string, null)
    annotations = optional(map(string), {})
    tags        = optional(map(string), {})
  })
  default = {}

  validation {
    condition     = var.associated_site.name == null || (length(var.associated_site.name) >= 1 && length(var.associated_site.name) <= 64)
    error_message = "associated_site.name, if set, must be 1-64 characters (the ACI managed-object name limit)."
  }
  validation {
    condition     = var.associated_site.name == null || can(regex("^[a-zA-Z0-9_.:-]+$", var.associated_site.name))
    error_message = "associated_site.name, if set, may contain only letters, digits, and the characters _ . : - (ACI naming rules; no spaces)."
  }
  validation {
    condition     = var.associated_site.site_id == null || can(regex("^[0-9]+$", var.associated_site.site_id))
    error_message = "associated_site.site_id, if set, must be a non-negative integer given as a string, e.g. \"0\"."
  }
}

variable "remote_sites" {
  description = <<-EOT
    Remote-site associations under the site-association container (resource
    aci_remote_site, class fvRemoteId, DN {associated_site DN}/site-{site_id}),
    as a map keyed by the remote site identifier (site_id, a non-negative
    integer given as a string). Each entry shadows the local object named by
    parent_dn into that remote site. Empty (the default) creates no remote
    associations.

    map(object({
      annotation        = optional(string, "orchestrator:terraform")  # ACI annotation marker; preserved so Terraform-managed objects are identifiable in APIC.
      name              = optional(string, null)                      # Optional display name; fvRemoteId does not require one.
      name_alias        = optional(string, null)                      # Display alias shown in the APIC GUI.
      description       = optional(string, null)                      # Free-form description.
      owner_key         = optional(string, null)                      # Client key for entity correlation.
      owner_tag         = optional(string, null)                      # Client tag (e.g. who/what created the object).
      remote_pc_tag     = optional(string, null)                      # Policy class tag (pcTag) of the remote object. Normally provider-computed; set only for advanced pcTag reconciliation.
      remote_vrf_pc_tag = optional(string, null)                      # Policy class tag (pcTag) of the remote VRF. Only meaningful when parent_dn is a VRF (uni/tn-{t}/ctx-{n}).
      annotations       = optional(map(string), {})                   # ACI tagAnnotation {key,value} pairs, given as a {key = value} map. Empty manages none.
      tags              = optional(map(string), {})                   # ACI tagTag {key,value} pairs, given as a {key = value} map. Empty manages none.
    }))
  EOT

  type = map(object({
    annotation        = optional(string, "orchestrator:terraform")
    name              = optional(string, null)
    name_alias        = optional(string, null)
    description       = optional(string, null)
    owner_key         = optional(string, null)
    owner_tag         = optional(string, null)
    remote_pc_tag     = optional(string, null)
    remote_vrf_pc_tag = optional(string, null)
    annotations       = optional(map(string), {})
    tags              = optional(map(string), {})
  }))
  default = {}

  validation {
    condition     = alltrue([for k, r in var.remote_sites : can(regex("^[0-9]+$", k))])
    error_message = "Every remote_sites key (site_id) must be a non-negative integer given as a string, e.g. \"12\"."
  }
  validation {
    condition = alltrue([
      for k, r in var.remote_sites : r.name == null || (length(r.name) >= 1 && length(r.name) <= 64)
    ])
    error_message = "Every remote_sites[*].name, if set, must be 1-64 characters (the ACI managed-object name limit)."
  }
  validation {
    condition = alltrue([
      for k, r in var.remote_sites : r.name == null || can(regex("^[a-zA-Z0-9_.:-]+$", r.name))
    ])
    error_message = "Every remote_sites[*].name, if set, may contain only letters, digits, and the characters _ . : - (ACI naming rules; no spaces)."
  }
}
