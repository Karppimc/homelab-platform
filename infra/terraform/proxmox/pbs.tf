# Proxmox Backup Server: one VM on the node with the backup HDD. Terraform
# creates the VM and downloads the installer ISO; the OS install and the PBS
# configuration (datastore, users, jobs) are done by hand and documented in
# CLAUDE.md. The static IP is set in the installer, not here.

resource "proxmox_download_file" "pbs_iso" {
  content_type       = "iso"
  datastore_id       = "local"
  node_name          = var.pbs.node_name
  url                = var.pbs_iso.url
  checksum           = var.pbs_iso.sha256
  checksum_algorithm = "sha256"
}

resource "proxmox_virtual_environment_vm" "pbs" {
  name      = "pbs"
  vm_id     = var.pbs.vm_id
  node_name = var.pbs.node_name
  tags      = ["terraform", "backup"]
  on_boot   = true

  # The ISO installer does not ship the guest agent; with it enabled the
  # provider would wait for an agent that never answers.
  agent {
    enabled = false
  }

  operating_system {
    type = "l26"
  }

  # A generic CPU model instead of "host", so the VM can move between the two
  # nodes, whose CPUs differ.
  cpu {
    cores = var.pbs.cores
    type  = "x86-64-v2-AES"
  }

  memory {
    dedicated = var.pbs.memory
  }

  network_device {
    bridge = "vmbr0"
  }

  cdrom {
    file_id   = proxmox_download_file.pbs_iso.id
    interface = "ide2"
  }

  # The empty OS disk falls through to the ISO on first boot; after the
  # install the VM boots from the disk.
  boot_order = ["scsi0", "ide2"]

  disk {
    datastore_id = var.datastore_id
    interface    = "scsi0"
    size         = var.pbs.os_disk
    discard      = "on"
    ssd          = true
  }

  # The datastore. Excluded from Proxmox backups: backing up the backups would
  # copy terabytes into themselves.
  disk {
    datastore_id = var.pbs.data_datastore_id
    interface    = "scsi1"
    size         = var.pbs.data_disk
    file_format  = "raw"
    backup       = false
  }

  stop_on_destroy = true

  lifecycle {
    # Destroying this VM deletes the data disk and every backup on it.
    prevent_destroy = true
  }
}
