# ── Keystone: the site-association container ────────────────────────────────────
# The site-association container (fvSiteAssociated) is the per-object anchor for
# ACI Multi-Site: it hangs directly under the local, tenant-scoped object being
# shadowed into remote sites (a bridge domain, application EPG, VRF, or external
# EPG), at DN {parent_dn}/stAsc. It carries no required fields of its own beyond
# its parent — the individual remote-site entries below are what give it meaning.
# The parent is referenced through parent_dn, the only parent attribute this
# resource exposes in the live schema.
resource "aci_associated_site" "this" {
  parent_dn = var.parent_dn

  name    = var.associated_site.name
  site_id = var.associated_site.site_id

  annotation  = var.associated_site.annotation
  name_alias  = var.associated_site.name_alias
  description = var.associated_site.description
  owner_key   = var.associated_site.owner_key
  owner_tag   = var.associated_site.owner_tag

  # ACI metadata lists (tagAnnotation / tagTag). Accepted as {key = value} maps for
  # ergonomics and converted to the provider's {key, value} object shape. Left
  # unmanaged (null) when empty so the module never fights provider-computed state.
  annotations = length(var.associated_site.annotations) > 0 ? [
    for k, v in var.associated_site.annotations : { key = k, value = v }
  ] : null
  tags = length(var.associated_site.tags) > 0 ? [
    for k, v in var.associated_site.tags : { key = k, value = v }
  ] : null

  # The provider also exposes remote_sites as an inline nested-set attribute on
  # this same resource, duplicating the shape of the separate aci_remote_site
  # resource below. This module manages remote-site entries exclusively as
  # separate aci_remote_site.this children so the two mechanisms never fight
  # over the same site_id entries; the inline attribute is intentionally left
  # unmanaged here.
}

# ── Children: remote-site associations ──────────────────────────────────────────
# One aci_remote_site (fvRemoteId) per entry, iterated with for_each over a
# keyed map so inserts/removals of a remote site never churn the whole set and
# addressing stays stable. Each entry shadows the local object named by
# var.parent_dn into the remote site identified by its map key (site_id).
resource "aci_remote_site" "this" {
  for_each = var.remote_sites

  parent_dn = aci_associated_site.this.id
  site_id   = each.key

  annotation        = each.value.annotation
  name              = each.value.name
  name_alias        = each.value.name_alias
  description       = each.value.description
  owner_key         = each.value.owner_key
  owner_tag         = each.value.owner_tag
  remote_pc_tag     = each.value.remote_pc_tag
  remote_vrf_pc_tag = each.value.remote_vrf_pc_tag

  annotations = length(each.value.annotations) > 0 ? [
    for k, v in each.value.annotations : { key = k, value = v }
  ] : null
  tags = length(each.value.tags) > 0 ? [
    for k, v in each.value.tags : { key = k, value = v }
  ] : null
}
