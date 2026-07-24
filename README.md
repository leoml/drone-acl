# Drone - Network & HTTP Testing Pod

Ansible-based pod running inside a Kubernetes cluster (k3s) for network ACL, HTTP status code, and string content validation.

## Concept

Drone is a pod with an Ansible-based image that receives test maps and validates connectivity and HTTP responses. It supports three test types:

### ACL Test (TCP connectivity)
- **Destination IP** — target address
- **Port** — destination port

### HTTP Code Test
- **URL** — endpoint to request
- **Expected Code** — HTTP status code expected (e.g., 200, 301, 404)

### String Test
- **URL** — endpoint to request
- **Expected String** — string that must be present in the response body

The pod runs all tests and reports results (OK/FAIL).

## Project Structure

```
drone/
├── Vagrantfile              # VM with k3s for development/testing
├── Dockerfile               # Drone image (Ansible)
├── scripts/
│   ├── bootstrap.sh         # VM provisioning (installs k3s)
│   └── deploy.sh            # Deploy Drone to the cluster
├── k8s/
│   ├── namespace.yml        # Dedicated namespace
│   ├── job.yml              # Job that runs the tests
│   └── cronjob.yml          # CronJob for periodic tests (optional)
├── ansible/
│   ├── playbook.yml         # Testing playbook
│   └── inventory/hosts      # Localhost (local execution inside the pod)
├── tests/
│   ├── acl-map.yml          # ACL test map
│   ├── http-code-map.yml    # HTTP code test map
│   └── string-map.yml       # String test map
└── README.md
```

## Quick Start

```bash
# Start the VM with k3s
vagrant up

# Access the VM
vagrant ssh

# Build the image and deploy
cd /vagrant
./scripts/deploy.sh

# View results
kubectl -n drone logs job/drone-acl-test
```

## Test Maps

### acl-map.yml (TCP connectivity)

```yaml
acl_tests:
  - ip: "8.8.8.8"
    protocol: tcp
    port: 53
  - ip: "1.1.1.1"
    protocol: tcp
    port: 443
```

### http-code-map.yml (HTTP status code)

```yaml
http_code_tests:
  - url: "https://google.com"
    expected_code: 301
  - url: "https://1.1.1.1"
    expected_code: 200
```

### string-map.yml (Response body content)

```yaml
string_tests:
  - url: "https://example.com"
    expected_string: "Example Domain"
  - url: "https://httpbin.org/get"
    expected_string: '"url"'
```

## Output

```
OK   | tcp        | 8.8.8.8:53
FAIL | tcp        | 10.0.0.1:3306
OK   | http_code  | https://google.com        | expected=301 got=301
FAIL | http_code  | https://example.com:8080  | expected=200 got=timeout
OK   | string     | https://example.com       | search="Example Domain"
```

## Running a Custom Test Map

Edit the files in `tests/` directly, then redeploy:

```bash
# Redeploy (rebuilds ConfigMap from tests/ and re-runs the job)
./scripts/deploy.sh
```

Or update only the ConfigMap and re-run manually:

```bash
kubectl -n drone create configmap acl-map \
  --from-file=acl-map.yml=tests/acl-map.yml \
  --from-file=http-code-map.yml=tests/http-code-map.yml \
  --from-file=string-map.yml=tests/string-map.yml \
  --dry-run=client -o yaml | kubectl apply -f -

kubectl -n drone delete job drone-acl-test --ignore-not-found
kubectl apply -f /vagrant/k8s/job.yml
kubectl -n drone wait --for=condition=complete job/drone-acl-test --timeout=120s
kubectl -n drone logs job/drone-acl-test
```

## Running a One-Off Test from Inside the Pod

Start a pod that stays running:

```bash
kubectl -n drone run drone-shell --image=drone-acl:latest --image-pull-policy=Never \
  --command -- sleep 3600
```

Then exec into it and run tests:

```bash
kubectl -n drone exec -it drone-shell -- \
  ansible-playbook /drone/ansible/playbook.yml -i localhost, -c local \
  -e '{"acl_tests":[{"ip":"10.0.2.50","protocol":"tcp","port":8080}]}' \
  -e '{"http_code_tests":[{"url":"https://google.com","expected_code":301}]}' \
  -e '{"string_tests":[{"url":"https://example.com","expected_string":"Example Domain"}]}'
```

Clean up when done:

```bash
kubectl -n drone delete pod drone-shell
```

## Delete and Redeploy

```bash
# Delete the job
kubectl -n drone delete job drone-acl-test

# Redeploy
kubectl apply -f /vagrant/k8s/job.yml

# Delete everything (namespace + all resources)
kubectl delete namespace drone

# Full redeploy from scratch
kubectl apply -f /vagrant/k8s/namespace.yml
kubectl -n drone create configmap acl-map \
  --from-file=acl-map.yml=/vagrant/tests/acl-map.yml \
  --from-file=http-code-map.yml=/vagrant/tests/http-code-map.yml \
  --from-file=string-map.yml=/vagrant/tests/string-map.yml \
  --dry-run=client -o yaml | kubectl apply -f -
kubectl apply -f /vagrant/k8s/job.yml
```

## Ansible Modules Used

| Test | Module | Description |
|------|--------|-------------|
| ACL (TCP) | `ansible.builtin.wait_for` | Waits for a TCP port to accept connections |
| HTTP Code | `ansible.builtin.uri` | Makes HTTP request and validates status code |
| String Match | `ansible.builtin.uri` | Makes HTTP request and checks response body |

## Requirements

- VirtualBox
- Vagrant
- 1GB RAM available for the VM

## Feedback

If you found this project useful, feel free to tag me on [LinkedIn](https://www.linkedin.com/in/leonardoml/)!

Check out my blog at [infraascode.com.br](https://infraascode.com.br/)
