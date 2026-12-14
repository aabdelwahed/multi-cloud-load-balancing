# Multi-Cloud Load Balancing

**AWS · Microsoft Azure · Google Cloud | NGINX | Linux**

A hands-on multi-cloud proof of concept by Ahmed Abdelwahed. A centralized NGINX reverse proxy distributes web requests across three Ubuntu web servers hosted on AWS, Azure and Google Cloud. The lab demonstrates cross-cloud connectivity, round-robin load distribution and passive backend failure handling.

**Release:** v1.0

## Architecture

```mermaid
flowchart TD
    C[Client] -->|HTTP 80| LB[NGINX reverse proxy - AWS VM]
    LB -->|HTTP 80| A[AWS EC2 - NGINX]
    LB -->|HTTP 80| B[Azure VM - NGINX]
    LB -->|HTTP 80| G[GCP Compute Engine - NGINX]
```

The fourth VM hosts the load balancer. Each backend serves a distinct provider banner. The load balancer is a single point of failure; this is not a fully redundant production architecture. No active health checks, TLS or DNS failover are implemented by this release.

## What is included

- [Sanitized lab guide (PDF)](docs/Multi-Cloud-Load-Balancing-Lab-Public.pdf) and [Markdown instructions](docs/LAB-GUIDE.md).
- [NGINX configuration template](nginx/multicloud.conf.template), using round-robin and passive failure detection.
- Bash scripts for web server setup, load balancer setup, distribution verification and failover verification.
- [Validation notes](docs/VALIDATION.md) and a reproducible local smoke test (`tests/local-smoke.py`).

## Quick start

1. Provision four dedicated Ubuntu 22.04 LTS VMs: one backend per cloud and a separate load balancer on AWS. Review current prices and regional availability; free-tier eligibility is not guaranteed.
2. Configure cloud firewall rules: SSH only from your authorized management source; backend HTTP only from the load balancer's actual source address; load balancer HTTP only from authorized test clients.
3. Copy or clone this repository onto each VM. Use your own SSH keys and cloud accounts. On each backend, run the appropriate command (one per VM):

```bash
sudo bash scripts/setup-webserver.sh aws
sudo bash scripts/setup-webserver.sh azure
sudo bash scripts/setup-webserver.sh gcp
```

4. On the load balancer, supply your three actual reachable backend IPv4 addresses in AWS, Azure, GCP order. The following example uses non-routable documentation placeholders and **must be edited** before execution:

```bash
sudo bash scripts/setup-loadbalancer.sh 192.0.2.10 198.51.100.20 203.0.113.30
```

5. From an authorized client, verify distribution using your actual load balancer URL:

```bash
bash scripts/test-loadbalancing.sh http://192.0.2.100 30
```

6. Stop NGINX on one backend, run the failover test from the client, then restart NGINX on that backend. For example, with Azure stopped:

```bash
bash scripts/test-failover.sh http://192.0.2.100 azure 30
```

After restoration, wait at least 30 seconds from the last failure and rerun the distribution test. These scripts report actual observed responses; they do not simulate a cloud-wide outage or stop servers automatically. See the full lab guide for details.

## Security and cost

Use isolated lab VMs. Do not expose sensitive applications or credentials over HTTP. The original screenshots and environment-specific identifiers are intentionally excluded. All example IPs are RFC 5737 documentation addresses, and `lb.example.com` is an illustrative hostname. Never commit private keys, cloud credentials, local configuration, or account screenshots. Delete lab resources and verify billing when finished.

## Roadmap (not implemented)

Terraform provisioning, Ansible configuration, redundant load balancers, TLS, DNS failover, centralized monitoring and cloud-based acceptance tests.

## Project status

The original lab documented live responses from all three backends through one endpoint. The public package is a sanitized, corrected adaptation with new helper scripts. It does not claim a new live three-cloud deployment or measured uptime. See the validation notes for tests performed on this package.

**Author:** Ahmed Abdelwahed

No license has been selected yet. Public visibility alone does not grant an open-source license.
