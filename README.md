# OpenShift Bare Metal + Cilium 1.19 (BGPv2)

This repo contains the **exact** configuration used to bootstrap the `garp-vader` cluster with Cilium CNI.

## 📂 Structure
* **`01-install/`**: Contains the script to generate the ACM Manifest.
* **`02-bgp/`**: Contains the BGPv2 Control Plane configuration.

## 🚀 How to Re-generate
1. Run the generator:
   ```bash
   cd 01-install
   ./generate.sh

   ```

   
2. This creates `cilium-cm.yaml` in the root.
3. Apply this to your **Hub Cluster**.

## 📡 How to Configure BGP

Once the cluster is up:

1. Label your nodes:
```bash
oc label nodes --all rack=rack0

```


2. Enable BGP in the ConfigMap (if disabled):
```bash
oc patch cm cilium-config -n cilium --type=merge -p '{"data":{"bgp-control-plane-enabled":"true"}}'
oc delete pod -n cilium -l k8s-app=cilium

```


3. Apply the BGP manifests:
```bash
oc apply -f 02-bgp/

```



