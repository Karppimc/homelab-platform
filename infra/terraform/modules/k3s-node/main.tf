# k3s-node: Creates one k3s node as a Proxmox VM cloned from a cloud-init template.
#
# No provider block here: the calling configuration configures the provider.

resource "proxmox_virtual_environment_vm" "this" {
  name      = var.name
  vm_id     = var.vm_id
  node_name = var.node_name
  tags      = ["terraform", "k3s", var.role]
  on_boot   = true

  # A change of node_name migrates the VM. The provider's default is to
  # destroy and re-create it, which would lose everything on its disk.
  migrate = true

  # Never reboot a k3s node from an apply: a change that needs a restart (such
  # as the CPU type) would otherwise reboot every node in the plan at once. The
  # change waits as a pending Proxmox change until the node is drained and
  # rebooted from Proxmox (a reboot inside the guest does not apply it).
  reboot_after_update = false

  clone {
    vm_id = var.template_id
    # Proxmox cannot clone across nodes from non-shared storage; with the
    # template's node set, the provider clones there and migrates the copy.
    node_name = var.template_node_name == var.node_name ? null : var.template_node_name
  }

  lifecycle {
    # The clone attributes force a replacement when they change, but they only
    # matter when the VM is created. Without this, moving a VM to another node
    # (which changes clone.node_name) would replace it instead of migrating it.
    ignore_changes = [clone]
  }

  agent {
    enabled = true
  }

  cpu {
    cores = var.cores
    type  = var.cpu_type
  }

  memory {
    dedicated = var.memory
  }

  disk {
    datastore_id = var.datastore_id
    interface    = "scsi0"
    size         = var.disk
    discard      = "on"
    ssd          = true
  }

  initialization {
    datastore_id = var.datastore_id
    ip_config {
      ipv4 {
        address = "${var.ip}/${var.network_prefix_length}"
        gateway = var.gateway
      }
    }
    dns {
      servers = var.dns_servers
    }
    user_account {
      username = var.username
      keys     = [trimspace(var.ssh_public_key)]
    }
  }

  stop_on_destroy = true

  # The default (true) removes a destroyed VM from every backup job, and
  # Proxmox deletes a job whose last VM is gone: make down on 2026-12-19 deleted
  # "k3s VMs to PBS" and the rebuilt VMs had no backups. A job that names a
  # missing VM only logs an error for it until the VM is back.
  purge_on_destroy = false
}
