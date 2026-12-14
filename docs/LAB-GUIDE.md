# Multi-Cloud Load Balancing — public lab guide

Version 1.0 | Ahmed Abdelwahed

This is a sanitized adaptation of the original illustrated lab. The original cloud console screenshots, public addresses, personal contact details and account/resource identifiers are omitted. The configuration is corrected to use round-robin consistently; the Bash helpers are new additions. The target is a disposable Ubuntu 22.04 LTS lab, not production.

## Phase 1 — Prepare accounts and network

Use billing-enabled AWS, Azure and GCP accounts. Check quotas, regional availability, VM, disk, public IPv4 and data-transfer prices. Configure budgets and alerts. The lab uses four VMs; no free-tier promise is made. Choose nearby regions to reduce cross-cloud latency. Generate or select your own SSH key locally; never publish the private key.

| Role | Platform | Example size | OS |
|---|---|---|---|
| Backend 1 | AWS EC2 | t3.micro | Ubuntu 22.04 LTS |
| Backend 2 | Azure VM | Standard_B1s | Ubuntu 22.04 LTS |
| Backend 3 | GCP Compute Engine | e2-micro | Ubuntu 22.04 LTS |
| Load balancer | AWS EC2 | t3.micro | Ubuntu 22.04 LTS |

These sizes are suggestions from the lab, subject to current availability and pricing. Create all four VMs before finalizing firewall rules. Note their actual reachable addresses privately. For cross-cloud public routing, identify the load balancer's actual outbound source IPv4; it may differ from its private or inbound address. Use stable addresses where practical and account for their cost.

| Destination | Port | Allowed source |
|---|---|---|
| All VMs | TCP 22 | Authorized management IP /32, bastion or approved provider SSH mechanism |
| Backend VMs | TCP 80 | Load balancer's actual source IP /32 (or narrowly scoped private network) |
| Load balancer | TCP 80 | Authorized client IP /32 or approved test network |

Use AWS Security Groups, Azure NSGs and GCP VPC firewall rules. Do not allow SSH or backend HTTP from the entire Internet. Allow required outbound DNS, package downloads and load balancer-to-backend HTTP. For GCP IAP SSH, follow the provider's documented IAP source range and IAM controls instead of opening SSH globally. This guide does not establish a VPN or encrypted cross-cloud link.

## Phase 2 — Deploy the web servers

On AWS EC2, launch an Ubuntu 22.04 instance and select the authorized SSH key. On Azure, create an Ubuntu 22.04 VM with SSH key authentication and an NSG. On GCP, create a Compute Engine Ubuntu 22.04 instance with scoped firewall rules. Do not select broad default HTTP/SSH exposure.

Copy the repository to each VM, enter its directory and execute the corresponding command (one per VM):

```bash
sudo bash scripts/setup-webserver.sh aws
sudo bash scripts/setup-webserver.sh azure
sudo bash scripts/setup-webserver.sh gcp
```

The helper installs NGINX and curl, writes a provider-specific HTML page at `/var/www/html/index.html`, enables the service and checks the local HTTP response. It refuses to overwrite a different existing index file. Use fresh dedicated VMs; do not run on an existing website.

Manual equivalent on a fresh AWS backend (substitute Azure or GCP on the other VMs):

```bash
sudo apt-get update
sudo apt-get install -y nginx curl
printf '<h1>AWS Web Server</h1>\n' | sudo tee /var/www/html/index.html
sudo nginx -t
sudo systemctl enable --now nginx
curl --fail http://127.0.0.1/
```

## Phase 3 — Verify connectivity

On each backend, run `systemctl is-active nginx` and `curl --fail http://127.0.0.1/`. From the load balancer VM, verify all three backends before configuring the proxy. The following are documentation addresses; replace all of them with your actual authorized addresses:

```bash
curl --fail --max-time 10 http://192.0.2.10
curl --fail --max-time 10 http://198.51.100.20
curl --fail --max-time 10 http://203.0.113.30
```

Expected response bodies: `<h1>AWS Web Server</h1>`, `<h1>Azure Web Server</h1>` and `<h1>GCP Web Server</h1>`. Troubleshoot cloud firewall rules, routing and NGINX status if any request fails. Do not broaden firewall rules just to make a test pass.

## Phase 4 — Create the central load balancer

Use the fourth Ubuntu VM on AWS (or another authorized cloud). Ensure the management and client firewall rules are in place and the backend source rules match the actual load balancer egress. Copy the repository to the VM. Install Python 3 if missing:

```bash
sudo apt-get update
sudo apt-get install -y python3
```

## Phase 5 — Configure NGINX

From the repository directory on the load balancer, replace all three documentation IPs in the example before executing:

```bash
sudo bash scripts/setup-loadbalancer.sh 192.0.2.10 198.51.100.20 203.0.113.30
```

The script validates distinct IPv4 addresses, rejects the example addresses, installs NGINX, renders `nginx/multicloud.conf.template` into `/etc/nginx/conf.d/multicloud.conf`, disables the stock default-site symlink, checks syntax and reloads the service. It refuses to overwrite an existing lab configuration. It attempts to restore the default configuration if the configuration stage fails. It is not a full OS rollback.

The upstream has three equal-weight backends. The absence of `random;` or another algorithm directive means default round-robin. The shared upstream zone coordinates runtime state across workers. The proxy forwards request headers and retries eligible failures against other backends, subject to configured timeouts. Do not assume every request will be retried safely or succeed.

Verify:

```bash
sudo nginx -t
sudo systemctl status nginx --no-pager
sudo journalctl -u nginx -n 30 --no-pager
```

## Phase 6 — Test distribution

From an authorized client with Bash and curl, use the real load balancer URL:

```bash
bash scripts/test-loadbalancing.sh http://192.0.2.100 30
```

The script counts AWS, Azure and GCP banners and fails if a provider is missing or a request fails. Equal counts are not a strict acceptance criterion. The original lab showed each provider responding through the same endpoint; the new helper must be tested against your deployment. Record actual counts and timestamp locally, then redact addresses before sharing evidence.

## Phase 7 — Understand passive health checks

`max_fails=3 fail_timeout=30s` marks a backend unavailable after the configured number of qualifying failures within the window and makes it eligible for retry after that period. NGINX learns from live requests; there are no scheduled active health probes in this release. `proxy_next_upstream` explicitly permits retries for connection errors, timeouts, HTTP 502, 503 and 504, with up to three attempts and a time budget. These settings do not guarantee uninterrupted service for all workloads.

## Phase 8 — Test backend failure and recovery

On the Azure backend only, stop NGINX during the authorized lab test:

```bash
sudo systemctl stop nginx
```

From the client, replace the example load balancer address and run:

```bash
bash scripts/test-failover.sh http://192.0.2.100 azure 30
```

Expected: AWS and GCP respond, Azure is absent, and failed requests are counted. Early failures can occur while NGINX detects the outage; repeat after a brief warm-up if needed and record any failures rather than hiding them. The test simulates one web service failure, not an entire cloud outage. Restore Azure even if the test fails:

```bash
sudo systemctl start nginx
```

Wait at least 30 seconds after the last failure and rerun `test-loadbalancing.sh` to confirm recovery. A failed test is not proof of successful failover. The original lab describes this procedure but does not include captured failover results.

## Phase 9 — Optional DNS and production boundaries

Create an A record in your own authorized DNS zone pointing to the real load balancer address. `lb.example.com` is a reserved example only. A single A record provides naming, not DNS load balancing or failover. Restrict HTTP to test clients. For a real public application, implement HTTPS, secure backend links, redundant load balancers, health-aware DNS or a managed global traffic service, monitoring, and application state consistency. These enhancements are not implemented here.

## Phase 10 — Cleanup and evidence

Delete the four VMs when the lab is complete, along with unused disks, snapshots, public IP allocations, firewall rules, DNS records and other resources created specifically for the lab. Do not delete shared resources. Verify each provider's billing dashboard; stopping a VM alone may not stop all charges.

Before publishing evidence, remove cloud account/subscription/project IDs, hostnames, public and private IPs, browser profile details, bookmarks, keys and credentials. Never publish the original unreviewed PDF or console screenshots. Use sanitized request counts and architecture diagrams instead.

See `VALIDATION.md` for the package's test scope and known limitations.
