# HPC VM Cluster Automation Script

This repository contains an automated solution to create a complete **HPC-style VM cluster** using **KVM, libvirt, cloud-init,** and **Ansible**.
It provisions Ubuntu 24.04 cloud-image VMs, configures networking, generates cloud-init data, prepares standalone QCOW2 images, and finally uses Ansible to deploy software and run a test program (`hello.c`) on each VM.

## Features
- Automatically creates **N number of VMs** (default: 5)
- Downloads Ubuntu 24.04 cloud image on first run
- Generates custom **cloud-init** user-data and meta-data
- Creates **standalone QCOW2 disks**
- Automatically builds the **libvirt network** (`vm-net`)
- Discovers VM IP addresses with `virsh net-dhcp-leases`
- Auto-generates an **Ansible inventory**
- Uses Ansible to:
    - Install GCC
    - Copy a test file `hello.c`
    - Compile it
    - Run it on each VM
    - Capture and print the output
- Fully automated workflow from VM creation → configuration → verification
- It also includes cleanup scripts to remove all VMs and virtual networks created by the main script.

## Directory Structure
The script automatically creates the following directories:
```
Seed/                # Cloud-init ISOs and temporary QCOW2 disks
Ubuntu_Cloud_Image/  # Downloaded base Ubuntu cloud image
Ansible/             # Inventory, playbooks, and files
Ansible/files/       # hello.c to be copied into VMs
```

## Repository Structure
```
.
├── create_and_configure_hpc.sh    # Main automation script
├── remove_vms_from_system.sh       # Deletes all VMs + disks
├── remove_network.sh               # Deletes libvirt network (vm-net)
├── create_network.sh               # Creates vm-net network
├── Seed/                           # Cloud-init ISO + VM disks
├── Ubuntu_Cloud_Image/             # Base cloud image
└── Ansible/
    ├── hosts                       # Auto-generated inventory
    ├── playbook.yml                # Auto-generated playbook
    └── files/hello.c               # Auto-generated example file
```

## Usage
### 1. Make the script executable
```
chmod +x create_and_configure_hpc.sh
```
### 2. Run the script
```
./create_and_configure_hpc.sh
```
The script:
1. Removes existing VMs
2. Recreates the vm-net network
3. Builds VMs: vm1, vm2, …
4. Extracts IP addresses
5. Generates Ansible inventory
6. Runs Ansible playbooks for each VM

## Requirements
Ensure the following packages are installed:
```
sudo apt install -y qemu-kvm libvirt-daemon-system virtinst cloud-image-utils ansible wget
```
Also verify your user is part of the **libvirt** and **kvm** groups:
```
sudo usermod -aG libvirt $(whoami)
sudo usermod -aG kvm $(whoami)
```


## Script Breakdown
### 1. VM Creation
- Base Ubuntu Noble (24.04) cloud image is downloaded if missing
- Each VM gets:
    - 2 vCPUs
    - 2GB RAM
    - 20GB standalone QCOW2 disk
    - Unique cloud-init ISO
    - Attached to vm-net

### 2. Cloud-init Configuration
Each VM gets:
- hostname
- a default `ubuntu` user (password: `ubuntu`)
- SSH key authentication
- `sudo` without password
- Python3 preinstalled
- A message printed to console during cloud-init

### 3. Ansible Inventory
The script continuously checks the VM DHCP leases until all VM IPs are available.<br>
An inventory is generated like:


```
[vm_cluster]
vm1 ansible_host=192.168.56.xxx ...
vm2 ansible_host=192.168.56.xxx ...
...
```
## Ansible Playbook
For each VM:
- Updates apt cache
- Installs GCC
- Copies `hello.c`
- Compiles it
- Runs it and captures output
- Stores result in `/tmp/hello_output.txt`

## Example `hello.c` Output
Each VM prints:
```
Hello, world!
```
The playbook logs the output during execution.

## Cleanup
To remove existing VMs, the script calls:
```
remove_vms_from_system.sh
```
To rebuild the network:
```
create_network.sh
```
Ensure these scripts are present and executable.


## Removing All VMs & Networks
Use following scripts to remove all VMs and the network `vm-net` from the system
```
./remove_network.sh
./remove_vms_from_system.sh
```
## Author
### Sanjit Kumar Roy
**Email:** sanjit.it@gmail.com