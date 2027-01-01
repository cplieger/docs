# Contributing to docs

The [shared rules](https://github.com/escarcelle/.github/blob/dev/CONTRIBUTING.md) for commits, releases and checks apply here. This repository has no `dev`, so open your pull request into `main`. Nothing here gets a version.

## Rules

- The code blocks in `docs/` are copies of files under `examples/`. Edit the file under `examples/`, then run `python3 scripts/snippets.py --write`. A block edited by hand, or a code block with no include marker, fails the Snippets check.
- A new or changed example lands with the test that boots it, a script under `tests/` and a job in `.github/workflows/examples.yaml`. An example no job boots ships untested, and nothing reports that.
- A test may add services or a test certificate through its own compose file under `tests/`, and may drop the host ports a proxy guide publishes, because a runner can already hold 80 or 443. It never changes any other setting the guide shows. Otherwise the test proves a configuration no reader runs.
- The Ports table in `docs/hardening.md` shows [`ports.yaml`](https://github.com/cplieger/ci/blob/main/ports.yaml) in cplieger/ci, the registry of every port a cplieger image listens on. Change a port there first, then here.
- CI fails a row naming no image in the registry, and an image with a port but no row. Each number in a row's other columns must be a port that image lists, in its own code span.
- Only these numbers are not read as ports: digits inside a word (`IPv4`), digits joined by dots (`1.0`), `HTTP/1.0`, `HTTP/1.1`, `HTTP/2`, `HTTP/3`, and a setting set to `0` in a code span (`METRICS_PORT=0`). Any other number fails, `HTTP/8080` included.
- CI reads `ports.yaml` at a fixed version of cplieger/ci. It is the one that `validate.yaml` of escarcelle/ci names as `PERSONAL`, at the commit that `.github/workflows/ci.yaml` pins here. So a registry change reaches this check only when both have moved.
- Guides and examples name no real host, domain or home network address. Use `example.com` names, the documentation ranges `192.0.2.0/24` and `203.0.113.0/24` for hosts, and `172.30.0.0/24` for the examples' Docker network.

## Checks

`python3 scripts/snippets.py --check` runs anywhere and needs only Python. `python3 -m unittest discover -s scripts` tests that check itself.

`bash tests/<topic>/<case>.sh` needs Docker with Compose v2, `sudo`, network access, and free ports 3000, 3100, 8080, 9090, 9093 and 9190. The reverse-proxy tests reach the proxy at its address on the Docker network, so they need a host that routes to container addresses, as rootful Docker Engine on Linux does. `bash tests/images/verify.sh` needs cosign, jq and a logged-in `gh` as well.

The Examples workflow runs these tests on pull requests that change `examples/`, `tests/` or the workflow. It is not a required check.
