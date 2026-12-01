mock_provider "openstack" {}
mock_provider "null" {}

variables {
  deployment_name      = "test"
  primary_user_ssh_key = "ssh-rsa test"
  fixed_ip             = "10.0.0.10"
  floating_ip          = "203.0.113.10"
  ansible_dir          = "tests/ansible"
}

run "internal_address_by_default" {
  command = plan

  module {
    source = "../../common/tf/modules/vm"
  }

  override_resource {
    target = openstack_compute_instance_v2.vm
    values = {
      access_ip_v4 = "10.0.0.10"
    }
  }

  assert {
    condition     = local.ansible_environment.VM_HOST_IP == "10.0.0.10"
    error_message = "Ansible should use the internal instance IP by default."
  }
}

run "floating_address" {
  command = plan

  module {
    source = "../../common/tf/modules/vm"
  }

  variables {
    ansible_use_floating_ip = true
  }

  assert {
    condition     = local.ansible_environment.VM_HOST_IP == "203.0.113.10"
    error_message = "Ansible should use the floating IP when requested."
  }
}
