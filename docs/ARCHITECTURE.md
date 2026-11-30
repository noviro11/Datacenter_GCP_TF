# Datacenter architecture

![GCP datacenter architecture](architecture.svg)

The diagram shows one environment (`dev`) and the Phase 2 admin hub, drawn the way Google Cloud reference architectures are drawn. There are three environments, `dev`, `qa` and `prod`, and each one is a complete copy of this picture in its own VPC, built from the same code.

## How a request flows
The numbers match the blue badges in the diagram.

1. The visitor's browser looks up the site name (`<ip-with-dashes>.sslip.io`, or our own domain once we have one) and gets back the public IP of the external load balancer. There's no public DNS zone of ours (see [Site name and HTTPS](#site-name-and-https-no-public-dns-zone)).
2. The browser sends the HTTPS request to the **external load balancer**, which holds the Google-managed certificate. **Cloud Armor** checks it first: it blocks attacks (SQL injection, XSS) and rate-limits each visitor.
   - A **load balancer** is a traffic dispatcher: one address in front of several VMs. It sends each request to a VM that is up and skips any VM that fails its health check.
   - **External** means it faces the internet (visitors to web). **Internal** means it's private, inside the VPC (web to app).
3. The load balancer sends the request to a healthy **web VM** in the web subnet. The VMs are spread over 3 zones.
4. The web VMs call the **app VMs** (app subnet) through the **internal load balancer** (`10.2.2.250`), on port 8080 only.
5. The app VMs query **Cloud SQL** over SSL, using its private name `db.dev.internal`. Cloud SQL lives in a **Google-managed network**, reached through the **PSA** (Private Service Access) peering. It has no public access.
6. The app VMs read the database password from **Secret Manager**. **Cloud KMS** holds our key, which encrypts the database.

The answer travels back the same way. Each tier only talks to its neighbour, so the web tier never reaches the database directly.

## How admins get in
- No VM has a public IP, so nobody can SSH in from the internet.
- Admins go through **IAP**: Google checks their identity, then opens a tunnel to a web or app VM.
- The firewall only accepts SSH (port 22) from the IAP range `35.235.240.0/20`.
- Who can use IAP is set in `ssh_admins` (`terraform.tfvars`).

## Environments
| Environment | VPC range | Web subnet | App subnet | PSA range (Cloud SQL) | Status |
|---|---|---|---|---|---|
| `dev` | `10.2.0.0/16` | `10.2.1.0/24` | `10.2.2.0/24` | `10.2.240.0/20` | Deployed |
| `qa` | `10.3.0.0/16` | `10.3.1.0/24` | `10.3.2.0/24` | `10.3.240.0/20` | Deployed (2026-11-29) |
| `prod` | `10.1.0.0/16` | `10.1.1.0/24` | `10.1.2.0/24` | `10.1.240.0/20` | Deployed (2026-11-29), HA database |

- **qa** is where changes get tested before they reach prod. The socio formador asked for it.
- Every environment gets its own VPC, VMs, load balancers, Cloud SQL, KMS key, secret, private DNS zone and alerts. The names start with the environment (`qa-vpc`, `qa-sql-xxxx`, ...).
- The ranges never overlap. That's needed to connect the environments through the Phase 2 hub.
- To build one, uncomment its entry in `terraform.tfvars`, then `plan`, review, `apply`. The `prod` entry is already stricter: `REGIONAL` (HA) Cloud SQL with `deletion_protection = true`, `e2-small` VMs, 2-5 per tier.
- Overlapping ranges are refused at `plan` time (validation on `environments`).

## Network layout (dev)
| Range | Use |
|---|---|
| `10.2.0.0/16` | Whole `dev-vpc` |
| `10.2.1.0/24` | Web subnet |
| `10.2.2.0/24` | App subnet (also holds the internal load balancer, `10.2.2.250`) |
| `10.2.240.0/20` | PSA range: private link to Google-managed services (Cloud SQL) |

There's no data subnet. The database is Cloud SQL, which Google runs in its own network and gives a private IP from the PSA range. A subnet for database VMs was never used, so it was removed. If we ever run our own data VMs (a cache, batch workers), we add it back with one line in `modules/datacenter/main.tf`.

## Private DNS
DNS is a phone book: it turns a name into an IP.
- Zone `dev.internal.` contains `db.dev.internal` (Cloud SQL) and `app.dev.internal` (the internal load balancer). qa gets `qa.internal.` and prod gets `prod.internal.`.
- It's visible **only inside that environment's VPC**. From the internet, and from the other environments, these names don't exist. So a dev server can never resolve or reach the prod database.
- The app connects to `db.dev.internal` instead of a hard-coded IP. If the database is recreated or restored and gets a new IP, we update one record, not every VM.

## Site name and HTTPS (no public DNS zone)
A public DNS zone was in the code to get a name for the site, mainly because **HTTPS needs a name**: Google-managed certificates are issued for a name, never for a bare IP. We have no domain, so the zone could never be turned on, and it was removed. HTTPS works without it:
- Each environment's certificate is issued for `<ip-with-dashes>.sslip.io` (i.e: `8-232-237-84.sslip.io`). **sslip.io** is a free public DNS service that answers every name with the IP written in it, so the name points to our load balancer without any zone of ours. Google checks the name resolves to the LB and issues the certificate (15-60 minutes after apply), then renews it by itself.
- The HTTPS proxy only accepts **TLS 1.2+ with modern ciphers** (`<env>-web-lb-tls` SSL policy).
- Until the certificate is `ACTIVE`, port 80 keeps serving the site. Then `https_redirect = true` makes port 80 only redirect to `https://<certificate name>`, and the uptime check switches to HTTPS on 443 and also validates the certificate (an expired certificate counts as "down"). Dev runs this way since 2026-11-29.
- **When the client gives us a domain**: set `domain = "www.example.com"` on the environment and have whoever runs that domain's DNS add one A record to the LB IP. The certificate switches to that name. Still no zone for us to run.
- If the LB is ever recreated, its IP and therefore the sslip.io name change; Terraform issues a new certificate for the new name.

## Phase 2: hub and bastion (NCC)
```
                 IAP (admins)
                     │ :22
              ┌──────▼──────┐
              │   hub-vpc   │  10.0.0.0/16, bastion subnet 10.0.1.0/24
              │ hub-bastion │  no public IP, CMEK disk, OS Login
              └──────┬──────┘
          NCC star   │   (center)
     ┌───────────────┼───────────────┐
  dev-vpc (edge)  qa-vpc (edge)  prod-vpc (edge)
```
- **Hub VPC** (`modules/hub`): one subnet, one bastion VM, firewall = IAP to the bastion on 22, deny everything else. Built from the same blocks as an environment (vpc, subnet, service_account, firewall, kms_key).
- **NCC in STAR topology** (`modules/ncc`): the hub is the *center*, each environment an *edge*. Edges exchange routes only with the center, so **dev and prod can never reach each other** (a mesh, NCC's default, would connect them).
- Each environment gets one extra firewall rule, `<env>-allow-bastion-ssh`: SSH from the bastion subnet to its web and app VMs.
- **Databases stay out of reach**: Cloud SQL sits behind the PSA peering, and a VPC spoke never exports peering routes, so the bastion has no route to any database. Only each environment's own app tier talks to its Cloud SQL.
- Turn it on: uncomment `hub` in `terraform.tfvars`, `plan`, review, `apply`. Ranges must not overlap: hub `10.0.0.0/16`, prod `10.1`, dev `10.2`, qa `10.3`.

## Security building blocks
- **Firewall**: deny all incoming traffic by default (priority 65000, logged), then allow only:
  - Google load balancer health checks to web (80) and app (8080)
  - IAP to web and app (22)
  - web to app (8080)
- **Egress rule** `dev-deny-web-to-db`: web VMs can't send anything to the PSA range (`10.2.240.0/20`). Cloud SQL sits behind the PSA peering, so the ingress rules don't protect it, and outgoing traffic is allowed by default in GCP. Found by testing from inside a web VM (port 5432 was open), fixed, then proven: the same test is blocked and logged as `DENIED`.
- Rules target **service accounts** (`dev-web-sa`, `dev-app-sa`), not IPs, so they keep working when VMs are replaced.
- **Service accounts**: one identity per tier, with only log and metric write rights.
- **Cloud NAT**: web and app can reach the internet for updates, but nothing can come in.
- **Secret Manager**: holds the database password. Only `dev-app-sa` can read it.
- **Cloud KMS**: our own encryption key (CMEK) for the database, rotated every 90 days.
- **DNS**: private names inside each VPC only; no public zone (the site name comes from sslip.io or the client's domain).
- **HTTPS**: Google-managed certificate, TLS 1.2+ only (`MODERN` SSL policy).
- **Alerts**: emailed to `alert_emails` (site down, secret read by a non-app identity).
- **Monitoring and logging**: an uptime check on the site plus alerts; security events (Cloud Armor blocks, firewall denies, IAP, secret reads, IAM changes) are copied to the `security-logs` bucket for 90 days.

## Reading the diagram
It follows Google Cloud's architecture diagram conventions:
- **Grey frame**: Google Cloud. **White frame**: our project.
- **Dashed blue frame**: the region (`us-central1`).
- **Green frames**: VPC networks: `dev-vpc` (the environment) and, on the left, the hub VPC with the bastion. **Dashed green frames**: subnets; the VMs inside get their IPs from the subnet's range.
- **Yellow frame**: a network run by Google. Cloud SQL lives there, and we reach it through the PSA peering.
- **Cards with a blue hexagon**: Google Cloud products. **Grey circles**: people.
- Cards **outside the region** are global (site name, external load balancer, Cloud Armor, IAP) or project-wide (Monitoring, Logging).
- **Solid blue arrows with numbers**: a visitor's request, in order (see "How a request flows").
- **Dashed purple arrows**: admin access through IAP, straight to the VMs or to the hub bastion. It ends at the VMs and gives no access to the database by itself.
  - Note: an admin logged in to an app VM acts with that VM's identity (`dev-app-sa`), which can read the DB password. Keep `ssh_admins` small; every IAP connection is logged.
- **Solid green lines with dots**: Network Connectivity Center spoke links. The hub VPC is the center, every environment an edge (qa and prod attach the same way as dev).
- **Dotted grey lines**: "attached to" (Cloud Armor on the load balancer) or "encrypts" (KMS on Cloud SQL).
- **Grey "Phase 2" pill**: the admin hub, added in Phase 2 (deployed).

## Status
| Piece | Status |
|---|---|
| APIs, VPC, web + app subnets, firewall, service accounts, NAT, PSA | Deployed |
| Data subnet `dev-data-subnet` | Deleted (2026-11-29); nothing ran in it |
| IAP access list (`iap_access` module) | Deployed, one admin account |
| KMS key ring + key (90-day rotation), Cloud SQL agent allowed to use it | Deployed (step 22) |
| Secret Manager: generated DB password `dev-db-password`, readable by `dev-app-sa` only | Deployed (step 23) |
| Cloud SQL: Postgres 16, private IP only (`10.2.240.5`), SSL required, KMS-encrypted, backups + point-in-time recovery, audit log flags | Deployed (step 24) |
| VMs: hardened template + autoscaled, self-healing group per tier (web nginx :80, app API :8080), 1-3 VMs over 3 zones | Deployed (steps 25-26) |
| Internal load balancer: app tier behind fixed private IP `10.2.2.250`; nginx forwards `/api/` to it | Deployed (step 27) |
| External load balancer: global public IP on port 80, request logs | Deployed (step 28) |
| Cloud Armor: OWASP SQL injection + XSS rules (403), rate limit 100 req/min per IP (429) | Deployed (step 29) |
| Private DNS zone `dev.internal.`: `db.dev.internal` (Cloud SQL), `app.dev.internal` (internal LB) | Deployed (step 30) |
| App → DB: password read from Secret Manager as `dev-app-sa`, Postgres over SSL via `db.dev.internal` | Deployed |
| Monitoring: uptime check every 60 s + "site down" alert; Secret Manager audit logs (read, write, admin read) + "secret read by a non-app identity" alert | Deployed (step 31) |
| Security log bucket `security-logs` (90 days) + sink (Cloud Armor blocks, firewall denies, IAP, secret access, IAM changes); readable only with `roles/logging.viewAccessor` | Deployed (step 31) |
| Public DNS zone | Removed: we have no domain, and HTTPS works without it (sslip.io) |
| `qa` environment (`10.3.0.0/16`) | Deployed (2026-11-29) |
| HTTPS on the external load balancer (managed certificate, TLS 1.2+), HTTP→HTTPS redirect, uptime check over HTTPS | Deployed on dev: https://8-232-237-84.sslip.io |
| Email notification channels (`alert_emails`) on every alert | In code; list empty |
| `prod` environment: HA Cloud SQL, deletion protection, `e2-small` VMs, 2-5 per tier | Deployed (2026-11-29) |
| Phase 2: hub VPC + bastion + NCC star | Deployed (2026-11-29). Tested: the bastion reaches dev, qa and prod VMs on 22 and no database; a dev VM reaches neither prod, qa nor the bastion |
| Demo site (all environments): how it works, live request path, live security tests, admin view | Deployed (2026-11-29) |

## How the code maps to the picture
- `modules/<name>/`: one building block each (vpc, subnet, firewall, router_nat, psa, dns_zone, hub, bastion, ncc, ...).
- `modules/datacenter/`: assembles the blocks into one environment (everything inside the region frame).
- Root `main.tf`: turns on the APIs, sets IAP access once per project, builds one datacenter per entry in `environments`, the alert email channels, and (Phase 2) the hub + NCC once for all of them.
- `terraform.tfvars`: the values (project, region, admins, `alert_emails`, `hub`, environments). Adding qa or prod means uncommenting its entry.
