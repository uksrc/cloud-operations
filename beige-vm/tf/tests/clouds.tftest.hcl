mock_provider "openstack" {
  alias = "by_cloud"
  for_each = var.clouds == null ? {} : {
    for name, entries in {
      for cloud in var.clouds : cloud.name => cloud...
      if cloud == null ? false : cloud.name != null
    } : name => entries[0]
  }
}

mock_provider "null" {}

variables {
  primary_user_ssh_key = "ssh-rsa test"
  ansible_dir          = "tests/ansible"
  clouds = [
    {
      name        = "first"
      cloud       = "first-cloud"
      image_name  = "first-image"
      flavour     = "first-flavour"
      network     = "first-network"
      subnet_cidr = "192.168.64.0/22"
      fixed_ip    = "192.168.67.107"
      floating_ip = "130.246.80.179"
    },
    {
      name                    = "second"
      cloud                   = "second-cloud"
      image_name              = "second-image"
      flavour                 = "second-flavour"
      network                 = "second-network"
      subnet_cidr             = "10.0.0.0/24"
      fixed_ip                = "10.0.0.10"
      floating_ip             = "203.0.113.10"
      ansible_use_floating_ip = true
    }
  ]
}

run "all_clouds" {
  command = plan

  assert {
    condition     = length(module.vm) == 2 && module.vm["first"].fixed_ip_address == "192.168.67.107" && module.vm["second"].fixed_ip_address == "10.0.0.10"
    error_message = "Each cloud must receive a VM with its own IP address."
  }

  assert {
    condition = length(openstack_networking_secgroup_rule_v2.beige_service) == 2 && alltrue([
      for rule in openstack_networking_secgroup_rule_v2.beige_service :
      rule.direction == "ingress" && rule.ethertype == "IPv4" && rule.protocol == "tcp" &&
      rule.port_range_min == 9617 && rule.port_range_max == 9618 && rule.remote_ip_prefix == "0.0.0.0/0"
    ])
    error_message = "Every enabled cloud must allow public IPv4 TCP ports 9617 and 9618."
  }

  assert {
    condition = length(openstack_networking_secgroup_rule_v2.http) == 2 && alltrue([
      for name, rule in openstack_networking_secgroup_rule_v2.http :
      contains(keys(module.vm), name) && rule.security_group_id == module.vm[name].security_group_id &&
      rule.direction == "ingress" && rule.ethertype == "IPv4" && rule.protocol == "tcp" &&
      rule.port_range_min == 80 && rule.port_range_max == 80 && rule.remote_ip_prefix == "0.0.0.0/0"
    ])
    error_message = "Every enabled cloud must allow public IPv4 TCP port 80 on its VM security group."
  }

  assert {
    condition = length(openstack_networking_secgroup_rule_v2.https) == 2 && alltrue([
      for name, rule in openstack_networking_secgroup_rule_v2.https :
      contains(keys(module.vm), name) && rule.security_group_id == module.vm[name].security_group_id &&
      rule.direction == "ingress" && rule.ethertype == "IPv4" && rule.protocol == "tcp" &&
      rule.port_range_min == 443 && rule.port_range_max == 443 && rule.remote_ip_prefix == "0.0.0.0/0"
    ])
    error_message = "Every enabled cloud must allow public IPv4 TCP port 443 on its VM security group."
  }
}

run "retire_cloud" {
  command = plan

  variables {
    clouds = [
      {
        name        = "first"
        cloud       = "first-cloud"
        image_name  = "first-image"
        flavour     = "first-flavour"
        network     = "first-network"
        subnet_cidr = "192.168.64.0/22"
        fixed_ip    = "192.168.67.107"
        floating_ip = "130.246.80.179"
        enabled     = false
      }
    ]
  }

  assert {
    condition = length(module.vm) == 0 && length(openstack_networking_secgroup_rule_v2.beige_service) == 0 && (
      length(openstack_networking_secgroup_rule_v2.http) == 0 && length(openstack_networking_secgroup_rule_v2.https) == 0
    )
    error_message = "A disabled cloud should retain its provider without a VM or ingress rules."
  }
}

run "missing_clouds" {
  command = plan

  variables {
    clouds = null
  }

  expect_failures = [var.clouds]
}

run "invalid_cloud_setting" {
  command = plan

  variables {
    clouds = [{
      name        = "first"
      cloud       = "first-cloud"
      image_name  = ""
      flavour     = "first-flavour"
      network     = "first-network"
      subnet_cidr = "192.168.64.0/22"
      fixed_ip    = "192.168.67.107"
      floating_ip = "130.246.80.179"
    }]
  }

  expect_failures = [var.clouds]
}

run "duplicate_names" {
  command = plan

  variables {
    clouds = [
      {
        name        = "same"
        cloud       = "first-cloud"
        image_name  = "first-image"
        flavour     = "first-flavour"
        network     = "first-network"
        subnet_cidr = "192.168.64.0/22"
        fixed_ip    = "192.168.67.107"
        floating_ip = "130.246.80.179"
      },
      {
        name        = "same"
        cloud       = "second-cloud"
        image_name  = "second-image"
        flavour     = "second-flavour"
        network     = "second-network"
        subnet_cidr = "10.0.0.0/24"
        fixed_ip    = "10.0.0.10"
        floating_ip = "203.0.113.10"
      }
    ]
  }

  expect_failures = [var.clouds]
}

run "duplicate_clouds" {
  command = plan

  variables {
    clouds = [
      {
        name        = "first"
        cloud       = "same-cloud"
        image_name  = "first-image"
        flavour     = "first-flavour"
        network     = "first-network"
        subnet_cidr = "192.168.64.0/22"
        fixed_ip    = "192.168.67.107"
        floating_ip = "130.246.80.179"
      },
      {
        name        = "second"
        cloud       = "same-cloud"
        image_name  = "second-image"
        flavour     = "second-flavour"
        network     = "second-network"
        subnet_cidr = "10.0.0.0/24"
        fixed_ip    = "10.0.0.10"
        floating_ip = "203.0.113.10"
      }
    ]
  }

  expect_failures = [var.clouds]
}
