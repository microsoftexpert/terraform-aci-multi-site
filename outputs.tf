output "id" {
  description = <<-EOT
    Distinguished Name (DN) of the site-association container —
    {parent_dn}/stAsc. This is the primary cross-module reference; no
    sibling module in this suite currently consumes it as a parent DN, but it
    identifies the Multi-Site anchor for the object at var.parent_dn.
  EOT
  value       = aci_associated_site.this.id
}

output "name" {
  description = "The site-association container's name (fvSiteAssociated.name), if set."
  value       = aci_associated_site.this.name
}

output "site_id" {
  description = "The primary/local site identifier of the site-association container (fvSiteAssociated.site_id)."
  value       = aci_associated_site.this.site_id
}

output "remote_site_dns" {
  description = "Map of remote site_id => remote-site association DN (fvRemoteId) for every managed entry."
  value       = { for k, r in aci_remote_site.this : k => r.id }
}
