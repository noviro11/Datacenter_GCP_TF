# Datacenter architecture

![Finished dev datacenter](architecture.svg)

Target layout of one environment (`dev`) at the end of Phase 1. Each environment is a full copy of this picture in its own VPC.

## How a request flows
- **Visitors** reach the **external load balancer**, protected by **Cloud Armor** (blocks attacks, rate limits).
  - A **load balancer** is a traffic dispatcher: one address in front of several VMs. It sends each request to a VM that is up and skips any VM that fails its health check.
  - **External** = faces the internet (visitors to web). **Internal** = private, inside the VPC (web to app).
- The load balancer sends the request to the **web VMs** (web subnet), which serve the pages.
- Web VMs call the **app VMs** (app subnet) through the **internal load balancer**, on port 8080 only.
- App VMs read and write data in **Cloud SQL** through the **PSA range**, a private link to Google's network (no public access).
- App VMs read the database password from **Secret Manager**; **KMS** holds the key that encrypts the database.
- The answer travels back the same way. Each tier only talks to its neighbour: web never reaches the database directly.

## How admins get in
- No VM has a public IP, so nobody can SSH in from the internet.
- Admins go through **IAP**: Google checks their identity, then opens a tunnel to a web or app VM.
- The firewall only accepts SSH (port 22) from the IAP range `35.235.240.0/20`.
- Who can use IAP is set in `ssh_admins` (`terraform.tfvars`). Empty means nobody.

## Network layout (dev)
| Range | Use |
|---|---|
| `10.2.0.0/16` | Whole `dev-vpc` |
| `10.2.1.0/24` | Web subnet |
| `10.2.2.0/24` | App subnet |
| `10.2.3.0/24` | Data subnet (reserved, no internet access) |
| `10.2.240.0/20` | PSA range: private link to Google-managed services (Cloud SQL) |

Prod will use `10.1.0.0/16` with the same split, so the ranges never overlap.

## Security building blocks
- **Firewall**: deny all incoming traffic by default (priority 65000, logged), then allow only:
  - Google load balancer health checks to web (80) and app (8080)
  - IAP to web and app (22)
  - web to app (8080)
- **Egress rule** `dev-deny-web-to-db`: web VMs can't send anything to the PSA range (`10.2.240.0/20`). Cloud SQL sits behind the PSA peering, so the ingress rules don't protect it, and outgoing traffic is allowed by default in GCP. Found by testing from inside a web VM (port 5432 was open), fixed, then proven: the same test is blocked and logged as `DENIED`.
- Rules target **service accounts** (`dev-web-sa`, `dev-app-sa`), not IPs, so they keep working when VMs are replaced.
- **Service accounts**: one identity per tier, with only log and metric write rights.
- **Cloud NAT**: web and app can reach the internet for updates, but nothing can come in. The data subnet has no NAT.
- **Secret Manager**: holds the database password. Only `dev-app-sa` can read it.
- **KMS**: our own encryption key (CMEK) for the database.
- **Private DNS**: internal names like `db.dev.internal` instead of hard-coded IPs.
- **Monitoring**: uptime check on the load balancer plus alert policies; a **log sink** collects the logs in one place.

## Colours in the diagram
- **Gray**: people (visitors, admins)
- **Teal**: inside our network (`dev-vpc`)
- **Dashed teal**: a subnet; the VMs inside it get their IPs from its range
- **Coral**: run by Google (we use it, Google maintains it)
- `dev-web-sa` / `dev-app-sa` under the VMs: the service account (identity) each tier runs as
- **Solid gray arrows**: site traffic and data, from visitors down to the database
- **Dashed purple arrows**: admin access through IAP; it ends at the VMs and gives no access to the database by itself
  - Note: an admin logged in to an app VM acts with that VM's identity (`dev-app-sa`), which can read the DB password. Keep `ssh_admins` small; every IAP connection is logged.

## Status
| Piece | Status |
|---|---|
| APIs, VPC, subnets, firewall, service accounts, NAT, PSA | Deployed (`terraform plan` shows no changes) |
| IAP access list (`iap_access` module) | In code, list empty |
| KMS key ring + key (90-day rotation), Cloud SQL agent allowed to use it | Deployed (step 22) |
| Secret Manager: generated DB password `dev-db-password`, readable by `dev-app-sa` only | Deployed (step 23) |
| Cloud SQL: Postgres 16, private IP only (`10.2.240.3`), SSL required, KMS-encrypted, backups + point-in-time recovery, audit log flags | Deployed (step 24) |
| VMs: hardened template + autoscaled, self-healing group per tier (web nginx :80, app API :8080), 1-3 VMs over 3 zones | Deployed (steps 25-26) |
| Internal load balancer: app tier behind fixed private IP `10.2.2.250`; nginx forwards `/api/` to it | Deployed (step 27) |
| External load balancer: global public IP on port 80 (HTTP only, HTTPS needs a domain), request logs | Deployed (step 28) |
| Cloud Armor: OWASP SQL injection + XSS rules (403), rate limit 100 req/min per IP (429) | Deployed (step 29) |
| Private DNS zone `dev.internal.`: `db.dev.internal` (Cloud SQL), `app.dev.internal` (internal LB) | Deployed (step 30) |
| App → DB: password read from Secret Manager as `dev-app-sa`, Postgres over SSL via `db.dev.internal` | Deployed |
| Monitoring: uptime check every 60 s + "site down" alert; Secret Manager audit logs (read, write, admin read) + "secret read by a non-app identity" alert | Deployed (step 31) |
| Security log bucket `security-logs` (90 days) + sink (Cloud Armor blocks, firewall denies, IAP, secret access, IAM changes); readable only with `roles/logging.viewAccessor` | Deployed (step 31) |
| Prod environment + hub (NCC) | Phase 2 |

## How the code maps to the picture
- `modules/<name>/`: one building block each (vpc, subnet, firewall, router_nat, psa, service_account, iap_access, ...).
- `modules/datacenter/`: assembles the blocks into one environment (everything inside the `dev-vpc` box).
- Root `main.tf`: turns on the APIs, sets IAP access once per project, and builds one datacenter per entry in `environments`.
- `terraform.tfvars`: the values (project, region, environments, admins). Adding prod means uncommenting its entry.
