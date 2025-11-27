#!/bin/bash

# ===========================================================
#Create a virtual network
# Usage:
#   ./create_network.sh [network_name]
#
# If no network name is provided, it defaults to "vm-net".
# ===========================================================

# 1. Read network name from argument, or default
NET_NAME="${1:-vm-net}"

# Optional: print the chosen name
echo "Using network name: $NET_NAME"

# 2. If the network exists, stop and remove it
sudo virsh net-destroy "$NET_NAME" 2>/dev/null
sudo virsh net-undefine "$NET_NAME" 2>/dev/null

# 3. Create XML file
cat > "${NET_NAME}.xml" <<EOF
<network>
  <name>${NET_NAME}</name>
  <forward mode='nat'/>
  <bridge name='virbr10' stp='on' delay='0'/>
  <ip address='192.168.56.1' netmask='255.255.255.0'>
    <dhcp>
      <range start='192.168.56.100' end='192.168.56.200'/>
    </dhcp>
  </ip>
</network>
EOF

# 4. Define and start the network
sudo virsh net-define "${NET_NAME}.xml"
sudo virsh net-start "$NET_NAME"
rm "${NET_NAME}.xml"

echo "Network '$NET_NAME' created and started successfully."
