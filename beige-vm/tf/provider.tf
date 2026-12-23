terraform {
  required_version = ">=1.12.0"
  required_providers {
    openstack = {
      source  = "terraform-provider-openstack/openstack"
      version = "~> 3.4"
    }
  }

  backend "s3" {
    endpoint                    = "s3.echo.stfc.ac.uk"
    bucket                      = "tofu-state"
    key                         = "beige-vm/beige-vm.state"
    use_lockfile                = true
    region                      = "RegionOne"
    skip_region_validation      = true
    skip_credentials_validation = true
    skip_metadata_api_check     = true
    skip_requesting_account_id  = true
    use_path_style              = true
  }
}

provider "openstack" {
  alias    = "by_cloud"
  for_each = local.clouds
  cloud    = each.value.cloud
}
