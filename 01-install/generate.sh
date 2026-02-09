#!/bin/bash
set -e

# CONFIGURATION
CILIUM_VERSION="1.19.0"
CLUSTER_NAME="garp-vader"
API_VIP="api.garp-vader.openinfra.lab"
OUTPUT_FILE="../cilium-cm.yaml"

echo "🔹 Generating Cilium $CILIUM_VERSION Manifests..."

# 1. Generate Raw YAML (Your Exact Command + Critical Bootstrap Fixes)
# Note: I added 'operator.hostNetwork' and 'tolerations' because 
# strictly speaking, OpenShift Bootstrap requires them to survive reboots.
helm template cilium cilium/cilium --version $CILIUM_VERSION \
   --namespace cilium \
   --set operator.replicas=1 \
   --set operator.hostNetwork=true \
   --set serviceAccounts.cilium.name=cilium \
   --set serviceAccounts.operator.name=cilium-operator \
   --set cni.binPath=/var/lib/cni/bin \
   --set cni.confPath=/var/run/multus/cni/net.d \
   --set ipam.mode=cluster-pool \
   --set ipam.operator.clusterPoolIPv4PodCIDRList='{10.128.0.0/14}' \
   --set ipam.operator.clusterPoolIPv4MaskSize=23 \
   --set kubeProxyReplacement=true \
   --set k8sServiceHost=$API_VIP \
   --set k8sServicePort=6443 \
   --set securityContext.privileged=true \
   --set bpf.masquerade=true \
   --set bgpControlPlane.enabled=true \
   --set operator.tolerations[0].key="node-role.kubernetes.io/bootstrap" \
   --set operator.tolerations[0].operator="Exists" \
   --set operator.tolerations[1].key="node-role.kubernetes.io/master" \
   --set operator.tolerations[1].operator="Exists" \
   > cilium-install-raw.yaml

# 2. Append the SCC RoleBinding (Critical for OpenShift)
cat <<END >> cilium-install-raw.yaml
---
apiVersion: rbac.authorization.k8s.io/v1
kind: ClusterRoleBinding
metadata:
  name: cilium-privileged
roleRef:
  apiGroup: rbac.authorization.k8s.io
  kind: ClusterRole
  name: system:openshift:scc:privileged
subjects:
- kind: ServiceAccount
  name: cilium
  namespace: cilium
- kind: ServiceAccount
  name: cilium-operator
  namespace: cilium
END

# 3. Wrap in ACM ConfigMap
echo "🔹 Wrapping in ACM ConfigMap..."
cat <<END > $OUTPUT_FILE
apiVersion: v1
kind: ConfigMap
metadata:
  name: cilium-manifests
  namespace: $CLUSTER_NAME
data:
  00-namespace.yaml: |
    apiVersion: v1
    kind: Namespace
    metadata:
      name: cilium
      labels:
        pod-security.kubernetes.io/enforce: "privileged"
        pod-security.kubernetes.io/audit: "privileged"
        pod-security.kubernetes.io/warn: "privileged"
        openshift.io/run-level: "0"
  01-install.yaml: |
END

# Indent and append
sed 's/^/    /' cilium-install-raw.yaml >> $OUTPUT_FILE
rm cilium-install-raw.yaml

echo "✅ Done! Apply this file to your Hub Cluster:"
echo "👉 $OUTPUT_FILE"
