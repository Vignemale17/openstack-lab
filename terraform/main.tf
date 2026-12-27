terraform {
  required_providers {
    openstack = {
      source  = "terraform-provider-openstack/openstack"
      version = "~> 3.0"
    }
  }
}

# Les identifiants viennent de clouds.yaml, jamais du dépôt
provider "openstack" {
  cloud = "labo"
}

data "openstack_networking_network_v2" "public" {
  name = "public"
}

data "openstack_images_image_v2" "cirros" {
  name        = "cirros-0.6.3-x86_64-disk"
  most_recent = true
}

resource "openstack_networking_network_v2" "lab" {
  name = "lab-net"
}

resource "openstack_networking_subnet_v2" "lab" {
  name       = "lab-subnet"
  network_id = openstack_networking_network_v2.lab.id
  cidr       = "10.10.0.0/24"
}

resource "openstack_networking_router_v2" "lab" {
  name                = "lab-router"
  external_network_id = data.openstack_networking_network_v2.public.id
}

resource "openstack_networking_router_interface_v2" "lab" {
  router_id = openstack_networking_router_v2.lab.id
  subnet_id = openstack_networking_subnet_v2.lab.id
}

resource "openstack_networking_secgroup_v2" "lab" {
  name = "lab-sg"
}

resource "openstack_networking_secgroup_rule_v2" "ssh" {
  security_group_id = openstack_networking_secgroup_v2.lab.id
  direction         = "ingress"
  ethertype         = "IPv4"
  protocol          = "tcp"
  port_range_min    = 22
  port_range_max    = 22
  remote_ip_prefix  = "0.0.0.0/0"
}

resource "openstack_networking_secgroup_rule_v2" "icmp" {
  security_group_id = openstack_networking_secgroup_v2.lab.id
  direction         = "ingress"
  ethertype         = "IPv4"
  protocol          = "icmp"
  remote_ip_prefix  = "0.0.0.0/0"
}

resource "openstack_networking_port_v2" "web" {
  name               = "web-port"
  network_id         = openstack_networking_network_v2.lab.id
  security_group_ids = [openstack_networking_secgroup_v2.lab.id]

  fixed_ip {
    subnet_id = openstack_networking_subnet_v2.lab.id
  }
}

resource "openstack_compute_instance_v2" "web" {
  name        = "web1"
  image_id    = data.openstack_images_image_v2.cirros.id
  flavor_name = "m1.tiny"

  network {
    port = openstack_networking_port_v2.web.id
  }
}

resource "openstack_networking_floatingip_v2" "web" {
  pool = data.openstack_networking_network_v2.public.name
}

resource "openstack_networking_floatingip_associate_v2" "web" {
  floating_ip = openstack_networking_floatingip_v2.web.address
  port_id     = openstack_networking_port_v2.web.id

  depends_on = [openstack_networking_router_interface_v2.lab]
}

output "ip_flottante" {
  value = openstack_networking_floatingip_v2.web.address
}
