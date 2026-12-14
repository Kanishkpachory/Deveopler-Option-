
#!/bin/bash

# Check system requirements

echo "Operating system"
grep 'PRETTY_NAME=' /etc/os-release
uname -r


echo "CPU and memory"
nproc
free -h


echo "Disk space"
df -h /



echo "K3s"
if command -v k3s >/dev/null 2>&1; then
    k3s --version
    sudo k3s check-config
    sudo k3s kubectl get nodes -o wide

else
    echo "K3s is not installed"
fi


echo "KVM"
if [ -c /dev/kvm ]; then
    ls -l /dev/kvm
else
    echo "KVM device not available"
fi

echo "Kata Containers"
if [ -x /opt/kata/bin/kata-runtime ]; then
    /opt/kata/bin/kata-runtime --version
    sudo /opt/kata/bin/kata-runtime check --no-network-checks
else
    echo "Kata runtime not found"
fi


echo "System check completed."

