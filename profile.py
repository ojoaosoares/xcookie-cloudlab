"""xCookie DSR benchmark: 4-node L2 DSR topology on CloudLab.

Topology (shared L2 LAN):
  [client]   (10.10.1.10)  ---benign--->  [edge] (10.10.1.2, VIP 10.10.1.100)
  [attacker] (10.10.1.11)  ---flood---->     |  (L2 DSR: MAC rewrite)
     ^                                       v
     +------- direct DSR return --------  [server] (10.10.1.3 + VIP on lo)

Roles:
  - client:   isolated benign traffic (wrk, curl)
  - attacker: isolated SYN flood generator (AF_XDP / sendmmsg / hping3)
  - edge:     xCookie XDP edge filter (HalfSipHash SYN cookies + L2 DSR forward)
  - server:   protected backend (Nginx + xCookie XDP/TC sk_storage / zero-write / reqsk)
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
pc.defineParameter("numClients", "Number of benign client nodes",
                   portal.ParameterType.INTEGER, 6,
                   longDescription="Number of benign client nodes (1 = original 4-node topology).")
pc.defineParameter("clientType", "Benign Client hardware type",
                   portal.ParameterType.NODETYPE, "",
                   longDescription="Hardware type for benign traffic generator (wrk).")
pc.defineParameter("attackerType", "Attacker hardware type",
                   portal.ParameterType.NODETYPE, "",
                   longDescription="Hardware type for SYN-flood generator (leave empty for any).")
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


iface_attacker = make_node("attacker", params.attackerType, "10.10.1.11", "attacker")
iface_edge     = make_node("edge",     params.edgeType,     "10.10.1.2",  "edge")
iface_server   = make_node("server",   params.serverType,   "10.10.1.3",  "server")

lan = request.LAN("dsr_lan")
if params.linkSpeed > 0:
    lan.bandwidth = int(params.linkSpeed)
lan.setNoBandwidthShaping()
lan.addInterface(make_node("client", params.clientType, "10.10.1.10", "client"))
for i in range(2, int(params.numClients) + 1):
    lan.addInterface(make_node("client%d" % i, params.clientType, "10.10.1.%d" % (10 + i), "client"))
lan.addInterface(iface_attacker)
lan.addInterface(iface_edge)
lan.addInterface(iface_server)
if params.sameSwitch:
    lan.setNoInterSwitchLinks()

pc.printRequestRSpec(request)
