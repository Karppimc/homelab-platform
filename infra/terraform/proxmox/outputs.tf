output "k3s_nodes" {
  description = "Static IPv4 address of each k3s node, keyed by VM name."
  value       = { for name, node in var.k3s_nodes : name => node.ip }
}

output "pbs_vm_id" {
  description = "VM ID of the Proxmox Backup Server VM."
  value       = proxmox_virtual_environment_vm.pbs.vm_id
}
