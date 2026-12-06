variable "proxmox_endpoint" {
  description = "URL of the Proxmox VE API."
  type        = string
  default     = "https://192.168.1.50:8006/"
}

variable "proxmox_api_token" {
  description = "Proxmox API token in the form user@realm!tokenid=secret. Set it in terraform.tfvars (git-ignored)."
  type        = string
  sensitive   = true
}

variable "proxmox_nodes" {
  description = "Names of the nodes in the Proxmox cluster. Every k3s node's node_name must be one of them."
  type        = set(string)
  default     = ["pve", "pve2"]

  validation {
    condition = length(var.proxmox_nodes) > 0 && alltrue([
      for name in var.proxmox_nodes : can(regex("^[a-zA-Z0-9]([a-zA-Z0-9-]{0,61}[a-zA-Z0-9])?$", name))
    ])
    error_message = "The proxmox_nodes must not be empty, and each name must be a valid host name: letters, digits and hyphens, not starting or ending with a hyphen."
  }
}

variable "template_id" {
  description = "VM ID of the cloud-init template the nodes are cloned from."
  type        = number
  default     = 9000
}

variable "template_node_name" {
  description = "Name of the Proxmox node that holds the template. VMs on other nodes are cloned there and migrated."
  type        = string
  default     = "pve"

  validation {
    condition     = contains(var.proxmox_nodes, var.template_node_name)
    error_message = "The template_node_name must be one of proxmox_nodes."
  }
}

variable "datastore_id" {
  description = "Proxmox datastore that holds both the VM disk and the cloud-init drive."
  type        = string
  default     = "local-lvm"

  validation {
    condition     = length(trimspace(var.datastore_id)) > 0
    error_message = "The datastore_id must not be empty."
  }
}

variable "vm_username" {
  description = "Name of the user that cloud-init creates on each VM. Ansible connects as this user."
  type        = string
  default     = "santeri"

  validation {
    condition     = can(regex("^[a-z_][a-z0-9_-]{0,31}$", var.vm_username))
    error_message = "The vm_username must be a valid Linux user name: lowercase letters, digits, - and _, starting with a letter or _, at most 32 characters."
  }
}

variable "ssh_public_key_path" {
  description = "Path to the SSH public key that cloud-init installs for the VM user."
  type        = string
  default     = "~/.ssh/id_ed25519.pub"
}

variable "gateway" {
  description = "IPv4 address of the LAN gateway. Also used as the DNS server of the VMs."
  type        = string
  default     = "192.168.1.1"

  validation {
    condition     = can(regex("^\\d{1,3}(\\.\\d{1,3}){3}$", var.gateway)) && can(cidrhost("${var.gateway}/32", 0))
    error_message = "The gateway must be a valid IPv4 address without a prefix length, e.g. 192.168.1.1."
  }
}

variable "network_prefix_length" {
  description = "Prefix length of the LAN subnet, appended to each node's IPv4 address (24 means /24)."
  type        = number
  default     = 24

  validation {
    condition     = var.network_prefix_length >= 1 && var.network_prefix_length <= 32 && floor(var.network_prefix_length) == var.network_prefix_length
    error_message = "The network_prefix_length must be a whole number from 1 to 32."
  }
}

variable "k3s_nodes" {
  description = "Nodes of the k3s cluster, keyed by VM name. Add or remove an entry to resize the cluster; change node_name to migrate a VM to another Proxmox node. Memory is in MB, disk in GB."
  type = map(object({
    vm_id     = number
    node_name = string
    role      = string
    ip        = string
    cores     = number
    memory    = number
    disk      = number
  }))
  default = {
    "k3s-cp-1"     = { vm_id = 201, node_name = "pve", role = "control-plane", ip = "192.168.1.230", cores = 2, memory = 4096, disk = 30 }
    "k3s-worker-1" = { vm_id = 211, node_name = "pve", role = "worker", ip = "192.168.1.231", cores = 3, memory = 4096, disk = 50 }
    "k3s-worker-2" = { vm_id = 212, node_name = "pve2", role = "worker", ip = "192.168.1.232", cores = 3, memory = 4096, disk = 50 }
  }

  validation {
    condition     = alltrue([for node in values(var.k3s_nodes) : contains(var.proxmox_nodes, node.node_name)])
    error_message = "Each node's node_name must be one of proxmox_nodes."
  }

  validation {
    condition     = alltrue([for node in values(var.k3s_nodes) : contains(["control-plane", "worker"], node.role)])
    error_message = "Each node's role must be \"control-plane\" or \"worker\"."
  }

  validation {
    condition = alltrue([
      for node in values(var.k3s_nodes) :
      can(regex("^\\d{1,3}(\\.\\d{1,3}){3}$", node.ip)) && can(cidrhost("${node.ip}/32", 0))
    ])
    error_message = "Each node's ip must be a valid IPv4 address without a prefix length, e.g. 192.168.1.230."
  }

  validation {
    condition     = alltrue([for node in values(var.k3s_nodes) : node.cores >= 1 && floor(node.cores) == node.cores])
    error_message = "Each node's cores must be a whole number of at least 1."
  }

  validation {
    condition     = alltrue([for node in values(var.k3s_nodes) : node.memory >= 1024 && floor(node.memory) == node.memory])
    error_message = "Each node's memory must be a whole number of at least 1024 (MB)."
  }

  validation {
    condition     = alltrue([for node in values(var.k3s_nodes) : node.disk >= 10 && floor(node.disk) == node.disk])
    error_message = "Each node's disk must be a whole number of at least 10 (GB)."
  }
}

variable "pbs" {
  description = "Proxmox Backup Server VM. data_datastore_id is the node-local storage on the backup HDD. Disk sizes in GB, memory in MB."
  type = object({
    vm_id             = number
    node_name         = string
    cores             = number
    memory            = number
    os_disk           = number
    data_disk         = number
    data_datastore_id = string
  })
  default = {
    vm_id             = 300
    node_name         = "pve2"
    cores             = 2
    memory            = 4096
    os_disk           = 32
    data_disk         = 2700
    data_datastore_id = "usb-backup"
  }

  validation {
    condition     = contains(var.proxmox_nodes, var.pbs.node_name)
    error_message = "The pbs.node_name must be one of proxmox_nodes."
  }

  validation {
    condition     = var.pbs.vm_id >= 100 && var.pbs.vm_id <= 999999999 && floor(var.pbs.vm_id) == var.pbs.vm_id
    error_message = "The pbs.vm_id must be a whole number from 100 to 999999999."
  }

  validation {
    condition     = var.pbs.cores >= 2 && var.pbs.memory >= 2048 && var.pbs.os_disk >= 32
    error_message = "PBS needs at least 2 cores, 2048 MB of memory and a 32 GB OS disk."
  }

  validation {
    condition     = var.pbs.data_disk >= 10 && floor(var.pbs.data_disk) == var.pbs.data_disk && length(trimspace(var.pbs.data_datastore_id)) > 0
    error_message = "The pbs.data_disk must be a whole number of at least 10 (GB), and pbs.data_datastore_id must not be empty."
  }
}

variable "pbs_iso" {
  description = "Proxmox Backup Server installer ISO, downloaded by the node itself and checked against its SHA256 (from https://enterprise.proxmox.com/iso/SHA256SUMS)."
  type = object({
    url    = string
    sha256 = string
  })
  default = {
    url    = "https://enterprise.proxmox.com/iso/proxmox-backup-server_4.2-1.iso"
    sha256 = "2fb299deac3929253712c9c3dfc9237edbe70af83c8848467616b771a1d5453e"
  }

  validation {
    condition     = can(regex("^https://.+\\.iso$", var.pbs_iso.url)) && can(regex("^[0-9a-f]{64}$", var.pbs_iso.sha256))
    error_message = "The pbs_iso.url must be an https URL of an .iso file, and pbs_iso.sha256 a 64-character lowercase hex SHA256."
  }
}

variable "vm_cpu_type" {
  description = "QEMU CPU model of the k3s VMs. x86-64-v3 runs on both Proxmox nodes (i7-4720HQ Haswell, i5-9400T Coffee Lake), so a VM can live-migrate between them; \"host\" would expose each host's own CPU and allow offline moves only."
  type        = string
  default     = "x86-64-v3"

  validation {
    condition     = contains(["x86-64-v2-AES", "x86-64-v3", "host"], var.vm_cpu_type)
    error_message = "The vm_cpu_type must be x86-64-v2-AES, x86-64-v3 (both nodes support it) or host."
  }
}
