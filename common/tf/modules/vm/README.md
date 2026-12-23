# OpenStack VM module

A module to provision a VM in an OpenStack cloud. Its defaults target the
STFC Cloud environment (aka RAL); callers can override the cloud-specific
settings and pass an OpenStack provider configuration.

## S3 state backend credentials

The calling configuration, not this module, configures the state backend.
For deployments using the STFC OpenStack object store's S3-compatible
backend, configure S3 credentials before running `tofu init`:

1. Authenticate to the OpenStack project that owns the state bucket. Find
   its project ID with `openstack project list`.
2. Run `openstack credential list` and find the project's S3/EC2 credential.
   Retrieve its credential data with `openstack credential show <credential-id>`
   if needed.
3. Set `AWS_ACCESS_KEY_ID` and `AWS_SECRET_ACCESS_KEY` to the credential's
   `access` and `secret` values, respectively, or add them to
   `~/.aws/credentials`:

   ```ini
   [default]
   aws_access_key_id = <access>
   aws_secret_access_key = <secret>
   ```

These are separate from the OpenStack cloud credentials used to manage VMs.
Keep credential output and files private; do not commit secrets or put them
in Terraform variables.

## Input variables

| Name                      | Type   | Default                    | Description                                                                                                                                                   |
| ------------------------- | ------ | -------------------------- | ------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| `deployment_name`         | string | Required                   | The name of the deployment - to distinguish it from others - e.g. 'mango', 'onyx', 'beige'                                                                    |
| `image_name`              | string | `ubuntu-noble-24.04-nogui` | OpenStack image name; the most recent matching image is used.                                                                                                 |
| `flavour`                 | string | `l3.nano`                  | OpenStack compute flavour name.                                                                                                                               |
| `network`                 | string | `UKSRC-Network`            | OpenStack network name.                                                                                                                                       |
| `primary_user`            | string | `ubuntu`                   | Username created by cloud-init and used to connect with Ansible.                                                                                              |
| `primary_user_ssh_key`    | string | Required                   | SSH public key for the primary user.                                                                                                                          |
| `subnet_cidr`             | string | `192.168.64.0/22`          | CIDR used to select the subnet and passed to Ansible as `SUBNET_CIDR`.                                                                                        |
| `fixed_ip`                | string | Required                   | Fixed IP address for the VM on the selected subnet.                                                                                                           |
| `floating_ip`             | string | Required                   | Existing floating IP address to associate with the VM port.                                                                                                   |
| `additional_dependencies` | bool   | `false`                    | Whether to run the optional dependency provisioning step.                                                                                                     |
| `ansible_dir`             | string | `null`                     | Caller Ansible directory; defaults to `../ansible` relative to the root Terraform module. Relative overrides are resolved from Terraform's working directory. |
| `ansible_use_floating_ip` | bool   | `false`                    | Connect Ansible to the floating IP rather than the instance's internal address.                                                                               |

The module also reads `cloud-config.yaml.tpl` from Terraform's working
directory, passing it `primary_user` and `primary_key`.

The `security_group_id` output identifies the VM's security group for
caller-specific rules.

## Ansible provisioning

Terraform runs Ansible locally, in this order: system update, optional
dependencies, user management, and opkssh setup. The system update waits 60
seconds before starting. The machine running Terraform needs Bash,
`ansible-playbook`, the required Ansible collections, network access to the
instance's `access_ip_v4` (or its floating IP if `ansible_use_floating_ip` is
enabled), and the private key corresponding to
`primary_user_ssh_key`. Playbooks must target the supplied host and perform any
necessary privilege escalation. Ansible host key checking is disabled by the
module.

The module supplies `ansible/update_system.yml`, `ansible/manage_users.yml`,
and `ansible/add_opkssh.yml`. They use the shared roles in
`common/ansible/roles`; keep that directory at its current relative location
to the module. The caller supplies configuration in `ansible_dir`, which is
also the working directory for each playbook:

| Path                        | Assumption                                                                                                                                                                                                    |
| --------------------------- | ------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| `group_vars/all/system.yml` | Required variables for the system update playbook, including `slack_webhook_url` on Ubuntu.                                                                                                                   |
| `group_vars/all/users.yml`  | Required variables for user management and opkssh, including `additional_users` (which may be an empty list). See the [manage_users role](../../../ansible/roles/manage_users/README.md) for the user fields. |
| `.env`                      | Optional Bash file sourced and exported before each playbook.                                                                                                                                                 |
| `dependencies.yml`          | Caller-provided playbook, required when `additional_dependencies` is true. It must target the supplied host and perform any required privilege escalation.                                                    |
| `roles/`                    | Optional caller-specific roles, available to the dependency playbook.                                                                                                                                         |

The module adds the shared and caller role directories to
`ANSIBLE_ROLES_PATH`, followed by any existing value from the environment or
`.env`. The standard playbooks load the caller's variable files explicitly.
Terraform tracks changes to each standard playbook, its shared role and its
variable file; `.env` changes trigger the system update step. The dependency
step tracks `dependencies.yml` and files under the caller's `roles/` directory.
Changes to files referenced by the dependency playbook outside these paths are
not tracked automatically.
