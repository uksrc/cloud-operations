terraform {
  required_providers {
    openstack = {
      source = "terraform-provider-openstack/openstack"
    }
  }
}

# Inputs

variable "deployment_name" {
  description = "The name of the deployment - to distinguish it from others - e.g. 'mango', 'onyx', 'beige'"
  type        = string
}

variable "image_name" {
  description = "The machine image to use"
  type        = string
  default     = "ubuntu-noble-24.04-nogui"
}

variable "flavour" {
  description = "The machine flavour to use"
  type        = string
  default     = "l3.nano"
}

variable "network" {
  description = "The network to connect the VM to"
  type        = string
  default     = "UKSRC-Network"
}

variable "subnet_cidr" {
  description = "CIDR of the internal network allowed to access the VM"
  type        = string
  default     = "192.168.64.0/22"
}

variable "primary_user" {
  description = "Username for the primary user created via cloud-init"
  type        = string
  default     = "ubuntu"
}

variable "primary_user_ssh_key" {
  description = "SSH public key for the primary user"
  type        = string
}

variable "fixed_ip" {
  description = "Fixed IP address for the VM within the internal network"
  type        = string
}

variable "floating_ip" {
  description = "Floating IP address for the VM for external access"
  type        = string
}

# Data

data "openstack_images_image_v2" "openstack_image" {
  name        = var.image_name
  most_recent = true
}

data "openstack_compute_flavor_v2" "vm_flavour" {
  name = var.flavour
}

data "openstack_networking_network_v2" "uksrc_network" {
  name = var.network
}

data "openstack_networking_subnet_v2" "uksrc_subnet" {
  network_id = data.openstack_networking_network_v2.uksrc_network.id
  cidr       = var.subnet_cidr
}

# Resources

resource "openstack_compute_keypair_v2" "vm_user_primary_key" {
  name       = "${var.deployment_name}-${var.primary_user}"
  public_key = var.primary_user_ssh_key
}

resource "openstack_networking_secgroup_v2" "vm_security_group" {
  name        = "${var.deployment_name}-vm-sg"
  description = "Security group for the VM - allows internal network access"
}

resource "openstack_networking_secgroup_rule_v2" "vm_ssh" {
  direction         = "ingress"
  ethertype         = "IPv4"
  protocol          = "tcp"
  port_range_min    = 22
  port_range_max    = 22
  remote_ip_prefix  = "0.0.0.0/0"
  security_group_id = openstack_networking_secgroup_v2.vm_security_group.id
  description       = "Allow SSH from anywhere"
}

resource "openstack_networking_port_v2" "internal_port" {
  name           = "${var.deployment_name}-vm-port"
  network_id     = data.openstack_networking_network_v2.uksrc_network.id
  admin_state_up = true

  fixed_ip {
    subnet_id  = data.openstack_networking_subnet_v2.uksrc_subnet.id
    ip_address = var.fixed_ip
  }

  security_group_ids = [
    openstack_networking_secgroup_v2.vm_security_group.id
  ]
}

resource "openstack_compute_instance_v2" "vm" {
  name      = "${var.deployment_name}-vm"
  image_id  = data.openstack_images_image_v2.openstack_image.id
  flavor_id = data.openstack_compute_flavor_v2.vm_flavour.flavor_id
  key_pair  = openstack_compute_keypair_v2.vm_user_primary_key.name

  user_data = templatefile("${path.root}/cloud-config.yaml.tpl", {
    primary_user = var.primary_user
    primary_key  = var.primary_user_ssh_key
  })

  network {
    port = openstack_networking_port_v2.internal_port.id
  }
}

resource "openstack_networking_floatingip_associate_v2" "vm_floating_ip_assoc" {
  floating_ip = var.floating_ip
  port_id     = openstack_networking_port_v2.internal_port.id
}

# Outputs

output "instance_id" {
  description = "Instance ID"
  value       = openstack_compute_instance_v2.vm.id
}

output "security_group_id" {
  description = "ID of the VM's security group"
  value       = openstack_networking_secgroup_v2.vm_security_group.id
}

output "primary_user" {
  description = "Username of the primary user"
  value       = var.primary_user
}

output "primary_keypair_name" {
  description = "Name of the keypair for the primary user"
  value       = openstack_compute_keypair_v2.vm_user_primary_key.name
}

output "fixed_ip_address" {
  description = "Fixed internal IP address of the VM"
  value       = var.fixed_ip
}

output "instance_ip_address" {
  description = "Internal IP address of the VM instance"
  value       = openstack_compute_instance_v2.vm.access_ip_v4
}

output "external_ip_address" {
  description = "External IP address of the VM instance - i.e. on the internet"
  value       = openstack_networking_floatingip_associate_v2.vm_floating_ip_assoc.floating_ip
}
