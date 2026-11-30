# GCP Datacenter in Terraform

A full 3-tier datacenter (web → app → database) on Google Cloud, built entirely from Terraform code. Each environment (`dev`, `qa`, `prod`) is a complete copy in its own VPC, secure by default: no VM has a public IP, all incoming traffic is denied unless explicitly allowed, and the database is only reachable over a private link.

- GCP project: `terraform-datacenter-511721`
- Region: `us-central1`
- Terraform state: GCS bucket `terraform-datacenter-511721-tfstate` (shared by the team)

## Architecture

![Dev datacenter architecture](docs/architecture.svg)

Full explanation (request flow, network ranges, security building blocks): [docs/ARCHITECTURE.md](docs/ARCHITECTURE.md).

### Status

| Piece | Status |
|---|---|
| APIs, VPC, web + app subnets, firewall, service accounts, Cloud NAT, PSA range | Deployed (the unused data subnet was deleted on 2026-11-29) |
| IAP access list (`ssh_admins`) | Deployed, one admin account |
| KMS key (CMEK, 90-day rotation) | Deployed |
| Secret Manager: generated DB password | Deployed |
| Cloud SQL: Postgres 16, private IP only, SSL, KMS, backups | Deployed |
| VMs + autoscaling (MIG): no public IP, Shielded VM, OS Login, own service account per tier | Deployed |
| Internal load balancer (web → app, fixed IP `10.2.2.250`), external load balancer (public, HTTP only), Cloud Armor (OWASP SQLi/XSS + 100 req/min per IP) | Deployed |
| Private DNS: `db.dev.internal`, `app.dev.internal` | Deployed |
| HTTPS on the external load balancer: Google-managed certificate for `<ip-with-dashes>.sslip.io` (or our own domain), TLS 1.2+ policy; no public DNS zone needed (why: [docs/ARCHITECTURE.md](docs/ARCHITECTURE.md#site-name-and-https-no-public-dns-zone)). Dev: https://8-232-237-84.sslip.io, port 80 redirects to it | Deployed (certificate `ACTIVE` 6 min after apply) |
| Email alerts (`alert_emails`): site down + unexpected secret read notify someone | In code, list empty |
| App → DB: the API reads the password from Secret Manager and connects over SSL; demo page shows the live path | Deployed |
| Monitoring: uptime check on the site (HTTPS, certificate validated, once `https_redirect` is on) + "site down" alert; Secret Manager audit logs + "unexpected secret read" alert | Deployed |
| Security log bucket `security-logs` (90 days) + sink | Deployed (reading it needs `roles/logging.viewAccessor`) |
| `qa` environment (`10.3.0.0/16`) | Deployed: https://8-233-27-97.sslip.io |
| `prod` environment: HA Cloud SQL (`REGIONAL`), deletion protection, `e2-small` VMs, 2-5 per tier | Deployed: https://34-8-34-155.sslip.io |
| Phase 2 hub: `hub-vpc` + IAP-only bastion (CMEK disk), NCC star (hub = center, each environment = edge, so dev and prod never talk) | Deployed (bastion `hub-bastion`, isolation tested) |
| Demo site on every environment: a transit map of a live request, "Try to get in" (live Cloud Armor tests), admin access, environments side by side, and a dev / qa / prod switch | Deployed; source in `modules/datacenter/startup/index.html` |

## Repository layout

```
.
├── main.tf               # what gets built: APIs, IAP access, Cloud SQL agent, one datacenter per environment
├── variables.tf          # inputs of the root (project, region, admins, environments)
├── terraform.tfvars      # the actual values
├── outputs.tf            # what `terraform output` shows
├── versions.tf           # Terraform + provider versions, GCS state backend
├── docs/                 # architecture doc + diagram
├── scripts/check.sh      # runs every check below in one command
└── modules/
    ├── datacenter/       # assembles every block below into one environment
    ├── vpc/              # the private network
    ├── subnet/           # web / app subnets
    ├── service_account/  # one identity per tier (dev-web-sa, dev-app-sa)
    ├── firewall/         # deny all by default + targeted allow rules
    ├── router_nat/       # outbound-only internet for web and app
    ├── psa/              # private link to Google services (Cloud SQL)
    ├── kms_key/          # encryption key for the database
    ├── secret/           # generated DB password in Secret Manager
    ├── cloud_sql/        # the database
    ├── hub/              # Phase 2: hub VPC + bastion (root, once per project)
    ├── bastion/          # Phase 2: the admins' jump host in the hub
    ├── ncc/              # Phase 2: NCC star, hub at the center, environments as edges
    ├── project_services/ # turns on the GCP APIs (root, once per project)
    ├── iap_access/       # who can SSH through IAP (root, once per project)
    └── service_identity/ # Google's Cloud SQL agent (root, once per project)
```

How the pieces connect:
- Every folder in `modules/` is one building block with the same three files: `variables.tf` (inputs), `main.tf` (resources), `outputs.tf` (exports).
- `modules/datacenter/main.tf` plugs the blocks together; read it first to understand one environment.
- The root `main.tf` builds one datacenter per entry of `environments` in `terraform.tfvars`.

## Prerequisites

Tools (macOS, with Homebrew):

```bash
brew tap hashicorp/tap
```

```bash
brew install hashicorp/tap/terraform
```

```bash
brew install --cask gcloud-cli
```

```bash
brew install trivy
```

GCP access for your Google account on the project:
- create the resources (e.g. Editor)
- grant IAM roles: `roles/resourcemanager.projectIamAdmin` (otherwise service account and KMS grants fail with 403)
- create the PSA peering: `roles/servicenetworking.networksAdmin`
- create log buckets (security logs): `roles/logging.configWriter`
- read and write the state bucket `terraform-datacenter-511721-tfstate`

## First-time setup

1. Log in so Terraform can call GCP (opens your browser):

```bash
gcloud auth application-default login
```

2. Download the providers and connect to the shared state bucket:

```bash
terraform init
```

## Everyday workflow

Run all the checks in one command before opening a PR:

```bash
./scripts/check.sh
```

It runs format, validate, the trivy scan of the whole repo and of each module, prints PASS/FAIL per check with the details of any failure, and exits with 1 if anything failed. No GCP access needed.

Add `--plan` to also run a `terraform plan` (needs the gcloud login; it never applies anything):

```bash
./scripts/check.sh --plan
```

The individual commands, if you want to run them one by one, from the repo root and in this order:

| Step | Command | What it does |
|---|---|---|
| Format | `terraform fmt -recursive` | Fixes indentation and alignment |
| Validate | `terraform validate` | Checks syntax and the links between modules (no GCP access needed) |
| Security scan | `trivy config .` | Checks the code against security rules (no GCP access needed) |
| Preview | `terraform plan` | Shows what would be created (`+`), changed (`~`) or destroyed (`-`); changes nothing |
| Apply | `terraform apply` | Really makes the changes in GCP |

Safer apply: save the plan you reviewed and apply exactly that plan.

```bash
terraform plan -out=dev.tfplan
```

```bash
terraform apply dev.tfplan
```

(`*.tfplan` files are git-ignored.)

Rules of thumb:
- Read the `Plan:` line before every apply. Any unexpected `destroy` means stop and find out why.
- Never `apply` without agreeing with the team first.
- Apply only from a branch that contains everything already deployed. A branch missing a module makes Terraform want to delete what that module created.

### Security scan per module

A scan of the whole repo can silently skip resources whose values come from other modules (it skipped Cloud SQL once). Scan each module on its own as well:

```bash
for d in modules/*/; do echo "== $d"; trivy config --quiet "$d"; done
```

A module scanned alone only sees its default values, so read each failure against the real configuration. Example: `subnet` and `datacenter` report "flow logs disabled" (GCP-0029, GCP-0076) because `flow_logs` defaults to off; `dev` turns them on in `terraform.tfvars`, and the root scan passes. The real lesson: an environment entry without `flow_logs` gets no flow logs.

To see which checks actually ran, not only the failures:

```bash
trivy config --include-non-failures modules/cloud_sql
```

## Useful commands

| Command | What it shows / does |
|---|---|
| `terraform output datacenters` | Per environment: site URL, VPC, subnets, service accounts, KMS key, secret ID, Cloud SQL private IP, internal LB IP |
| `gcloud compute ssl-certificates list --global` | Status of the HTTPS certificates (`PROVISIONING` → `ACTIVE`, 15-60 min after apply) |
| `terraform output hub` | Bastion name/zone/IP and NCC spokes (once `hub` is set) |
| `terraform state list` | Every resource Terraform manages |
| `terraform plan -target='module.datacenter["dev"]'` | Preview changes for one environment only |
| `terraform destroy` | Deletes everything in the state (only on purpose, e.g. after a demo) |

## Configuration (`terraform.tfvars`)

| Variable | Meaning |
|---|---|
| `project_id` | GCP project everything is deployed to |
| `region` | Region for subnets, KMS, Cloud SQL, VMs |
| `ssh_admins` | Who can SSH to the VMs through IAP, e.g. `"group:datacenter-admins@example.com"`; empty = nobody. Prefer a group |
| `alert_emails` | Who gets an email when an alert fires; empty = incidents only show in the console |
| `hub` | Phase 2: `{ cidr = "10.0.0.0/16" }` builds the hub VPC, bastion and NCC; unset = no hub |
| `environments` | One entry per environment: its `cidr` (must not overlap with another environment, checked at plan), optional `flow_logs`, `domain` (own domain for HTTPS; unset = sslip.io), `https_redirect`, `sql` (`tier`, `availability_type`, `deletion_protection`) and `vms` (`machine_type`, `min_replicas`, `max_replicas`) |

### Adding an environment

`qa` (`10.3.0.0/16`) and `prod` (`10.1.0.0/16`) are already written in `terraform.tfvars`, commented out. Uncommenting one builds another complete datacenter (`qa-vpc`, `qa-sql-...`) from the same code; a `plan` with `qa` on shows the full copy. The `prod` entry already carries the stricter settings (HA database with deletion protection, bigger VMs, 2 minimum).

### The demo site

Every environment serves the same site, filled in by Terraform with that environment's facts (`modules/datacenter/startup/index.html`; no secrets in it). It's designed as a transit map: a request rides a line through stations (you, the load balancer and Cloud Armor, web servers, internal load balancer, app servers, database), and each environment is its own colored line (dev blue, qa orange, prod red).

| Part | What it shows |
|---|---|
| The map | Press "Send a request": the train rides the line as each tier answers, and every stop shows the real machine, zone and timing. Select any stop (or Secret Manager, Cloud KMS, Firewall, Cloud NAT, Private DNS) for what it does, why it's there and which module builds it |
| Which machines answered | Sends 20 requests and shows which web and app servers answered |
| Try to get in | Live XSS and SQL injection requests that Cloud Armor blocks (403), and the paths that don't exist (internet to a server, web to the database, one environment to another) |
| How the team gets in | The admin line: IAP straight to a server, or through the hub bastion and NCC; the commands; who can do what |
| Three environments, one codebase | dev, qa and prod side by side (network, servers, database, delete protection) with links |

The switch at the top opens the same section in another environment. It works because each site's public IP is reserved at the root (`google_compute_global_address.site`), so every page knows every environment's address. The page only explains and reads; it can't change anything.

### Phase 2: hub and bastion

Uncomment `hub = { cidr = "10.0.0.0/16" }` in `terraform.tfvars`. It builds `hub-vpc` with one bastion VM (no public IP, reached through IAP) and connects every environment to it through NCC in a star: the bastion can reach the web and app VMs of every environment, but environments can't reach each other, and nothing in the hub can reach a database (only each environment's app tier talks to its Cloud SQL).

```bash
gcloud compute ssh hub-bastion --zone us-central1-a --tunnel-through-iap
```

## Things that surprise people

- **Key rings can never be deleted** in GCP, so the KMS key ring name gets a random suffix (`dev-keyring-4066`). Each destroy + apply leaves an empty ring behind; that's expected and free.
- **Deleted Cloud SQL names can't be reused for about a week**, hence the suffix on `dev-sql-xxxx`.
- **Deleted log bucket names are reserved for 7 days** too, hence the suffix on `security-logs-xxxx`.
- **Creating Cloud SQL takes ~15 minutes.**
- **`Invalid for_each argument`**: `for_each` needs its keys at plan time. When a value is only known after apply (like a service agent's email), use a map with fixed keys: `{ sql = <email> }`.
- **trivy doesn't check instance templates.** Its VM rules only look at standalone `google_compute_instance` resources; a template with a public IP and the default service account gets no finding. The VM settings (no public IP, Shielded VM, OS Login, own service account) are checked by review and on the live VMs after apply.
- **HTTPS answers only after the certificate is `ACTIVE`** (15-60 min after the first apply). Leave `https_redirect` off until then, or port 80 would redirect to a site that doesn't answer yet. sslip.io names change if the LB IP changes; that just issues a new certificate.
- **An uptime check can't be deleted while an alert uses it.** The module replaces it create-before-destroy; if Google still refuses, look for a stray alert policy pointing at the old check (we had one left from an earlier apply).
- **Self-healing takes ~6-8 minutes with one VM per tier**: the MIG recreates a deleted VM by itself, but dev runs 1 web VM, so the site is down meanwhile (measured 2026-11-29: VM back after 6 min 21 s, site after 7 min 40 s). Prod's minimum of 2 avoids that.
- **403 on apply after a clean plan**: `plan` checks the code, not your permissions. See the prerequisites above.
- **The state contains secrets** (the generated DB password). That's why it lives in a private bucket and is never committed (`*.tfstate` is git-ignored).

## Cost (dev)

About $1.30–1.50 per day today, mostly Cloud NAT (~$1/day) and Cloud SQL (~$10–15/month). VMs and load balancers will add to it. Set a budget alert in the console (Billing → Budgets & alerts).
