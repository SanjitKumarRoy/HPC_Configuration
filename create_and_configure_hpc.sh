#!/bin/bash

# ===============================================
# Title	: HPC VM Creation Script - Fully Standalone Images
# Author: Sanjit Kumar Roy
# Email	: sanjit.it@gmail.com
# ===============================================

#Number of VMs
VM_COUNT=3

# Base paths
BASE_DIR="$HOME/VM_HPC_Cluster"
SEED_DIR="$BASE_DIR/Seed"
IMG_DIR="$BASE_DIR/Ubuntu_Cloud_Image"
BASE_IMAGE="$IMG_DIR/noble-server-cloudimg-amd64.img"
VM_IMG_DIR="/var/lib/libvirt/images"
ANSIBLE_DIR="$BASE_DIR/Ansible"

# Virtual network
VM_NET="vm-net"

# Generate both private and public keys to login using ssh
ssh-keygen -t ed25519 -f ~/.ssh/hpc-key -N ""
PUB_KEY=$(cat ~/.ssh/hpc-key.pub)

# Create directory
mkdir -p $BASE_DIR
mkdir -p $SEED_DIR
mkdir -p $IMG_DIR
mkdir -p $ANSIBLE_DIR

# VM configuration
RAM=3072
VCPUS=2
DISK_SIZE=20G
OS_VARIANT="ubuntu24.04"

# Ansible inventory file
INVENTORY_FILE="$ANSIBLE_DIR/hosts"
# Ansible playbook file
PLAY_BOOK_FILE="$ANSIBLE_DIR/playbook.yml"

# Download ubuntu cloud image if missing
if [ ! -f "$BASE_IMAGE" ]; then
    echo "Downloading base cloud image..."
	wget -O "$BASE_IMAGE" https://cloud-images.ubuntu.com/noble/current/noble-server-cloudimg-amd64.img
fi

# Remove existing VMs in the system
./remove_vms_from_system.sh
# Create a network name "$VM_NET"; If "$VM_NET" exists then remove and re-create it.
./create_network.sh "$VM_NET"

# Loop to create given number of VMs ($VM_COUNT)
for i in `seq 1 $VM_COUNT`; do
    VM_NAME="vm$i"
    DISK_PATH="$SEED_DIR/${VM_NAME}.qcow2"
    STANDALONE_DISK="$SEED_DIR/${VM_NAME}-standalone.qcow2"
    SEED_ISO="$SEED_DIR/${VM_NAME}-seed.iso"

    echo "========== Creating VM: $VM_NAME =========="

    # 1. Generate cloud-init user-data/meta-data
    USER_DATA="$SEED_DIR/user-data-$VM_NAME"
    META_DATA="$SEED_DIR/meta-data-$VM_NAME"

	# user-data for cloud-init
    cat > "$USER_DATA" <<EOF
#cloud-config
hostname: $VM_NAME
manage_etc_hosts: true

users:
  - name: ubuntu
    gecos: Ubuntu User
    groups: [sudo, adm]
    sudo: ALL=(ALL) NOPASSWD:ALL
    shell: /bin/bash
    plain_text_passwd: ubuntu
    lock_passwd: false
    ssh_authorized_keys:
      - ${PUB_KEY}

ssh_pwauth: true
disable_root: true

package_update: true
package_upgrade: true
packages:
  - python3

runcmd:
  - echo "$VM_NAME ready via cloud-init"
EOF

	# meta-data for cloud-init
    cat > "$META_DATA" <<EOF
instance-id: $VM_NAME-123
local-hostname: $VM_NAME
EOF

    # 2. Create cloud-init ISO
    cloud-localds "$SEED_ISO" "$USER_DATA" "$META_DATA"

    # 3. Create VM disk
    qemu-img create -f qcow2 -b "$BASE_IMAGE" -F qcow2 "$DISK_PATH" "$DISK_SIZE"
    qemu-img convert -O qcow2 "$DISK_PATH" "$STANDALONE_DISK"

    # 4. Move to libvirt images
    sudo mv "$STANDALONE_DISK" "$VM_IMG_DIR"
    sudo mv "$SEED_ISO" "$VM_IMG_DIR"

    # 5. Run virt-install
    sudo virt-install \
      --name "$VM_NAME" \
      --ram $RAM \
      --vcpus $VCPUS \
      --disk path=/var/lib/libvirt/images/${VM_NAME}-standalone.qcow2,format=qcow2 \
      --disk path=/var/lib/libvirt/images/${VM_NAME}-seed.iso,device=cdrom \
      --os-variant $OS_VARIANT \
      --network network=$VM_NET \
      --graphics none \
      --import \
      --noautoconsole

done

# Get the VM names and IP addresses and put it into the file $INVENTORY_FILE for Ansible
while true; do
	# Clear previous inventory
	echo "[vm_cluster]" > "$INVENTORY_FILE"

	sudo virsh net-dhcp-leases $VM_NET | tail -n +3 | awk '{ 
	    ip=$5; gsub("/.*","",ip);   # remove /24
	    print ip " " $6             # print IP and VM name
	}' | grep -v '^[[:space:]]*$' | while read -r VM_IP VM_NAME; do
	    # Only process non-empty lines
	    echo "VM Name: $VM_NAME, IP: $VM_IP"
#	    echo "${VM_NAME} ansible_host=${VM_IP} ansible_user=ubuntu ansible_ssh_private_key_file=~/.ssh/${VM_NAME}-key ansible_ssh_common_args='-o StrictHostKeyChecking=no -o UserKnownHostsFile=/dev/null'" >> "$INVENTORY_FILE"
	    echo "${VM_NAME} ansible_host=${VM_IP} ansible_user=ubuntu ansible_ssh_private_key_file=~/.ssh/hpc-key ansible_ssh_common_args='-o StrictHostKeyChecking=no -o UserKnownHostsFile=/dev/null'" >> "$INVENTORY_FILE"
	done

	# Count lines in inventory file
    LINES_IN_FILE=$(wc -l < "$INVENTORY_FILE")

    # Check if it matches the expected VM count; $INVENTORY_FILE has one more entry than the VM count
    if [ "$LINES_IN_FILE" -gt "$VM_COUNT" ]; then
        echo "Inventory file is complete with $LINES_IN_FILE entries."
        break
    else
        echo "Inventory incomplete ($LINES_IN_FILE/$VM_COUNT). Retrying in 5 seconds..."
        sleep 5
    fi
done

echo "========== All VMs created! =========="

echo "Ansible inventory saved to $INVENTORY_FILE"
cat "$INVENTORY_FILE"

# Example generation for Ansible:
# Create hello.c file for Ansible to copy into VMs.
mkdir -p "$ANSIBLE_DIR/files"
HELLO_C_FILE="$ANSIBLE_DIR/files/hello.c"
cat >$HELLO_C_FILE<<EFO
#include <stdio.h>

int main() {
    printf("Hello, world!\n");
    return 0;
}
EFO


# Use Ansible to install gcc in the VMs, copy the hello.c file, complile and run it, report the output
for i in `seq 1 $VM_COUNT`; do
    VM_NAME="vm$i"
cat >$PLAY_BOOK_FILE<<EFO
---
- name: Install GCC, send and compile hello.c
  hosts: $VM_NAME
  become: yes
  tasks:
    - name: Wait for cloud-init to finish
      shell: cloud-init status --wait
      register: cloudinit_result
      retries: 10
      delay: 10
      until: cloudinit_result.rc == 0

    - name: Ensure APT is ready
      apt:
        update_cache: yes
      retries: 10
      delay: 6 

    - name: Install GCC
      apt:
        name: gcc
        state: present

    - name: Copy hello.c to server
      copy:
        src: files/hello.c
        dest: /tmp/hello.c
        mode: '0644'

    - name: Compile hello.c
      command: gcc /tmp/hello.c -o /tmp/hello
      args:
        creates: /tmp/hello  # avoids recompiling if already exists

    - name: Run hello program and register output
      command: /tmp/hello
      register: hello_output
      changed_when: false  # running program doesn’t change system

    - name: Save output to file on server
      copy:
        content: "{{ hello_output.stdout }}"
        dest: /tmp/hello_output.txt
        mode: '0644'

    - name: Show output in playbook run
      debug:
        msg: "{{ hello_output.stdout }}"
EFO

	# Run Ansible 
	ansible-playbook -i "$INVENTORY_FILE" "$PLAY_BOOK_FILE"
done
