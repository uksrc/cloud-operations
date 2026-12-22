clouds = [
  {
    name         = "beige-global-ral"
    cloud        = "RAL"
    image_name   = "ubuntu-noble-24.04-nogui"
    flavour      = "l3.nano"
    network      = "UKSRC-Network"
    subnet_cidr  = "192.168.64.0/22"
    fixed_ip     = "192.168.67.107"
    floating_ip  = "130.246.80.179"
  },
  {
    name         = "beige-global-cam"
    cloud        = "uksrc-cam-all-envs"
    image_name   = "Ubuntu-Noble-24.04-20250313"
    flavour      = "vm.ska.cpu.himem.quarter"
    network      = "uksrc-ska-network"
    subnet_cidr  = "192.168.100.0/24"
    fixed_ip     = "192.168.100.100"
    floating_ip  = "128.232.226.176"
    enabled      = false
    ansible_use_floating_ip = true
  },
]
