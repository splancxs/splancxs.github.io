"""Foglio da frigo di Recomp: una pagina A4 orizzontale con la settimana, i piatti scambiabili e gli scambi dei cibi.
Dati: piano.json dell'app e scambi.json (calcolati dal codice dell'app, Piano.scambi). Uso: frigo.py <piano.json> <scambi.json> <uscita.pdf>
"""
import json
import sys
from reportlab.lib.pagesizes import A4, landscape
from reportlab.pdfbase import pdfmetrics
from reportlab.pdfbase.ttfonts import TTFont
from reportlab.pdfgen import canvas
from reportlab.lib.colors import HexColor, white

pdfmetrics.registerFont(TTFont("R", r"C:\Windows\Fonts\calibri.ttf"))
pdfmetrics.registerFont(TTFont("B", r"C:\Windows\Fonts\calibrib.ttf"))
pdfmetrics.registerFont(TTFont("L", r"C:\Windows\Fonts\calibril.ttf"))

P = json.load(open(sys.argv[1], encoding="utf-8"))
_S = json.load(open(sys.argv[2], encoding="utf-8"))
S, MATRICI = _S["gruppi"], _S["matrici"]
F = P["foods"]

# colori: grafite e argento come l'app; il verde oliva solo per i numeri «meglio», ambra per gli avvisi
GRAFITE = HexColor("#1c1d20")
TESTO = HexColor("#1c1d20")
TENUE = HexColor("#6b6e75")
LINEA = HexColor("#d4d6da")
FONDO2 = HexColor("#f1f2f4")
ARGENTO = HexColor("#d9dbda")
OLIVA = HexColor("#4d6b00")
ROSSO = HexColor("#a3361f")

CORTI = {
    "pane_bauletto": "Pan bauletto", "tacchino_fette": "Tacchino a fette", "pollo_fette": "Pollo a fette",
    "formaggio_light": "Formaggio light", "cotto": "Cotto", "crudo": "Crudo", "bresaola": "Bresaola",
    "pasta": "Pasta", "pasta_int": "Pasta integrale", "riso": "Riso", "wrap": "Piadina", "passata": "Passata",
    "parmigiano": "Grana", "pollo": "Pollo", "tacchino": "Fesa di tacchino", "tonno": "Tonno al naturale",
    "olio": "Olio", "verdura": "Verdura", "frutta": "Frutta", "pesto": "Pesto", "mozz_light": "Mozzarella light",
    "hamburger": "Hamb. manzo", "hamburger_pollo": "Hamb. pollo", "pane_comune": "Pane", "pane_int": "Pane integrale",
    "ketchup": "Ketchup", "patate": "Patate", "patate_lw": "Lamb Weston", "cordon_bleu": "Cordon bleu",
    "fiocchi_latte": "Fiocchi di latte", "merluzzo": "Merluzzo", "orata": "Orata", "sgombro": "Sgombro",
    "yogurt": "Yogurt greco 0%", "avena": "Avena", "miele": "Miele", "banana": "Banana", "latte": "Latte p.s.",
    "cereali": "Cereali", "crackers": "Crackers int.", "biraghini": "Biraghini", "budino": "Budino proteico",
}


def nome(f):
    return CORTI.get(f, F[f]["n"].split(" (")[0])


def r1(x):
    return round(x * 10) / 10


def tot(lines):
    k = sum(round(F[l["f"]]["k"] * l["g"] / 100) for l in lines)
    p = sum(F[l["f"]]["p"] * l["g"] / 100 for l in lines)
    c = sum(F[l["f"]]["c"] * l["g"] / 100 for l in lines)
    g = sum(F[l["f"]]["f"] * l["g"] / 100 for l in lines)
    return k, p, c, g


def ricetta(code):
    n = P["recipes"][code]["name"]
    return n.split(" (")[0]


def g_txt(f, g):
    g = round(g)
    return f"{g} ml" if f in ("latte",) else f"{g} g"


W, H = landscape(A4)
M = 16
c = canvas.Canvas(sys.argv[3], pagesize=(W, H))
c.setTitle("Recomp · foglio da frigo")
c.setAuthor("Recomp")


def testo(x, y, s, font="R", size=6.5, col=TESTO):
    c.setFont(font, size)
    c.setFillColor(col)
    c.drawString(x, y, s)


def destra(x, y, s, font="R", size=6.5, col=TESTO):
    c.setFont(font, size)
    c.setFillColor(col)
    c.drawRightString(x, y, s)


def spezza(s, font, size, larghezza):
    """divide il testo in righe che stanno nella larghezza"""
    parole, righe, cur = s.split(" "), [], ""
    for p in parole:
        prova = (cur + " " + p).strip()
        if pdfmetrics.stringWidth(prova, font, size) <= larghezza:
            cur = prova
        else:
            if cur:
                righe.append(cur)
            cur = p
    if cur:
        righe.append(cur)
    return righe


def segno(v, dec=0):
    v = round(v, dec)
    if abs(v) < (0.5 if dec == 0 else 0.05):
        return "="
    s = f"{abs(v):.{dec}f}".replace(".", ",")
    return ("+" if v > 0 else "−") + s


# ── testata ──────────────────────────────────────────────────────────────────────────────────────────
y = H - M
c.setFillColor(GRAFITE)
c.rect(M, y - 22, W - 2 * M, 22, fill=1, stroke=0)
testo(M + 8, y - 15.5, "RECOMP · LA SETTIMANA DA FRIGO", "B", 12.5, white)
on, off = P["daytypes"]["ON"]["target"], P["daytypes"]["OFF_S"]["target"]
destra(W - M - 8, y - 15, f"ON {on[0]} kcal · P {on[1]} · C {on[2]} · G {on[3]}     OFF {off[0]} kcal · P {off[1]} · C {off[2]} · G {off[3]}"
       f"     pesa a crudo     dieta {P['version'].split('piano ')[-1]}", "R", 8, ARGENTO)
y -= 28

# ── la settimana ─────────────────────────────────────────────────────────────────────────────────────
GIORNI = {"lun": "LUNEDÌ", "mar": "MARTEDÌ", "mer": "MERCOLEDÌ", "gio": "GIOVEDÌ", "ven": "VENERDÌ", "sab": "SABATO", "dom": "DOMENICA"}
TIPO = {"ON": "ON · palestra", "OFF_S": "OFF · scuola", "OFF_W": "OFF · weekend", "FREE": "OFF · libero"}
colw = (W - 2 * M - 6 * 4) / 7
top = y
altezza_max = 0
for i, d in enumerate(P["week"]):
    x = M + i * (colw + 4)
    dt = P["daytypes"][d["type"]]
    yy = top
    c.setFillColor(ARGENTO)
    c.rect(x, yy - 15, colw, 15, fill=1, stroke=0)
    testo(x + 4, yy - 10.5, GIORNI[d["d"]], "B", 8.5, GRAFITE)
    destra(x + colw - 4, yy - 10.5, f"{TIPO[d['type']]} · {dt['target'][0]}", "R", 6.8, GRAFITE)
    yy -= 19
    tk = tp = tc = tg = 0
    for slot, code in zip(dt["slots"], d["pick"]):
        if slot["slot"] == "free" or code is None:
            testo(x + 2, yy - 6, slot["time"], "B", 6.6, TENUE)
            testo(x + 22, yy - 6, "Pasto libero fuori", "B", 6.8)
            testo(x + 22, yy - 13.5, "primo o secondo + contorno, o pizza", "R", 6.2, TENUE)
            destra(x + colw - 2, yy - 6, "~700", "B", 6.6, TENUE)
            yy -= 19
            tk += 700
            continue
        lines = P["variants"][slot["slot"]][code]
        k, p, cc, g = tot(lines)
        tk += k
        tp += p
        tc += cc
        tg += g
        testo(x + 2, yy - 6, slot["time"], "B", 6.6, TENUE)
        nomeR = spezza(ricetta(code), "B", 6.8, colw - 50)
        for j, r in enumerate(nomeR):
            testo(x + 22, yy - 6 - j * 7.6, r, "B", 6.8)
        destra(x + colw - 2, yy - 6, f"{k}", "B", 6.6)
        destra(x + colw - 2, yy - 13, f"P {round(p)}", "R", 5.8, TENUE)
        yy -= 6 + max(len(nomeR) * 7.6, 12.5)
        ingr = " · ".join(f"{nome(l['f'])} {g_txt(l['f'], l['g'])}" for l in lines)
        for r in spezza(ingr, "R", 6.1, colw - 24):
            testo(x + 22, yy - 0.5, r, "R", 6.1, TENUE)
            yy -= 6.7
        yy -= 3
    c.setStrokeColor(LINEA)
    c.setLineWidth(0.5)
    c.line(x, yy, x + colw, yy)
    testo(x + 2, yy - 8, "Totale", "B", 6.6, TENUE)
    destra(x + colw - 2, yy - 8, f"{tk} kcal · P {round(tp)} · C {round(tc)} · G {round(tg)}", "B", 6.6)
    altezza_max = max(altezza_max, top - (yy - 11))
y = top - altezza_max - 6

# ── i piatti scambiabili ────────────────────────────────────────────────────────────────────────────
giorni_di = {}
for d in P["week"]:
    for code in d["pick"]:
        if code:
            giorni_di.setdefault(code, []).append(d["d"][:3].capitalize())


def titolo(x, y, w, s, sotto=""):
    c.setFillColor(GRAFITE)
    c.rect(x, y - 12, w, 12, fill=1, stroke=0)
    testo(x + 4, y - 8.6, s, "B", 7.6, white)
    if sotto:
        destra(x + w - 4, y - 8.6, sotto, "R", 6.2, ARGENTO)
    return y - 12


def tabella_piatti(x, y, w, slot_on, slot_off, nome_t, sotto_t=""):
    """piatto · giorni · ON kcal P C G · OFF kcal P C G (Δ sulla media della fascia)"""
    y = titolo(x, y, w, nome_t, sotto_t)
    codici = list(P["variants"][slot_on].keys())
    t_on = {cd: tot(P["variants"][slot_on][cd]) for cd in codici}
    t_off = {cd: tot(P["variants"][slot_off][cd]) for cd in codici} if slot_off else {}
    media_on = sum(v[0] for v in t_on.values()) / len(t_on)
    media_off = sum(v[0] for v in t_off.values()) / len(t_off) if t_off else 0
    # colonne: nome · ON (kcal Δ P C G) · OFF (kcal Δ P C G)
    blocco = 92
    c_nome = x + 3
    c_off = x + w - blocco
    c_on = c_off - blocco
    pos = (24, 42, 58, 75, 90)   # bordo destro di kcal, Δ, P, C, G dentro il blocco
    yy = y - 8.2
    testo(c_nome, yy, "Piatto (in verde i giorni del piano)", "B", 6, TENUE)
    for cx, lab in ((c_on, "ON"), (c_off, "OFF")):
        if lab == "OFF" and not slot_off:
            continue
        c.setFillColor(TENUE)
        testo(cx + 3, yy, lab, "B", 6, TENUE)
        for px, h in zip(pos, ("kcal", "Δ", "P", "C", "G")):
            destra(cx + px, yy, h, "R", 5.8, TENUE)
    yy -= 2.5
    fine_tab = yy - 8 * len(codici)
    if slot_off:
        c.setStrokeColor(LINEA); c.setLineWidth(0.6)
        c.line(c_off - 1, yy + 9, c_off - 1, fine_tab)
        c.line(c_on - 1, yy + 9, c_on - 1, fine_tab)
    for n, cd in enumerate(sorted(codici, key=lambda cd: t_on[cd][0])):
        if n % 2 == 0:
            c.setFillColor(FONDO2)
            c.rect(x, yy - 8, w, 8, fill=1, stroke=0)
        gg = ", ".join(giorni_di.get(cd, []))
        nm = ricetta(cd)
        spazio = c_on - c_nome - 6
        while pdfmetrics.stringWidth(nm + (f" ({gg})" if gg else ""), "R", 6.3) > spazio and len(nm) > 8:
            nm = nm.rstrip("…")[:-1].rstrip() + "…"
        testo(c_nome, yy - 5.9, nm, "R", 6.3)
        if gg:
            testo(c_nome + pdfmetrics.stringWidth(nm + " ", "R", 6.3), yy - 5.9, f"({gg})", "B", 6.0, OLIVA)
        for cx, tt, media in ((c_on, t_on, media_on), (c_off, t_off, media_off)):
            if not tt:
                continue
            k, p, cc, g = tt[cd]
            dl = k - media
            destra(cx + pos[0], yy - 5.9, f"{k}", "B", 6.3)
            destra(cx + pos[1], yy - 5.9, segno(dl), "R", 5.9, OLIVA if dl < -15 else (ROSSO if dl > 15 else TENUE))
            destra(cx + pos[2], yy - 5.9, f"{round(p)}", "R", 6.1)
            destra(cx + pos[3], yy - 5.9, f"{round(cc)}", "R", 6.1)
            destra(cx + pos[4], yy - 5.9, f"{round(g)}", "R", 6.1)
        yy -= 8
    return yy


def tabella_piccola(x, y, w, slot, nome_t):
    y = titolo(x, y, w, nome_t)
    codici = sorted(P["variants"][slot].keys(), key=lambda cd: tot(P["variants"][slot][cd])[0])
    tt = {cd: tot(P["variants"][slot][cd]) for cd in codici}
    media = sum(v[0] for v in tt.values()) / len(tt)
    pos = (24, 42, 58, 75, 90)
    cx = x + w - 92
    yy = y - 8.2
    testo(x + 3, yy, "Piatto", "B", 6, TENUE)
    for px, h in zip(pos, ("kcal", "Δ", "P", "C", "G")):
        destra(cx + px, yy, h, "R", 5.8, TENUE)
    yy -= 2.5
    for n, cd in enumerate(codici):
        if n % 2 == 0:
            c.setFillColor(FONDO2)
            c.rect(x, yy - 8, w, 8, fill=1, stroke=0)
        k, p, cc, g = tt[cd]
        nm = ricetta(cd)
        while pdfmetrics.stringWidth(nm, "R", 6.3) > cx - x - 4 and len(nm) > 8:
            nm = nm.rstrip("…")[:-1].rstrip() + "…"
        testo(x + 3, yy - 5.9, nm, "R", 6.3)
        dl = k - media
        destra(cx + pos[0], yy - 5.9, f"{k}", "B", 6.3)
        destra(cx + pos[1], yy - 5.9, segno(dl), "R", 5.9, OLIVA if dl < -15 else (ROSSO if dl > 15 else TENUE))
        destra(cx + pos[2], yy - 5.9, f"{round(p)}", "R", 6.1)
        destra(cx + pos[3], yy - 5.9, f"{round(cc)}", "R", 6.1)
        destra(cx + pos[4], yy - 5.9, f"{round(g)}", "R", 6.1)
        yy -= 8
    return yy


def gruppo_scambi(x, y, w, r):
    """cibo di riferimento e gli scambi dell'app: grammi, olio, kcal e Δ dei macro (olio compreso)"""
    b = r["base"]
    c.setFillColor(ARGENTO)
    c.rect(x, y - 9.5, w, 9.5, fill=1, stroke=0)
    testo(x + 3, y - 6.9, r["gruppo"], "B", 6.6, GRAFITE)
    destra(x + w - 3, y - 6.9, f"{nome(b['f'])} {g_txt(b['f'], b['g'])} = {round(b['k'])} kcal · P {r1(b['p'])}".replace(".", ","), "B", 6.3, GRAFITE)
    yy = y - 9.5
    olio = F["olio"]
    for n, a in enumerate(r["alt"]):
        if n % 2 == 1:
            c.setFillColor(FONDO2)
            c.rect(x, yy - 8, w, 8, fill=1, stroke=0)
        o = a["olio"] if r["slot"].startswith(("pranzo", "cena")) else 0
        k = a["k"] + olio["k"] * o / 100
        fa = a["fa"] + olio["f"] * o / 100
        gr = a["g"]
        quanto = f"{round(gr)} g" if abs(gr - round(gr)) < 0.3 else f"{gr:.1f} g".replace(".", ",")
        if a["f"] == "biraghini":
            quanto = f"{round(gr / 16.5)} pezzi"
        testo(x + 3, yy - 5.9, f"→ {nome(a['f'])}", "R", 6.3)
        destra(x + w - 79, yy - 5.9, quanto, "B", 6.3)
        if o:
            testo(x + w - 75, yy - 5.9, f"{'+' if o > 0 else '−'}{abs(round(o))} olio", "R", 5.9, ROSSO if o < 0 else TENUE)
        dk = k - b["k"]
        destra(x + w - 38, yy - 5.9, segno(dk), "B", 6.1, OLIVA if dk < -15 else (ROSSO if dk > 15 else TENUE))
        destra(x + w - 20, yy - 5.9, segno(a['p'] - b['p']), "R", 6.0, TENUE)
        destra(x + w - 3, yy - 5.9, segno(fa - b['fa']), "R", 6.0, TENUE)
        yy -= 8
    return yy - 3


def matrice(x, y, w, m):
    """tabella a incrocio: ogni riga è una quantità del piano, ogni colonna il cibo con cui la scambi"""
    cols = m["colonne"]
    c.setFillColor(ARGENTO)
    c.rect(x, y - 9.5, w, 9.5, fill=1, stroke=0)
    testo(x + 3, y - 6.9, m["titolo"] + "  ·  leggi la riga della tua quantità", "B", 6.6, GRAFITE)
    lw = 34
    cw = (w - lw) / len(cols)
    yy = y - 9.5 - 7.8
    testo(x + 3, yy + 1.8, "fascia", "B", 5.8, TENUE)
    for j, (fid, nm) in enumerate(cols):
        testo(x + lw + j * cw + 2, yy + 1.8, nome(fid), "B", 6.2, TESTO)
    FASCE = {"pranzo_on": "pranzo ON", "pranzo_off": "pranzo OFF", "cena_on": "cena ON", "cena_off": "cena OFF"}
    yy -= 1
    for n, riga in enumerate(m["righe"]):
        if n % 2 == 0:
            c.setFillColor(FONDO2)
            c.rect(x, yy - 8, w, 8, fill=1, stroke=0)
        testo(x + 3, yy - 5.9, FASCE.get(riga["slot"], riga["slot"]), "R", 5.9, TENUE)
        for j, (fid, nm) in enumerate(cols):
            cella = riga["celle"].get(fid)
            cx = x + lw + j * cw + 2
            if not cella:
                continue
            base = fid == riga["base"]
            if base:
                c.setFillColor(ARGENTO)
                c.rect(cx - 2, yy - 8, cw, 8, fill=1, stroke=0)
            g_ = f"{round(cella['g'])} g"
            testo(cx, yy - 5.9, g_, "B", 6.4, TESTO)
            dx = cx + pdfmetrics.stringWidth(g_ + " ", "B", 6.4)
            if cella["olio"]:
                o = cella["olio"]
                t_ = f"{'+' if o > 0 else '−'}{abs(round(o))} olio"
                testo(dx, yy - 5.9, t_, "R", 5.8, ROSSO if o < 0 else TENUE)
                dx += pdfmetrics.stringWidth(t_ + " ", "R", 5.8)
            if not base:
                dk = cella["dk"]
                testo(dx, yy - 5.9, segno(dk), "R", 5.8, OLIVA if dk < -15 else (ROSSO if dk > 15 else TENUE))
        yy -= 8
    return yy - 3


# colonne in basso: pranzo · cena · piccole + scambi · scambi
gap = 6
bw = (W - 2 * M - 3 * gap)
wa = bw * 0.37
wb = bw * 0.22
wc = bw * 0.205
wd = bw * 0.205
xa = M
xb = xa + wa + gap
xc = xb + wb + gap
xd = xc + wc + gap
y0 = y
ya = tabella_piatti(xa, y0, wa, "pranzo_on", "pranzo_off", "PRANZO · piatti scambiabili", "Δ = kcal sopra o sotto la media della fascia")
ya = tabella_piatti(xa, ya - 6, wa, "cena_on", "cena_off", "CENA · piatti scambiabili", "dosi diverse nei giorni ON e OFF")

yb = tabella_piccola(xb, y0, wb, "m1", "PANINI DI SCUOLA (ognuno dei 2)")
yb = tabella_piccola(xb, yb - 6, wb, "colazione", "COLAZIONE DEL WEEKEND")
yb = tabella_piccola(xb, yb - 6, wb, "spuntino", "DOPO CENA")
# promemoria e pezzi utili sotto le tabelle piccole
yb = titolo(xb, yb - 6, wb, "PROMEMORIA")
for riga in [
    "Acqua: 2,5 l nei giorni ON, 2 l negli OFF.",
    "Creatina: 3–5 g ogni giorno, anche OFF.",
    "Palestra 16:30, poi tapis 15–20′ al 14 % a 4–4,5 km/h.",
    "Pesata: al mattino a digiuno, dopo il bagno; il lunedì anche la vita.",
    "Scambi: piatti nella stessa fascia con le dosi del giorno; cibi nella stessa categoria.",
]:
    for k_, r_ in enumerate(spezza(riga, "R", 6.4, wb - 10)):
        testo(xb + 3, yb - 7.6, ("• " if k_ == 0 else "   ") + r_, "R", 6.4)
        yb -= 7.6
    yb -= 0.6
yc = titolo(xc, y0, wc + gap + wd, "SCAMBI DEI CIBI · stesse proteine o carboidrati", "olio: + aggiungi, − togli (se nel pasto c'è) · Δ kcal con l'olio")
for m_ in MATRICI:
    yc = matrice(xc, yc - 2, wc + gap + wd, m_)
for xx, ww in ((xc, wc), (xd, wd)):
    destra(xx + ww - 79, yc - 7.5, "quanto", "B", 5.8, TENUE)
    testo(xx + ww - 75, yc - 7.5, "olio", "B", 5.8, TENUE)
    destra(xx + ww - 38, yc - 7.5, "Δkcal", "B", 5.8, TENUE)
    destra(xx + ww - 20, yc - 7.5, "ΔP", "B", 5.8, TENUE)
    destra(xx + ww - 3, yc - 7.5, "ΔG", "B", 5.8, TENUE)
yc -= 9
yd = yc
# colonna C: carne e pesce (pranzo, cena) e latticini; colonna D: affettati e «quanto pesa»
gruppi = [g_ for g_ in S if not g_["gruppo"].startswith("Snack")]
ordine = ["Carne e pesce · pranzo", "Carne e pesce · cena", "Latticini", "Affettati dei panini"]
gruppi.sort(key=lambda g_: ordine.index(g_["gruppo"]) if g_["gruppo"] in ordine else 9)
meta = 3
for r in gruppi[:meta]:
    yc = gruppo_scambi(xc, yc - 2, wc, r)
for r in gruppi[meta:]:
    yd = gruppo_scambi(xd, yd - 2, wd, r)

yd = titolo(xd, yd - 6, wd, "QUANTO PESA")
pezzi = [("1 fetta di pan bauletto", "25 g"), ("1 hamburger", "100 g"), ("1 mozzarella light", "125 g"),
         ("1 vasetto fiocchi di latte", "150 g"), ("1 scatoletta di tonno (sgocciolato)", "56 g"), ("1 piadina / wrap", "60 g"),
         ("1 pacchetto di crackers", "27 g"), ("1 Biraghini", "16,5 g"), ("1 banana (polpa) · 1 frutto", "120 · 170 g"),
         ("1 cucchiaio d'olio · 1 cucchiaino", "10 · 5 g")]
for n, (a_, b_) in enumerate(pezzi):
    if n % 2 == 0:
        c.setFillColor(FONDO2)
        c.rect(xd, yd - 7.6, wd, 7.6, fill=1, stroke=0)
    testo(xd + 3, yd - 5.6, a_, "R", 6.3)
    destra(xd + wd - 3, yd - 5.6, b_, "B", 6.3)
    yd -= 7.6

fondo = min(ya, yb, yc, yd)
c.save()
print("fondo occupato a", round(fondo), "pt (margine", M, ")")
