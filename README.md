# xcookie-cloudlab

CloudLab profile for evaluating **xCookie** in a 4-node L2 DSR topology (`client`, `attacker`, `edge`, `server`).

## Topology

```text
  [client]   (10.10.1.10) ---benign--->  [edge] (10.10.1.2, VIP 10.10.1.100)
  [attacker] (10.10.1.11) ---flood---->     |  (L2 DSR: MAC rewrite)
     ^                                      v
     +------ direct DSR return --------  [server] (10.10.1.3 + VIP on lo)
```

## Quick Start

1. Instantiate this profile on CloudLab and wait until `/local/setup-state/done` exists on all 4 nodes.
2. Clone and build `xCookie` on `edge` and `server` (`make`; for `zero-write`, also `make -C kmod && sudo insmod kmod/xcookie_isn.ko`).
3. On `server`:
   ```bash
   sudo ./bin/xcookie backend <IFACE>               # translate (sk_storage)
   # or: sudo ./bin/xcookie backend <IFACE> --zero-write
   ```
4. On `edge`:
   ```bash
   sudo ./bin/xcookie edge <IFACE> 10.10.1.100 10.10.1.3 <SERVER_MAC>
   ```
5. On `client` and `attacker`, route VIP `10.10.1.100` to `<EDGE_MAC>` (or `<SERVER_MAC>` for unprotected baseline):
   ```bash
   sudo ip neigh replace 10.10.1.100 lladdr <EDGE_MAC> dev <IFACE>
   ```
   Run benign load on `client` (`wrk`) and SYN flood on `attacker` (`hping3` / `AF_XDP` / `sendmmsg`) without cross-node interference.
