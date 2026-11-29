"""Debug dell'orologio dal PC, passando dall'iPhone (come orologio_installa.py).

Uso:  USBMUXD_SOCKET_ADDRESS=host:porta WATCH_UDID=... python orologio_debug.py info
      ...                                                python orologio_debug.py registro [secondi] [filtro]
      ...                                                python orologio_debug.py foto <file.png>
CONNESSIONE_IPHONE=Network per il Wi-Fi (attraverso usbmux_wifi.py), altrimenti col cavo.
"""
import asyncio
import os
import sys
import time

from pymobiledevice3.lockdown import create_using_usbmux
from pymobiledevice3.service_connection import ServiceConnection
from pymobiledevice3.services.companion import CompanionProxyService

ADDR = os.environ["USBMUXD_SOCKET_ADDRESS"]
WATCH = os.environ["WATCH_UDID"]


def log(*a):
    print(*a, flush=True)


async def collega():
    iphone = await create_using_usbmux(usbmux_address=ADDR, connection_type=os.environ.get("CONNESSIONE_IPHONE") or "USB")
    comp = CompanionProxyService(iphone)
    keep = []

    async def fwd(remote_port: int) -> int:
        svc = await iphone.start_lockdown_service(comp.service_name)
        r = await svc.send_recv_plist({"Command": "StartForwardingServicePort", "GizmoRemotePortNumber": remote_port,
                                       "IsServiceLowPriority": False, "PreferWifi": False})
        keep.append(svc)   # i canali vanno tenuti aperti, altrimenti l'iPhone smette di inoltrare
        porta = r.get("CompanionProxyServicePort")
        if not porta:
            raise RuntimeError(f"L'iPhone non raggiunge l'orologio ({r}): sbloccalo, tienilo al polso e riprova.")
        return porta

    port = await fwd(62078)  # lockdown dell'orologio
    watch = await create_using_usbmux(serial=iphone.udid, identifier=WATCH, port=port, usbmux_address=ADDR,
                                      autopair=True, pair_timeout=60)

    async def via_iphone(p: int):
        local = await fwd(p)
        return await ServiceConnection.create_using_usbmux(iphone.udid, local, usbmux_address=ADDR)

    watch.create_service_connection = via_iphone
    watch._tieni = keep
    watch._iphone = iphone
    return watch


async def main():
    sys.argv = [a for a in sys.argv if a]   # debug.ps1 passa sempre tutti gli argomenti, anche vuoti
    azione = sys.argv[1] if len(sys.argv) > 1 else "info"
    watch = await collega()
    if azione == "info":
        v = await watch.get_value()
        for k in ("DeviceName", "ProductType", "ProductVersion"):
            log(" ", k, "=", v.get(k))
        log("  Modalità sviluppatore:", await watch.get_value("com.apple.security.mac.amfi", "DeveloperModeStatus"))
    elif azione == "registro":
        from pymobiledevice3.services.syslog import SyslogService
        secondi = float(sys.argv[2]) if len(sys.argv) > 2 else 20
        filtro = sys.argv[3].lower() if len(sys.argv) > 3 else ""
        fine = time.time() + secondi
        n = 0

        async def leggi():
            nonlocal n
            async for riga in SyslogService(watch).watch():
                if isinstance(riga, bytes):
                    riga = riga.decode("utf-8", "replace")
                if not filtro or filtro in riga.lower():
                    log(riga)
                    n += 1
        try:
            await asyncio.wait_for(leggi(), timeout=max(1, fine - time.time()))
        except asyncio.TimeoutError:
            pass
        log(f"--- {n} righe in {secondi:.0f} s")
    elif azione == "foto":
        # lo screenshot diretto (com.apple.mobile.screenshotr) su watchOS 27 vuole l'immagine sviluppatore, che si monta
        # solo con un tunnel RSD verso l'orologio, e passando dall'iPhone non si apre (provato il 29/11/2026: InvalidService).
        # Quindi: l'utente fa lo screenshot sull'orologio (tasto laterale + corona), finisce nelle Foto dell'iPhone e
        # da lì lo prendo con AFC
        from pymobiledevice3.services.afc import AfcService
        out = sys.argv[2]
        attesa = float(sys.argv[3]) if len(sys.argv) > 3 else 60
        afc = AfcService(watch._iphone)

        async def png():
            res = set()
            for d in await afc.listdir("/DCIM"):
                if d.endswith(("APPLE", "IMPRT")):   # gli screenshot dell'orologio arrivano in …IMPRT
                    res.update(f"/DCIM/{d}/{f}" for f in await afc.listdir(f"/DCIM/{d}") if f.upper().endswith(".PNG"))
            return res

        prima = await png()
        log(f"Fai lo screenshot sull'orologio: tasto laterale + corona insieme (aspetto {attesa:.0f} s)…")
        fine = time.time() + attesa
        while time.time() < fine:
            nuovi = await png() - prima
            if nuovi:
                await asyncio.sleep(1.5)   # il file appena arrivato può essere ancora in scrittura
                f = max(nuovi)
                dati = await afc.get_file_contents(f)
                with open(out, "wb") as fh:
                    fh.write(dati)
                log(f"screenshot dell'orologio: {out} ({len(dati)} byte)")
                return
            await asyncio.sleep(2)
        raise RuntimeError("Nessuno screenshot nuovo nelle Foto dell'iPhone (serve «Abilita screenshot» nell'app Watch).")
    else:
        log(__doc__)
        sys.exit(2)


if __name__ == "__main__":
    try:
        asyncio.run(main())
    except Exception as e:  # noqa: BLE001
        log("ERRORE:", repr(e))
        sys.exit(1)
