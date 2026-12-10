"""xCookie DSR benchmark: 3-node L2 DSR topology on CloudLab.

Topology (shared L2 LAN):
  [client]  (10.10.1.10)  ---SYN/ACK--->  [edge] (10.10.1.2, VIP 10.10.1.100)
     ^                                        |  (L2 DSR: MAC rewrite)
     |                                        v
     +------- direct DSR return --------  [server] (10.10.1.3 + VIP on lo)

Roles:
  - client: benign traffic (wrk, wrk2, curl) + SYN flood generator (hping3)
  - edge:   xCookie XDP edge filter (HalfSipHash SYN cookies + L2 DSR forward)
  - server: protected backend (Nginx + xCookie XDP/TC sk_storage)
"""

import geni.portal as portal
import geni.rspec.pg as pg
import geni.rspec.emulab as emulab  # noqa: F401

pc = portal.Context()

pc.defineParameter("edgeType", "Edge Filter hardware type",
                   portal.ParameterType.NODETYPE, "",
                   longDescription="Hardware type for xCookie Edge Filter (leave empty for any available).")
pc.defineParameter("serverType", "Backend Server hardware type",
                   portal.ParameterType.NODETYPE, "",
                   longDescription="Hardware type for protected backend server.")
pc.defineParameter("clientType", "Client / Attacker hardware type",
                   portal.ParameterType.NODETYPE, "",
                   longDescription="Hardware type for load and SYN-flood generator.")
pc.defineParameter("linkSpeed", "Link speed (Kbps)",
                   portal.ParameterType.INTEGER, 0,
                   longDescription="0 = auto/unconstrained line rate; e.g. 100000000 for 100G.")
pc.defineParameter("sameSwitch", "Keep all nodes on one switch",
                   portal.ParameterType.BOOLEAN, False,
                   longDescription="Minimizes L2 hop latency; uncheck if cluster lacks free nodes.")
pc.defineParameter("image", "Disk image",
                   portal.ParameterType.IMAGE,
                   "urn:publicid:IDN+emulab.net+image+emulab-ops//UBUNTU24-64-STD",
                   advanced=True)

params = pc.bindParameters()
request = pc.makeRequestRSpec()


def make_node(name, hw_type, ip, role):
    node = request.RawPC(name)
    if hw_type and hw_type.strip():
        node.hardware_type = hw_type.strip()
    node.disk_image = params.image
    iface = node.addInterface("if0")
    iface.addAddress(pg.IPv4Address(ip, "255.255.255.0"))
    node.addService(pg.Execute(
        shell="bash",
        command="sudo nohup bash /local/repository/setup/node-setup.sh %s "
                ">/dev/null 2>&1 &" % role))
    return iface


iface_client = make_node("client", params.clientType, "10.10.1.10", "client")
iface_edge   = make_node("edge",   params.edgeType,   "10.10.1.2",  "edge")
iface_server = make_node("server", params.serverType, "10.10.1.3",  "server")

lan = request.LAN("dsr_lan")
if params.linkSpeed > 0:
    lan.bandwidth = int(params.linkSpeed)
lan.setNoBandwidthShaping()
lan.addInterface(iface_client)
lan.addInterface(iface_edge)
lan.addInterface(iface_server)
if params.sameSwitch:
    lan.setNoInterSwitchLinks()

pc.printRequestRSpec(request)
