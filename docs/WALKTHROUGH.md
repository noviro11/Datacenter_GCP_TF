# Walkthrough: everything I built, explained simply

This is my prep for explaining the project to the team. It has three parts:

1. **Terraform basics**: how the tool works (theory)
2. **What I built**: every piece of the datacenter, what it is, why it's there, and where it lives in the code
3. **How I work with it**: the commands, the checks, the problems I hit and how I fixed them

---

## The project in a few sentences

I built a complete **3-tier datacenter on Google Cloud** using only **Terraform code**: nothing was clicked by hand in the console.

- **Tier 1, web**: VMs running nginx that serve the website
- **Tier 2, app**: VMs running a small API
- **Tier 3, data**: a managed PostgreSQL database (Cloud SQL)

A visitor's request goes **internet → web → app → database** and back. Each tier can only talk to its neighbour.

It's **secure by default**: no VM has a public IP, everything incoming is blocked unless a rule allows it, the database has no public address at all, and the password is generated and stored in a vault.

It's **modular**: the whole datacenter is one reusable block. `dev` is deployed today; `qa` and `prod` are already written in `terraform.tfvars`, and adding one means uncommenting about 8 lines.

**Current state:** `dev` is live, with 74 resources managed by Terraform. Site: `https://8-232-237-84.sslip.io` (`http://8.232.237.84` redirects to it; run `terraform output` to get it again).

---

# Part 1: Terraform in plain words

## What Terraform is

Terraform is a tool where you **describe the infrastructure you want** in text files (`.tf`), and Terraform **makes the cloud match the description**.

> Analogy: instead of giving a builder step-by-step instructions ("lay a brick, then another..."), you hand them the **blueprint of the finished house**. They work out what to build, in what order, and if you change the blueprint later, they only rebuild the part that changed.

This is called **Infrastructure as Code (IaC)**. Why it's better than clicking in the console:

- **Repeatable**: same code means the same result every time (dev and prod are guaranteed identical)
- **Reviewable**: changes go through Git and Pull Requests like normal code
- **Documented**: the code *is* the documentation of what exists
- **Disposable**: `terraform destroy` deletes everything, `terraform apply` rebuilds it identically

## The 5 concepts to understand

### 1. Provider: the plugin that talks to the cloud
Terraform doesn't know GCP itself. A **provider** is a plugin that translates our code into Google Cloud API calls.

```hcl
provider "google" {
  project = var.project_id
  region  = var.region
}
```
We use 3 providers (pinned in `versions.tf`):
- `google`: almost everything
- `google-beta`: one feature that only exists in beta (the Cloud SQL "service agent")
- `random`: generates the DB password and random name suffixes

### 2. Resource: one real thing in the cloud
A **resource** block = one object in GCP (a network, a VM, a firewall rule...).

```hcl
resource "google_compute_network" "vpc" {
  name                    = "dev-vpc"
  auto_create_subnetworks = false
}
```
Read it as: "I want a GCP **network** (type `google_compute_network`), which I'll call `vpc` in my code, named `dev-vpc` in GCP."

### 3. Variables and outputs: the inputs and outputs of a block
- **Variable** = an input. Instead of hard-coding `"us-central1"` everywhere, we write `var.region` and set the value once.
- **Output** = a value a block exposes to others (e.g. "here's the ID of the network I created").
- **`terraform.tfvars`** = the file where the actual values are set (project, region, environments, admins).

### 4. Module: a reusable box of resources
A **module** is a folder of `.tf` files that you can call like a function, with inputs and outputs.

> Analogy: a module is a **LEGO piece**. `vpc` is a piece, `subnet` is a piece, `firewall` is a piece. The `datacenter` module is a **whole LEGO set** assembled from those pieces. The root `main.tf` says "build one set per environment."

Every module in this repo has the same 3 files:
- `variables.tf`: what it needs (inputs)
- `main.tf`: what it creates (resources)
- `outputs.tf`: what it gives back (exports)

### 5. State: Terraform's memory
After creating things, Terraform writes down **what it created and the real IDs** in a **state file**. Next time, it compares:

```
code (what I want)  vs  state (what I know exists)  vs  real cloud
```
...and only does the difference.

- Our state is **not on my laptop**. It's in a **GCS bucket** (`terraform-datacenter-511721-tfstate`, configured in `versions.tf`), so the whole team shares the same memory.
- **Important:** the state contains **secrets** (the generated DB password). That's why it's in a private bucket and never committed to Git (`*.tfstate` is in `.gitignore`).

## The workflow: init → plan → apply

| Command | What it does | Changes anything? |
|---|---|---|
| `terraform init` | Downloads the providers, connects to the state bucket | No |
| `terraform fmt` | Fixes formatting | Only the files |
| `terraform validate` | Checks syntax and that modules connect correctly | No |
| `terraform plan` | **Preview**: shows what would be created `+`, changed `~`, destroyed `-` | **No** |
| `terraform apply` | Really does it in GCP | **Yes** |
| `terraform destroy` | Deletes everything in the state | **Yes** |

**Golden rule:** always read the `Plan: X to add, Y to change, Z to destroy` line before applying. An unexpected destroy means stop and investigate.

## How Terraform decides the order

You never write "create the network first, then the subnet." Terraform works it out from **references**:

```hcl
module "subnet" {
  vpc_id = module.vpc.id   # <- this references the VPC
}
```
Because the subnet uses `module.vpc.id`, Terraform knows the VPC must exist first. This builds a **dependency graph**. Things with no dependency between them are created **in parallel**.

When there's a hidden dependency Terraform can't see, we add `depends_on`. Example: Cloud SQL must wait until the encryption key permission is granted, even though it doesn't directly reference that grant.

## Three tricks used everywhere in the code

**`for_each`**: create several copies from a list or map.
```hcl
module "subnet" {
  for_each = { web = 1, app = 2, data = 3 }
  subnet_name = "${var.env}-${each.key}-subnet"   # dev-web-subnet, dev-app-subnet
}
```
One block, two subnets. The root uses the same trick to build **one datacenter per environment**.

**`locals`**: named values computed once inside a module (like constants). `modules/datacenter/main.tf` starts with a `locals` block holding all the "design decisions": tiers, ports, IP ranges.

**`dynamic` blocks**: include a sub-block only when needed. E.g. a subnet gets flow logs only if `flow_logs` is set.

---

# Part 2: What I built, piece by piece

## The big picture

![architecture](architecture.svg)

```
Visitor (internet)
   │
   ▼
External Load Balancer (public IP, port 80) + Cloud Armor (WAF)
   │
   ▼
Web VMs (nginx, port 80)          ── web subnet 10.2.1.0/24
   │  via Internal Load Balancer 10.2.2.250 (app.dev.internal)
   ▼
App VMs (Python API, port 8080)   ── app subnet 10.2.2.0/24
   │  reads password from Secret Manager
   │  connects over SSL to db.dev.internal
   ▼
Cloud SQL Postgres 16 (private IP only, KMS-encrypted)  ── PSA range 10.2.240.0/20

Admins ──► IAP (Google checks identity) ──► SSH into web/app VMs (port 22)
```

## How the code is organised

```
main.tf              ← root: APIs, project-wide stuff, one datacenter per environment
variables.tf         ← root inputs
terraform.tfvars     ← the actual values (project, region, admins, environments)
outputs.tf           ← what `terraform output` shows
versions.tf          ← Terraform/provider versions + state bucket
modules/
  datacenter/        ← assembles all the pieces below into ONE environment
  vpc/ subnet/ firewall/ router_nat/ psa/        ← network
  service_account/ iap_access/ service_identity/ ← identities & access
  kms_key/ secret/ cloud_sql/                    ← data & encryption
  instance_template/ mig/                        ← VMs
  internal_lb/ external_lb/ cloud_armor/         ← traffic
  dns_zone/ monitoring/ security_logging/        ← names, watching, auditing
  project_services/                              ← turns on GCP APIs
scripts/check.sh     ← runs all the checks in one command
```

**The two files to read first:**
1. Root `main.tf`: the project-wide setup plus `module "datacenter" { for_each = var.environments }`
2. `modules/datacenter/main.tf`: one environment, assembled block by block

### Root vs datacenter: why some things are "project-wide"
Some things exist **once per GCP project**, not once per environment. If each environment created them, `dev` and `prod` would fight over the same setting. So they live in the root `main.tf`:
- `project_services`: turning on the APIs
- `iap_access`: who is allowed to SSH
- `sql_service_agent`: Google's Cloud SQL robot account
- `security_logging`: audit logs and the security log bucket

Everything else is **per environment**, inside `modules/datacenter`, and every resource name is prefixed with the environment (`dev-vpc`, `dev-web-sa`, ...) because all environments share one GCP project.

---

## Layer 0: turning on the APIs (`project_services`)

**Theory:** in GCP, every service (Compute, Cloud SQL, KMS...) is an API that's **off by default** in a new project. If it's off, Terraform gets an error.

**What I did:** one module enables the 12 APIs we need (compute, sqladmin, secretmanager, cloudkms, dns, iap, logging, monitoring, ...). `disable_on_destroy = false` means a `destroy` won't switch them off (switching APIs off can break other things in the project). Other modules `depends_on` this one so nothing tries to start before the APIs are on.

---

## Layer 1: the network

### VPC (`modules/vpc`)
**Theory:** a **VPC (Virtual Private Cloud)** is our own **private network** inside Google, isolated from other customers. Think of it as the **building** of our datacenter.

**What I did:** `dev-vpc`, with `auto_create_subnetworks = false`. By default GCP would create a subnet in every region worldwide; we turn that off and create only the ones we want.

### Subnets (`modules/subnet`)
**Theory:** a **subnet** is a slice of the VPC's IP addresses in one region, like **floors in the building**. IP ranges are written in **CIDR** notation:
- `10.2.0.0/16` = 65,536 addresses (10.2.x.x)
- `10.2.1.0/24` = 256 addresses (10.2.1.x)

The smaller the number after the `/`, the bigger the range.

**What I did:** the environment gets `10.2.0.0/16`, cut automatically with `cidrsubnet()`:

| Range | Use |
|---|---|
| `10.2.1.0/24` | web subnet |
| `10.2.2.0/24` | app subnet |
| `10.2.240.0/20` | PSA range for Cloud SQL (see below) |

qa uses `10.3.0.0/16` and prod `10.1.0.0/16`, so the environments never overlap (needed to connect them later in Phase 2).

There used to be a third subnet, `data` (`10.2.3.0/24`), from the classic 3-tier template. Nothing ever ran in it, because Cloud SQL lives in Google's own network (the PSA range), so it was removed.

Extras on each subnet:
- **Private Google Access**: VMs without a public IP can still reach Google APIs (e.g. Secret Manager)
- **Flow logs** (optional, on for dev): a record of network connections, useful for security audits

### Firewall (`modules/firewall`)
**Theory:** firewall rules decide **which traffic is allowed in or out** of VMs. Rules have a **priority** (lower number = checked first). GCP allows all outgoing traffic and blocks incoming by default, but we make the incoming block **explicit and logged**.

**The key idea: target by identity, not by IP.** Rules point at **service accounts** (`dev-web-sa`, `dev-app-sa`), not IP addresses. VMs are created and deleted constantly by autoscaling, so their IPs change, but their identity doesn't.

**The rules** (in `modules/datacenter/main.tf`):

| Rule | From → To | Port | Why |
|---|---|---|---|
| `allow-lb-health-web` | Google LB ranges → web | 80 | Load balancer checks web VMs are alive |
| `allow-lb-health-app` | Google LB ranges → app | 8080 | Same for app VMs |
| `allow-iap-ssh` | IAP range `35.235.240.0/20` → web, app | 22 | Admin SSH, only through IAP (logged) |
| `allow-web-to-app` | web-sa → app-sa | 8080 | The only path between tiers (logged) |
| `deny-all-ingress` | everything → everything | all | Block the rest, priority 65000 (logged) |
| `deny-web-to-db` (EGRESS) | web-sa → PSA range | all | Web can never reach the database (logged) |

**The story behind the last rule (good to tell the team):** I tested from inside a web VM and found **port 5432 (Postgres) was reachable**. Why? Cloud SQL sits *outside* our VPC (in Google's network, reached through peering), so our **incoming** rules don't protect it, and **outgoing** traffic is allowed by default. Fix: an **egress deny** rule on the web VMs toward the database range. I re-ran the test: blocked, and logged as `DENIED`. That's **defence in depth**: web has no password anyway, but now it can't even open a connection.

### Cloud Router + Cloud NAT (`modules/router_nat`)
**Theory:** our VMs have **no public IP**, so they can't reach the internet. But they need to **download packages** (nginx, the Postgres driver). **NAT (Network Address Translation)** lets them go **out**, while nothing can come **in**.

> Analogy: a one-way door. You can go out to the shop, but nobody from outside can walk in.

**What I did:** NAT only for the **web and app** subnets (`LIST_OF_SUBNETWORKS`). Anything that doesn't need internet doesn't get it. NAT logs errors only.

### Private Service Access, PSA (`modules/psa`)
**Theory:** Cloud SQL is a **managed** service: Google runs the database servers in **their own network**, not ours. PSA is a **private bridge (VPC peering)** between our VPC and Google's service network, so the DB gets a **private IP in our range** and is reachable without the internet.

**What I did:**
1. Reserve `10.2.240.0/20` (the last /20 of our range) for Google services
2. Create the peering connection to `servicenetworking.googleapis.com`

Cloud SQL then takes its IP from that range (currently `10.2.240.5`).

---

## Layer 2: identities and access

### Service accounts (`modules/service_account`)
**Theory:** a **service account** is an **identity for a machine** instead of a person. VMs act "as" their service account; **IAM roles** decide what it's allowed to do. **IAM (Identity and Access Management)** = "**who** can do **what** on **which** resource."

**What I did:** one identity per tier, with the **minimum rights (least privilege)**:
- `dev-web-sa`: can write logs and metrics. Nothing else.
- `dev-app-sa`: can write logs and metrics, **plus** read the DB password (granted on the secret itself, see below).

We **don't** use GCP's default compute service account, which has very broad rights.

### IAP: SSH without public IPs (`modules/iap_access`)
**Theory:** **IAP (Identity-Aware Proxy)** is Google's front door for admin access. Instead of exposing SSH to the internet, the admin connects to Google, Google **checks their Google identity and permissions**, then opens a **tunnel** to the VM.

**Two locks, both needed:**
1. **Firewall**: port 22 only from IAP's range (`35.235.240.0/20`). This is the *network* lock.
2. **IAM**: `iap_access` gives the people listed in `ssh_admins` two roles. This is the *who* lock.
   - `roles/iap.tunnelResourceAccessor`: allowed to open the tunnel
   - `roles/compute.osLogin`: allowed to log in to the VM

**What I did:** `ssh_admins` in `terraform.tfvars` currently has my account (for testing). Empty means nobody can SSH. Best practice for a team is a **Google group** rather than individual users.

One caveat to mention: an admin logged in to an app VM acts with that VM's identity, which can read the DB password. So keep `ssh_admins` small; every IAP connection is logged.

### Cloud SQL service agent (`modules/service_identity`)
**Theory:** Google runs Cloud SQL with **its own robot account** (a "service agent"). To encrypt the DB with *our* key, that robot needs permission on the key. The robot only appears once the API is used, so we ask Terraform to create/read it explicitly. This resource only exists in `google-beta`.

---

## Layer 3: data and encryption

### KMS: our own encryption key (`modules/kms_key`)
**Theory:** Google encrypts everything on disk by default with keys **Google manages**. **CMEK (Customer-Managed Encryption Key)** means using **our own key** in **Cloud KMS** (Key Management Service). Benefits: **we** control the key (who can use it, rotation, we can disable it), and every use is auditable.

**What I did:**
- A **key ring** (folder for keys) and a **key** `dev-sql-key`
- **Automatic rotation every 90 days** (a new key version is created; old data stays readable)
- Only the **Cloud SQL service agent** gets `cryptoKeyEncrypterDecrypter` on it

**Gotcha:** **key rings can never be deleted in GCP.** If the name were fixed, `destroy` then `apply` would fail ("already exists"). So the ring gets a **random suffix** (`dev-keyring-4066`). Each destroy+apply leaves an empty ring behind; that's expected and free.

### Secret Manager: the DB password (`modules/secret`)
**Theory:** **Secret Manager** is a **vault** for passwords and keys. Apps fetch secrets at runtime instead of storing them in code or config files.

**What I did:**
- Terraform **generates** a 32-character random password (`random_password`). **Nobody ever types or sees it.**
- Stores it in the secret `dev-db-password`, replicated **only in our region** (data residency)
- Only **`dev-app-sa`** can read it. The web tier can't.

### Cloud SQL: the database (`modules/cloud_sql`)
**Theory:** **Cloud SQL** is managed PostgreSQL: Google handles the server, patches, and backups; we just use the database.

**What I did, with the security choices:**

| Setting | Value | Why |
|---|---|---|
| Engine | Postgres 16 | |
| Public IP | **off** (`ipv4_enabled = false`) | Only reachable privately through PSA |
| SSL | `ENCRYPTED_ONLY` | Refuses unencrypted connections |
| Encryption | our KMS key (CMEK) | Disk + backups encrypted with our key |
| Backups | daily at 03:00 + point-in-time recovery (7 days) | Restore to any second of the last week |
| Audit flags | `log_connections`, `log_disconnections`, lock waits, errors... | Who connected, when, and what went wrong |
| Size | `db-f1-micro`, `ZONAL` | Cheapest, fine for dev. Prod: `REGIONAL` (standby in another zone) |
| Deletion protection | off in dev | So destroy works; on for prod |

Also creates the database `app` and the user `app` (with the generated password).

**Gotchas:**
- A deleted Cloud SQL name **can't be reused for about a week**, so the name gets a random suffix too (`dev-sql-3afa`).
- Creating Cloud SQL takes **about 15 minutes**.
- `depends_on = [module.kms]`: the instance must wait until the robot has permission on the key, or creation fails.

---

## Layer 4: the VMs

### Instance template (`modules/instance_template`)
**Theory:** an **instance template** is the **blueprint of a VM**: machine type, disk, network, identity, startup script. We never create VMs one by one; a group creates them from the template.

**Hardening on every VM:**
- **No public IP** (no `access_config` block). Internet goes out through NAT only.
- **Its own service account** (web-sa or app-sa), not the default one
- **Shielded VM**: Secure Boot (only signed software boots), vTPM, integrity monitoring (alerts if the boot changes)
- **OS Login on**: SSH users come from Google identities + IAM, not loose SSH keys
- **Project-wide SSH keys blocked**, **serial console off**
- **Startup script** that installs and starts the tier's software. It **never contains secrets** (VM metadata is readable on the VM).

`create_before_destroy`: when the template changes, the new one is created **before** the old one is deleted, so the group always points to a valid template.

### Managed Instance Group, MIG (`modules/mig`)
**Theory:** a **MIG** is a group of identical VMs built from the template that manages itself:
- **Auto-healing**: a **health check** asks each VM "are you alive?" every 10s (`/` on web port 80, `/health` on app port 8080). If one fails 3 times, it's **deleted and recreated** (after a 5-minute grace period for the startup script).
- **Autoscaling**: if average CPU goes above **60%**, **add VMs**; when it drops, remove them (1 to 3 VMs per tier, each an `e2-micro` running Debian 12).
- **Regional**: VMs are spread over **3 zones** (`us-central1-a/b/c`). If one zone dies, the others keep working.
- **Rolling updates**: a new template replaces VMs gradually, never dropping below the current count (`max_unavailable = 0`).

`depends_on = [module.router_nat]`: the VMs need NAT to download packages at boot.

### What the VMs run (`modules/datacenter/startup/`)
**`web.sh`**: installs **nginx** on port 80
- Serves a **demo page** showing the live path of the request through every tier, with a button to test Cloud Armor
- Forwards `/api/...` to the app tier through the internal load balancer (`10.2.2.250:8080`)

**`app.sh`**: a small **Python API** on port 8080
- `/health` → `{"status":"ok"}` (for the health check)
- `/` → which app VM answered
- `/db` → connects to the database and reports `connected`, the Postgres version, and **whether SSL is on**
- **How it gets the password without storing it:** it asks the VM's **metadata server** for a short-lived token (the VM's identity, `dev-app-sa`), calls Secret Manager with that token, and keeps the password **in memory only**. No key file on disk, nothing in the script.
- Runs as a throwaway unprivileged user (`DynamicUser`), restarted automatically if it crashes

`templatefile()` fills in values like the LB IP, the secret's **name** (never its value), and the DB hostname when Terraform builds the template.

---

## Layer 5: traffic

### Load balancers: the general idea
A **load balancer** is a **traffic dispatcher**: one address in front of several VMs. It sends each request to a **healthy** VM and skips broken ones. That's what makes autoscaling and auto-healing invisible to users.

### Internal load balancer (`modules/internal_lb`): web → app
- A **private** IP (`10.2.2.250`), reachable only inside the VPC
- **Fixed, reserved IP**: I compute it in code with `cidrhost()`, so it's known *before* anything is created. That lets the web startup script use it without a circular dependency (web needs the LB IP, the LB needs the app group, ...).
- **Layer 4 (TCP passthrough)**: it keeps the caller's IP, so the firewall rule `web-sa → app-sa:8080` still decides who gets in.

### External load balancer (`modules/external_lb`): internet → web
**The only public entry point of the whole datacenter.** A global HTTP load balancer, built as a chain:
```
public IP → forwarding rules (443 + 80) → HTTPS/HTTP proxies → URL map → backend service (+ Cloud Armor) → web VMs
```
- Request logs on 100% of traffic (client IP, URL, status, Cloud Armor decision)
- **HTTPS**: a Google-managed certificate for `<ip-with-dashes>.sslip.io` (or our own domain once we have one), TLS 1.2+ only. Port 80 keeps working; `https_redirect = true` makes it redirect once the certificate is `ACTIVE`

### Cloud Armor (`modules/cloud_armor`)
**Theory:** a **WAF (Web Application Firewall)** that inspects every request **before it reaches a VM**. Rules are checked by priority; the first match wins.

| Priority | Rule | Result |
|---|---|---|
| 1000 | **SQL injection** attempts (Google's OWASP ruleset) | 403 Forbidden |
| 1001 | **Cross-site scripting (XSS)** attempts (OWASP) | 403 Forbidden |
| 2000 | **Rate limit**: more than 100 requests/minute from one IP | 429 Too Many Requests |
| last | everything else | allow |

The demo page's button sends a fake XSS attack and shows "Blocked by Cloud Armor (HTTP 403)".

---

## Layer 6: names, monitoring, auditing

### Private DNS (`modules/dns_zone`)
**Theory:** DNS turns names into IPs. A **private zone** only works **inside our VPC**; it's invisible from the internet.

**What I did:** zone `dev.internal.` with:
- `db.dev.internal` → Cloud SQL private IP
- `app.dev.internal` → internal LB IP

The app connects to `db.dev.internal` instead of a hard-coded IP. If the DB is recreated with a new IP, Terraform updates the record and the app code doesn't change.

### Site name without a public DNS zone
**Theory:** HTTPS certificates are issued for a **name**, never for a bare IP, so the site needs a name.

**What I did:** first a public DNS zone (`modules/public_dns`), but it needed a domain we don't have, so I removed it. Instead the certificate is issued for `<ip-with-dashes>.sslip.io`: **sslip.io** is a free public DNS service that answers every name with the IP written in it (`8-232-237-84.sslip.io` → `8.232.237.84`). Google sees the name points to our load balancer and issues the certificate.

When the client gives us a domain: set `domain` on the environment and add one A record at their DNS. Still no zone for us to run.

### Monitoring (`modules/monitoring`)
- **Uptime check**: Google loads our site **every 60 seconds from several regions** around the world, and checks the page content is really ours (not just any "200 OK").
- **Alert "site is down"** (CRITICAL): fires when the check fails for 2 minutes from more than one region.

### Security logging (`modules/security_logging`)
- **Secret Manager audit logs** (off by default in GCP): record **who read the DB password and when**, plus writes and admin reads
- **Dedicated log bucket `security-logs`**, kept **90 days** (the default is 30). Reading it needs `roles/logging.viewAccessor`.
- **Log sink**: automatically copies into that bucket every Cloud Armor block, firewall deny, IAP/SSH access, secret access, and IAM permission change
- **Alert "secret read by someone other than the app tier"**: if a person or a web VM reads the password, we get a warning. Note: Terraform itself reads the secret on every plan/apply, so our own runs trigger it too. That's expected.

---

## The modularity: one block, many environments

This is the part to emphasise to the team. In `terraform.tfvars`:

```hcl
environments = {
  dev = { cidr = "10.2.0.0/16", flow_logs = {...} }
  # qa   = { cidr = "10.3.0.0/16", flow_logs = {...} }   ← commented out
  # prod = { cidr = "10.1.0.0/16", flow_logs = {...} }   ← commented out
}
```

And in root `main.tf`:
```hcl
module "datacenter" {
  source   = "./modules/datacenter"
  for_each = var.environments      # one full datacenter per entry
  env      = each.key              # "dev", "qa", "prod"
  cidr     = each.value.cidr
  ...
}
```

So:
- **Adding qa or prod** = uncomment its entry. Another full datacenter (`prod-vpc`, `prod-sql-...`, its own VMs, LBs, keys...) is built from the **exact same code**.
- **Adding a resource to every environment** = add one module call in `modules/datacenter/main.tf`.
- There's also a **validation**: every `cidr` must be a valid IPv4 range, or `plan` fails with a clear error.

---

# Part 3: How I work with it

## Git workflow
Every feature went through a **branch, then a Pull Request, then a merge** into `main` (PRs #1 to #10 on GitHub). History, in order:

1. VPC, subnets, service accounts
2. Turned it into the `datacenter` module (for dev/prod), optional flow logs
3. Firewall
4. PSA + Cloud NAT
5. IAP access + architecture diagram
6. KMS key + Cloud SQL service agent
7. Secret Manager password
8. Cloud SQL
9. README
10. `scripts/check.sh`
11. VMs: instance template + MIG
12. Load balancers + Cloud Armor
13. Finished Phase 1: private DNS, app ↔ DB over SSL, demo page, uptime check, audit logs and alerts
14. Egress rule blocking web → database
15. Security log bucket + sink

## The check script (`scripts/check.sh`)
One command runs everything before a PR:
```bash
./scripts/check.sh          # format, validate, security scans (no GCP access needed)
./scripts/check.sh --plan   # same + terraform plan (read-only, never applies)
```
It prints PASS/FAIL per check and only shows details for failures.

**Security scanning with Trivy:** `trivy config` reads the Terraform code and flags insecure settings (public IPs, missing encryption, missing logs...). We scan:
- **the whole repo**: any finding fails
- **each module alone**: only HIGH/CRITICAL fail

**Why both?** The whole-repo scan once **silently skipped Cloud SQL** because its values came from other modules. Scanning each module alone catches that. A module scanned alone only sees its default values, though (e.g. "flow logs off"), so we only fail on serious findings there.

Trivy's limits: it **doesn't check instance templates** (only standalone VMs). The VM hardening is checked by review and on the live VMs.

## Safe apply habits
- `terraform plan -out=dev.tfplan` then `terraform apply dev.tfplan`: you apply **exactly** what you reviewed
- Read the `Plan:` line every time; an unexpected destroy means stop
- Apply only from a branch that has everything already deployed. A branch missing a module makes Terraform want to **delete** what that module created (because it's in the state but not in the code).

## How I tested that it really works
- **Site loads** through the external LB IP, and the demo page shows web → app → DB connected **with SSL**
- **Cloud Armor** blocks the XSS test with a 403
- **No VM has a public IP**
- **SSH only through IAP**
- **Firewall**: from a web VM, the DB port is blocked and logged `DENIED`
- **Self-healing**: deleting a VM makes the MIG recreate it
- **Full destroy + apply** works with no manual steps (that's why the random suffixes exist)

## Problems I hit (and what they taught me)

| Problem | Cause | Fix |
|---|---|---|
| `apply` fails: "key ring already exists" after a destroy | Key rings can never be deleted | Random suffix on the ring name |
| Cloud SQL name can't be reused | Names are blocked ~1 week after deletion | Random suffix on the instance name |
| `Invalid for_each argument` | `for_each` needs its keys **at plan time**, but the agent's email is only known after apply | Use a map with fixed keys: `{ sql = <email> }` |
| 403 on apply after a clean plan | `plan` checks the code, not my permissions | Grant the missing IAM roles (project IAM admin, network admin, logging config writer) |
| Web VM could reach the DB port | Cloud SQL is behind peering; ingress rules don't cover it, egress is open by default | Egress deny rule `web → PSA range` |
| Trivy skipped Cloud SQL | Values came from other modules | Scan each module on its own too |
| Can't delete the DB user on destroy | Postgres refuses to drop a user that owns objects | `deletion_policy = "ABANDON"`: deleting the instance removes it anyway |
| Circular dependency web ↔ internal LB | Web script needs the LB IP before the LB exists | Compute the fixed IP in code (`cidrhost`) and reserve it |

## Cost
About **$1.30 to $1.50 a day** for the base (mostly Cloud NAT ~$1/day and Cloud SQL ~$10 to $15/month), plus the VMs and load balancers. Set a budget alert in Billing. Destroy after demos if it's not needed.

---

# What's next (Phase 2)

Everything below is **written and planned** (`plan` with qa + prod + hub: 139 resources, no errors); it only needs an `apply` the team agrees on.

1. **Hub VPC + bastion** (`modules/hub`, `modules/bastion`): a central admin network with one jump host, no public IP, reached through IAP, disk encrypted with our own key
2. **Network Connectivity Center** (`modules/ncc`) in **star** topology: hub at the center, `dev`/`qa`/`prod` as edges. Edges only talk to the center, so dev and prod never reach each other. That's why every range must be distinct (hub `10.0`, prod `10.1`, dev `10.2`, qa `10.3`, checked at `plan`).
   - NCC never passes on peering routes from a VPC spoke, so the bastion can't reach any Cloud SQL. That's on purpose: only each app tier talks to its database.
3. **`prod`**: already has its stricter settings in `terraform.tfvars` (`REGIONAL` HA database, `deletion_protection`, `e2-small`, 2-5 VMs); uncomment it
4. **`qa`** (asked by the socio formador): uncomment, `plan`, `apply`
5. **HTTPS**: in code (managed certificate for the sslip.io name); applied with the next `apply`
6. **Email alerts**: fill `alert_emails` and the alerts notify someone

---

# Cheat sheet: likely questions from the team

**"Why Terraform and not the console?"**
Repeatable, reviewable in PRs, the code documents what exists, and dev and prod are guaranteed identical. Destroy and rebuild in one command.

**"Where is the state?"**
In the GCS bucket `terraform-datacenter-511721-tfstate`, shared by the team, never in Git, because it contains the DB password.

**"How do you get into a VM?"**
Through IAP only: `gcloud compute ssh <vm> --tunnel-through-iap`. You need to be in `ssh_admins`. No VM has a public IP.

**"Where's the database password?"**
Generated by Terraform, stored in Secret Manager, readable only by the app tier's identity. The app fetches it at runtime with a short-lived token. Any other read triggers an alert.

**"What happens if a VM dies?"**
The health check notices, the MIG deletes and recreates it, and the load balancer stops sending it traffic meanwhile.

**"What happens if traffic spikes?"**
The autoscaler adds VMs (up to 3 per tier) when CPU goes over target. Cloud Armor rate-limits any single IP at 100 requests/minute.

**"Can the web tier reach the database?"**
No, three ways over: no password (can't read the secret), no route allowed (egress deny rule), and its app logic only talks to the app tier.

**"How do we add prod?"**
Uncomment `prod` in `terraform.tfvars`, make Cloud SQL stricter, `plan`, review, `apply`.

**"Is it encrypted?"**
At rest: the DB and backups with our own KMS key, rotated every 90 days. In transit: DB connections require SSL. Public site: HTTPS with a Google-managed certificate (TLS 1.2+), no domain needed thanks to sslip.io.

**"What's logged?"**
Firewall hits and denies, flow logs, NAT errors, LB requests, Cloud Armor decisions, IAP/SSH access, secret reads, IAM changes, Postgres connections. Security events are kept 90 days in `security-logs`.

---

## Key vocabulary

| Term | Plain meaning |
|---|---|
| IaC | Infrastructure described as code instead of clicked |
| Provider | Plugin that lets Terraform talk to a cloud |
| Resource | One real thing in the cloud |
| Module | Reusable folder of resources, with inputs and outputs |
| State | Terraform's memory of what it created |
| Plan / Apply | Preview / actually do it |
| VPC | Our private network in Google Cloud |
| Subnet | A slice of the VPC's IPs in one region |
| CIDR | IP range notation, e.g. `10.2.1.0/24` = 256 addresses |
| Firewall rule | Allow or deny traffic to/from VMs |
| Ingress / Egress | Incoming / outgoing traffic |
| NAT | Lets private VMs go out to the internet; nothing comes in |
| PSA | Private bridge to Google-managed services like Cloud SQL |
| Service account | An identity for a machine |
| IAM | Who can do what on which resource |
| Least privilege | Give only the rights that are strictly needed |
| IAP | Google's identity-checked door for SSH |
| OS Login | SSH access controlled by Google identity + IAM |
| KMS / CMEK | Key vault / using our own encryption key |
| Secret Manager | Vault for passwords |
| Instance template | Blueprint of a VM |
| MIG | Self-healing, autoscaling group of identical VMs |
| Health check | "Are you alive?" probe |
| Load balancer | Spreads traffic over healthy VMs |
| WAF / Cloud Armor | Firewall for web requests (blocks attacks, rate limits) |
| Shielded VM | VM that only boots signed, verified software |
| Uptime check | Google loads our site regularly from around the world |
| Log sink | Routes chosen logs to a storage destination |
| Defence in depth | Several independent layers of protection |
