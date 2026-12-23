variable "primary_user_ssh_key" {
  description = "Set in host_user.auto.tfvars"
  type        = string
}

variable "ansible_dir" {
  description = "Directory containing Ansible configuration; defaults to ../ansible"
  type        = string
  default     = null
}

variable "clouds" {
  description = "OpenStack clouds and VM settings; use enabled = false to retire a cloud"
  type = list(object({
    name                    = string
    cloud                   = string
    image_name              = string
    flavour                 = string
    network                 = string
    subnet_cidr             = string
    fixed_ip                = string
    floating_ip             = string
    enabled                 = optional(bool, true)
    ansible_use_floating_ip = optional(bool, false)
  }))
  default = null

  validation {
    condition = var.clouds == null ? false : alltrue([
      for cloud in var.clouds : cloud == null ? false : alltrue([
        for value in [cloud.name, cloud.cloud, cloud.image_name, cloud.flavour, cloud.network, cloud.subnet_cidr, cloud.fixed_ip, cloud.floating_ip] :
        value == null ? false : trimspace(value) != ""
      ])
    ])
    error_message = "Each cloud must have non-empty name, cloud, image, flavour, network, CIDR, and IP settings."
  }

  validation {
    condition     = var.clouds == null ? true : length(distinct([for cloud in var.clouds : cloud == null ? null : cloud.name])) == length(var.clouds)
    error_message = "Each cloud must have a unique name."
  }

  validation {
    condition     = var.clouds == null ? true : length(distinct([for cloud in var.clouds : cloud == null ? null : cloud.cloud])) == length(var.clouds)
    error_message = "Each clouds.yaml entry may only be used once."
  }
}

locals {
  clouds = var.clouds == null ? {} : {
    for name, entries in {
      for cloud in var.clouds : cloud.name => cloud...
      if cloud == null ? false : cloud.name != null
    } : name => entries[0]
  }
}

module "vm" {
  source   = "../../common/tf/modules/vm"
  for_each = { for name, cloud in local.clouds : name => cloud if cloud.enabled }

  providers = {
    openstack = openstack.by_cloud[each.key]
  }

  deployment_name         = "beige"
  primary_user_ssh_key    = var.primary_user_ssh_key
  floating_ip             = each.value.floating_ip
  fixed_ip                = each.value.fixed_ip
  image_name              = each.value.image_name
  flavour                 = each.value.flavour
  network                 = each.value.network
  subnet_cidr             = each.value.subnet_cidr
  ansible_dir             = var.ansible_dir
  ansible_use_floating_ip = each.value.ansible_use_floating_ip
  additional_dependencies = true
}

resource "openstack_networking_secgroup_rule_v2" "beige_service" {
  for_each = { for name, cloud in local.clouds : name => cloud if cloud.enabled }
  provider = openstack.by_cloud[each.key]

  direction         = "ingress"
  ethertype         = "IPv4"
  protocol          = "tcp"
  port_range_min    = 9617
  port_range_max    = 9618
  remote_ip_prefix  = "0.0.0.0/0"
  security_group_id = module.vm[each.key].security_group_id
  description       = "Allow Beige service TCP ports from anywhere"
}

resource "openstack_networking_secgroup_rule_v2" "http" {
  for_each = { for name, cloud in local.clouds : name => cloud if cloud.enabled }
  provider = openstack.by_cloud[each.key]

  direction         = "ingress"
  ethertype         = "IPv4"
  protocol          = "tcp"
  port_range_min    = 80
  port_range_max    = 80
  remote_ip_prefix  = "0.0.0.0/0"
  security_group_id = module.vm[each.key].security_group_id
  description       = "Allow HTTP from anywhere"
}

resource "openstack_networking_secgroup_rule_v2" "https" {
  for_each = { for name, cloud in local.clouds : name => cloud if cloud.enabled }
  provider = openstack.by_cloud[each.key]

  direction         = "ingress"
  ethertype         = "IPv4"
  protocol          = "tcp"
  port_range_min    = 443
  port_range_max    = 443
  remote_ip_prefix  = "0.0.0.0/0"
  security_group_id = module.vm[each.key].security_group_id
  description       = "Allow HTTPS from anywhere"
}
