# Validation and release limitations

## Checks performed on this public package

- All five Bash scripts passed `bash -n` syntax checks.
- NGINX 1.26.3 accepted the rendered template in an isolated local configuration using three loopback test backends.
- The actual verification scripts were run against the local NGINX process and three Python HTTP mock backends. The test replaced backend addresses and listener ports with temporary loopback endpoints only; it did not deploy cloud resources.

| Test | AWS | Azure | GCP | Failed | Result |
|---|---:|---:|---:|---:|---|
| All backends healthy (30 requests) | 10 | 10 | 10 | 0 | PASS |
| Azure mock backend stopped (30 requests) | 14 | 0 | 16 | 0 | PASS |
| Azure restored after 31 seconds (30 requests) | 10 | 10 | 10 | 0 | PASS |

Negative assertion: the failover checker correctly returned failure when the supposedly excluded Azure backend was actually healthy.

These are **local integration test results**, not cloud availability measurements. To reproduce, install Python 3, Bash, curl and NGINX on a disposable Linux test environment and run `python3 tests/local-smoke.py`. The test launches a temporary NGINX instance and mock HTTP servers on loopback high ports; it does not edit system NGINX configuration. Allow roughly 40 seconds for the recovery test. Exact request counts may vary.

## Not yet verified

- Fresh Ubuntu 22.04 VM package installation and systemd setup helpers on each cloud.
- Live AWS/Azure/GCP networking, firewalls, routing and DNS in a new deployment.
- Live cloud failover and recovery using the updated configuration.
- TLS, redundant load balancers, active health checks and DNS failover (not implemented).
- Production performance, security assessment, availability guarantees and application state consistency.

## Publication review

The package was created from new text, templates and scripts rather than copying the original PDF or cloud screenshots. It uses only reserved documentation IPs and loopback addresses in examples and tests. The original account details, real public addresses, personal contact details, private keys and cloud credentials are not included. Author attribution is retained. Before making the repository public, review all staged files and run a secret scanner. A clean scan is not a guarantee that no sensitive information exists.
