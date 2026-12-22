# slipmesh

Building blocks for running a **Talos Linux Kubernetes cluster over an obfuscated WireGuard mesh**:
[AmneziaWG](https://github.com/amnezia-vpn/amneziawg-linux-kernel-module) tunnels between sites, OSPFv3 and
iBGP over them, all brought up by Talos system extensions before kubelet starts, so the mesh never depends on
the Kubernetes API it carries.

The whole network is one `slipmesh.yaml`. A node runs on one of three platforms, each with its own tool of the
same shape (`--in`, `--node`, `--check`, `--diff`) on the workstation:

- **Talos**: `slipmesh-talos` writes each node's machine-config patch, the daemons' configs inside it.
- **RouterOS**: `slipmesh-routeros` converges a MikroTik device over SSH.
- **OpenWrt**: `slipmesh-openwrt` writes the router's UCI sections and `/etc/bird.conf` over SSH.

Inside the cluster, operators route chosen destinations out through exit nodes and run road warrior pools.

## Repositories

**Talos node image.** Each repository builds and publishes on its own; the installer consumes the others'
released images by exact tag or digest:

| | |
| --- | --- |
| [talos-kernel](https://github.com/slipmesh/talos-kernel) | Talos kernel with `amneziawg.ko` built and signed in the same build, so `sig_enforce` stays on |
| [talos-extensions](https://github.com/slipmesh/talos-extensions) | Rust workspace behind the `ext-mesh`, `ext-router` and `ext-firewall` daemons, plus `slipmesh-talos`, the config generator |
| [talos-installer](https://github.com/slipmesh/talos-installer) | Builds the system extensions around those daemons, with static BIRD and `nft`, and bakes them with the kernel into a bootable installer |

**Other platforms:**

| | |
| --- | --- |
| [routeros](https://github.com/slipmesh/routeros) | `slipmesh-routeros`, which converges a MikroTik device into the mesh over SSH |
| [openwrt](https://github.com/slipmesh/openwrt) | AmneziaWG packages for OpenWrt (kernel module, tools, LuCI) in a signed `apk` repository, and `slipmesh-openwrt` |

**In the cluster:**

| | |
| --- | --- |
| [egress](https://github.com/slipmesh/egress) | Resolves each `Egress` list and routes its prefixes out through the exit nodes it names |
| [roadwarriors](https://github.com/slipmesh/roadwarriors) | Runs each `RoadwarriorPool` as an AmneziaWG interface on the nodes it names, with its clients' ACL groups |
| [cni-config](https://github.com/slipmesh/cni-config) | Minimal CNI: writes a `bridge`/`host-local` conflist for the node's own podCIDR |

**Shared:**

| | |
| --- | --- |
| [sliplib](https://github.com/slipmesh/sliplib) | Rust crates every component above builds on, and `slipmesh`, the command-line tool for `slipmesh.yaml` itself |
| [netlink-packet-amneziawg](https://github.com/slipmesh/netlink-packet-amneziawg) | Rust crate for the AmneziaWG generic netlink family, built on `netlink-packet-wireguard` |

Each repository's README covers how to build, configure and deploy it.

## License

MIT or Apache-2.0 at your option, except `netlink-packet-amneziawg` (MIT, as `netlink-packet-wireguard`). The
images `talos-installer` builds and the packages `openwrt` builds also carry third-party software, such as BIRD
and the kernel module, each under its own license.
