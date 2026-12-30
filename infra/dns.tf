data "cloudflare_zone" "site" {
  filter = {
    name = "ks-infra.dev"
  }
}

resource "cloudflare_dns_record" "api" {
  zone_id = data.cloudflare_zone.site.zone_id
  name    = "api.ks-infra.dev"
  type    = "CNAME"
  content = "ghs.googlehosted.com"
  ttl     = 1
  proxied = false
}
