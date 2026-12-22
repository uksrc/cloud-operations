# Beige VMs

This configuration deploys one Beige VM per enabled OpenStack cloud in the
`clouds` list. Each VM uses the shared
[VM module](../../common/tf/modules/vm/README.md) and Ansible setup.

Each Beige VM's OpenStack security group allows public IPv4 TCP ingress on
ports 80, 443, 9617 and 9618, in addition to SSH. Host firewalls and applications must
also permit and listen on those ports.

## Prerequisites

- OpenTofu 1.12 or later and access to the existing S3-compatible state backend.
  Configure `AWS_ACCESS_KEY_ID` and `AWS_SECRET_ACCESS_KEY`, or an AWS
  credentials file, for the `tofu-state` bucket. See
  [S3 state backend credentials](../../common/tf/modules/vm/README.md#s3-state-backend-credentials).
- An entry in `clouds.yaml` for each cloud, including credentials. Avoid
  unrelated `OS_*` environment variables that could override cloud-specific
  credentials; the `cloud` field selects the `clouds.yaml` entry.
- Ansible, SSH access from the machine running OpenTofu to each VM's chosen
  Ansible address, and the required configuration and collections described in the
  [VM module](../../common/tf/modules/vm/README.md). In particular, copy
  `../ansible/group_vars/all/users.yml.example` to `users.yml` and configure
  it. All VMs use the same Ansible configuration and primary SSH key.
- Copy `host_user.auto.tfvars.example` to `host_user.auto.tfvars` and set
  `primary_user_ssh_key`.

## Configure clouds

Copy [clouds.auto.tfvars.example](clouds.auto.tfvars.example) to
`clouds.auto.tfvars`. Add one object to `clouds` for each desired VM, and
replace its example values with the `clouds.yaml` entry name and the actual
image, flavour, network, subnet CIDR, available fixed IP, and existing
floating IP for that cloud. Remove the example second cloud if it is not
needed. Each `name` and each `cloud` must be unique. Images must be compatible
with the module's Ubuntu cloud-init and Ansible configuration.

Ansible normally connects to the instance's internal address. Set
`ansible_use_floating_ip = true` on a cloud entry to connect to its floating
IP instead, for example when running OpenTofu outside the internal network.
Ensure SSH is reachable there and the corresponding private key is available.
Changing this setting reruns the affected Ansible provisioning steps.

OpenTofu loads `clouds.auto.tfvars` automatically. There is no separate
`network.auto.tfvars` or `target_clouds` setting. The `name` field is a
stable OpenTofu state key, not the `clouds.yaml` entry; reordering the list is
safe, but changing a name or changing the cloud behind a name is not. Never
point an existing entry at a different cloud.

To remove a VM, first set `enabled = false` on its entry, retaining its
`name`, `cloud`, other settings and credentials. Review and apply the plan
to destroy that VM and its resources. Only then remove the entry and apply
again. Removing an entry before destroying its resources removes the provider
configuration needed to manage them; restore the entry if this happens.

## Migrate an existing deployment

Before applying this configuration, prepare `clouds.auto.tfvars` with the
actual settings of every existing VM. Keep the existing backend, and back up
the state securely: state can contain sensitive data. The old primary cloud is
the cloud previously selected by `OS_CLOUD`; use that same cloud and its
existing image, flavour, network and IP settings in the new entry.

Run `tofu init` and inspect `tofu state list`. Move each existing module to
its corresponding new key **before planning**. For example, with entries named
`primary` and `secondary`:

```shell
# Use the first command if the primary module is unindexed in state;
# otherwise use the second. Do not run both.
tofu state mv 'module.vm' 'module.vm["primary"]'
tofu state mv 'module.vm[0]' 'module.vm["primary"]'

# Only if the earlier secondary module exists in state:
tofu state mv 'module.secondary_vm[0]' 'module.vm["secondary"]'
```

Use the actual entry names if different. Remove any old local
`network.auto.tfvars` and old `target_clouds` or `secondary_cloud` settings.
Review the first plan for unexpected changes or replacements before applying;
the state move does not move VMs between clouds.

## Usage

```shell
cd beige-vm/tf
tofu init
tofu plan
tofu apply
```

Do not put credentials in the variables file or commit private keys. The
offline, mocked tests can be run with `tofu test` after initialization; they
do not create cloud resources.
