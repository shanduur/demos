# PRE-DEMO, run silently to build and push images to the local registry
make installer-base IMAGE_REGISTRY=127.0.0.1:5005 PUSH=true
make imager talos IMAGE_REGISTRY=127.0.0.1:5005 PUSH=true
make installer uki-certs IMAGE_REGISTRY=127.0.0.1:5005
make initramfs kernel talosctl IMAGE_REGISTRY=127.0.0.1:5005

export TALOSCTL=_out/talosctl-linux-amd64
export TALOS_VERSION=$(${TALOSCTL} version --client --short | awk '{v=$2} END {print v}')

# PRE-DEMO, this takes time and should be done before the demo starts, and printed only during the demo to show what was done (p statement)

echo "docker.io/library/nginx:1.29.7" | tee images.txt
${TALOSCTL} image k8s-bundle | tee -a images.txt
${TALOSCTL} image talos-bundle --overlays=false --extensions=false \
    ${TALOSCTL} images integration --installer-tag=${TALOS_VERSION} --registry-and-user=127.0.0.1:5005 \
    | tee -a images.txt

# DURING DEMO (pe statement)

# this will generate `image-cache-patch.yaml` that needs to be printed as well during the patches showcase
${TALOSCTL} image cache-cert-gen \
    --advertised-address 127.0.0.1,172.20.0.1,100.73.199.97
    --advertised-name localhost,builder,builder.tail4d421.ts.net

sudo --preserve-env=HOME ${TALOSCTL} cluster create dev \
    --provisioner=qemu \
    --with-cluster-discovery=false \
    --airgapped \
    --cidr=172.20.0.0/24 \
    --install-image=172.20.0.1:12000/siderolabs/installer:${TALOS_VERSION} \
    --controlplanes 3 \
    --workers 2 \
    --with-bootloader=false \
    --disk-preallocate=false \
    --with-cluster-discovery=false \
    --config-patch='hack/test/patches/airgapped-timesync.yaml' \
    --config-patch='image-cache-patch.yaml' \
    --image-cache-path=cache \
    --image-cache-tls-cert-file=tls.crt \
    --image-cache-tls-key-file=tls.key \
    --image-cache-port=12000 \
    --registry-mirror=docker.io=https://172.20.0.1:12000 \
    --registry-mirror=registry.k8s.io=https://172.20.0.1:12000 \
    --registry-mirror=gcr.io=https://172.20.0.1:12000 \
    --registry-mirror=ghcr.io=https://172.20.0.1:12000 \
    --registry-mirror=127.0.0.1:5005=https://172.20.0.1:12000

export KUBECONFIG_DIR=$(mktemp -d)

# cleanup
trap "sudo rm -rf ${KUBECONFIG_DIR}" EXIT

sudo --preserve-env=HOME ${TALOSCTL} kubeconfig ${KUBECONFIG_DIR}/config --nodes=172.20.0.2 -f && sudo chmod 644 ${KUBECONFIG_DIR}/config

kubectl --kubeconfig=${KUBECONFIG_DIR}/config get nodes -o wide

kubectl --kubeconfig=${KUBECONFIG_DIR}/config apply -f nginx.yaml

kubectl --kubeconfig=${KUBECONFIG_DIR}/config get pods -o wide

kubectl --kubeconfig=${KUBECONFIG_DIR}/config port-forward -n default nginx 8080:80
