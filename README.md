# xcookie-cloudlab

CloudLab profile for evaluating **xCookie** in a 3-node L2 DSR topology (`client`, `edge`, `server`).

## Topology

```text
  [client] (10.10.1.10)  ---SYN/ACK--->  [edge] (10.10.1.2, VIP 10.10.1.100)
     ^                                      |  (L2 DSR: MAC rewrite)
     |                                      v
     +------ direct DSR return --------  [server] (10.10.1.3 + VIP on lo)
```

## Quick Start

1. Instantiate this profile on CloudLab and wait until `/local/setup-state/done` exists on all 3 nodes.
2. Clone and build `xCookie` on `edge` and `server` (`make`).
3. On `server`:
   ```bash
   sudo ./bin/xcookie backend <IFACE>
   ```
4. On `edge`:
   ```bash
   sudo ./bin/xcookie edge <IFACE> 10.10.1.100 10.10.1.3 <SERVER_MAC>
   ```
5. On `client`, route VIP `10.10.1.100` to `<EDGE_MAC>` and test benign traffic + SYN flood:
   ```bash
   sudo ip neigh replace 10.10.1.100 lladdr <EDGE_MAC> dev <IFACE>
   curl http://10.10.1.100/
   sudo hping3 -S -p 80 --rand-source --flood 10.10.1.100
   ```
