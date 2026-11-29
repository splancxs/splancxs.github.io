#!/usr/bin/env python3
"""Un piccolo «servizio Apple» (protocollo usbmux) che mostra a xtool e a pymobiledevice3 l'iPhone in Wi-Fi.

Il servizio Apple di Windows non vede l'iPhone in rete (stesso sistema del progetto Schermo per l'iPad). Questo programma, avviato da installa.sh dentro WSL,
risponde al posto suo: presenta l'iPad come dispositivo «Network» e inoltra le connessioni via TCP all'iPad.
  usbmux_wifi.py <ip-iphone> <udid> <porta-locale> <record-abbinamento.plist> <SystemConfiguration.plist>
In più tiene vivo il heartbeat, senza il quale in Wi-Fi il telefono chiude subito i servizi (AFC, installazione).
"""
import plistlib, socket, struct, sys, threading

IP, UDID, PORTA, RECORD, SISTEMA = sys.argv[1], sys.argv[2], int(sys.argv[3]), sys.argv[4], sys.argv[5]
ID = 1
DEBUG = bool(__import__("os").environ.get("USBMUX_DEBUG"))
with open(RECORD, "rb") as f:
    DATI_RECORD = f.read()
with open(SISTEMA, "rb") as f:
    BUID = plistlib.load(f)["SystemBUID"]

# sockaddr di Linux (famiglia su 2 byte, porta, indirizzo): libimobiledevice (anche quella dentro xtool)
# lo legge così e poi si collega da sola all'iPad; da qui passano solo lista, record di abbinamento e Connect.
# L'indirizzo può essere IPv4 o IPv6 locale con interfaccia (fe80::…%eth0, quello che dà Bonjour).
if ":" in IP:
    _ind, _, _if = IP.partition("%")
    INDIRIZZO = struct.pack("<HHI", socket.AF_INET6, 0, 0) + socket.inet_pton(socket.AF_INET6, _ind) + \
        struct.pack("<I", socket.if_nametoindex(_if) if _if else 0)
else:
    INDIRIZZO = struct.pack("<H", socket.AF_INET) + bytes(2) + socket.inet_aton(IP) + bytes(8)
PROPRIETA = {"ConnectionType": "Network", "DeviceID": ID, "SerialNumber": UDID, "NetworkAddress": INDIRIZZO,
             "EscapedFullServiceName": f"{UDID}._apple-mobdev2._tcp.local.", "InterfaceIndex": 0}


def leggi(s, n):
    b = b""
    while len(b) < n:
        p = s.recv(n - len(b))
        if not p:
            raise EOFError
        b += p
    return b


def invia(s, tag, msg):
    b = plistlib.dumps(msg)
    s.sendall(struct.pack("<IIII", 16 + len(b), 1, 8, tag) + b)


def travasa(a, b):
    try:
        while True:
            d = a.recv(65536)
            if not d:
                break
            b.sendall(d)
    except OSError:
        pass
    for s in (a, b):
        try:
            s.shutdown(socket.SHUT_RDWR)
        except OSError:
            pass


def cliente(s):
    try:
        while True:
            lung, _, _, tag = struct.unpack("<IIII", leggi(s, 16))
            msg = plistlib.loads(leggi(s, lung - 16))
            tipo = msg.get("MessageType")
            if DEBUG:
                print("<-", {k: v for k, v in msg.items() if k != "PairRecordData"}, file=sys.stderr, flush=True)
            if tipo == "ListDevices":
                invia(s, tag, {"DeviceList": [{"MessageType": "Attached", "DeviceID": ID, "Properties": PROPRIETA}]})
            elif tipo == "Listen":
                invia(s, tag, {"MessageType": "Result", "Number": 0})
                invia(s, 0, {"MessageType": "Attached", "DeviceID": ID, "Properties": PROPRIETA})
            elif tipo == "ReadPairRecord":
                if msg.get("PairRecordID") == UDID:
                    invia(s, tag, {"PairRecordData": DATI_RECORD})
                else:
                    invia(s, tag, {"MessageType": "Result", "Number": 2})
            elif tipo == "ReadBUID":
                invia(s, tag, {"BUID": BUID})
            elif tipo in ("SavePairRecord", "DeletePairRecord"):
                invia(s, tag, {"MessageType": "Result", "Number": 0})
            elif tipo == "Connect":
                porta = socket.ntohs(msg["PortNumber"])
                try:
                    d = socket.create_connection((IP, porta), timeout=8)
                    d.settimeout(None)
                except OSError:
                    invia(s, tag, {"MessageType": "Result", "Number": 3})
                    continue
                invia(s, tag, {"MessageType": "Result", "Number": 0})
                threading.Thread(target=travasa, args=(d, s), daemon=True).start()
                travasa(s, d)
                return
            else:
                invia(s, tag, {"MessageType": "Result", "Number": 1})
    except (EOFError, OSError):
        pass
    finally:
        s.close()


srv = socket.socket()
srv.setsockopt(socket.SOL_SOCKET, socket.SO_REUSEADDR, 1)
srv.bind(("127.0.0.1", PORTA))
srv.listen()


def heartbeat():
    """In Wi-Fi l'iPad chiude i servizi (AFC, installazione) se nessuno tiene vivo il heartbeat:
    lui manda «Marco» ogni pochi secondi e vuole «Polo». Il servizio Apple lo fa da sé, xtool su Linux no.
    Uso la libimobiledevice di sistema, che passa da questo stesso proxy."""
    import ctypes, ctypes.util, os, time
    os.environ["USBMUXD_SOCKET_ADDRESS"] = f"127.0.0.1:{PORTA}"
    I = ctypes.CDLL("libimobiledevice-1.0.so.6")
    P = ctypes.CDLL(ctypes.util.find_library("plist-2.0") or "libplist-2.0.so.4")
    v = ctypes.c_void_p
    P.plist_new_dict.restype = v
    P.plist_new_string.restype = v
    P.plist_new_string.argtypes = [ctypes.c_char_p]
    P.plist_dict_set_item.argtypes = [v, ctypes.c_char_p, v]
    P.plist_free.argtypes = [v]
    I.heartbeat_receive_with_timeout.argtypes = [v, ctypes.POINTER(v), ctypes.c_uint32]
    I.heartbeat_send.argtypes = [v, v]
    I.heartbeat_client_free.argtypes = [v]
    I.idevice_free.argtypes = [v]
    while True:
        dev, hb = v(), v()
        if I.idevice_new_with_options(ctypes.byref(dev), UDID.encode(), 4) == 0 and \
                I.heartbeat_client_start_service(dev, ctypes.byref(hb), b"recomp") == 0:
            if DEBUG:
                print("heartbeat attivo", file=sys.stderr, flush=True)
            while True:
                p = v()
                if I.heartbeat_receive_with_timeout(hb, ctypes.byref(p), 15000) != 0:
                    break
                P.plist_free(p)
                d = P.plist_new_dict()
                P.plist_dict_set_item(d, b"Command", P.plist_new_string(b"Polo"))
                esito = I.heartbeat_send(hb, d)
                P.plist_free(d)
                if esito != 0:
                    break
            I.heartbeat_client_free(hb)
        if dev:
            I.idevice_free(dev)
        time.sleep(2)


threading.Thread(target=heartbeat, daemon=True).start()
print(f"usbmux Wi-Fi pronto su 127.0.0.1:{PORTA} -> iPhone {IP}", flush=True)
while True:
    c, _ = srv.accept()
    threading.Thread(target=cliente, args=(c,), daemon=True).start()
