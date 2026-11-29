import Foundation

// Esporta in JSON gli scambi dei cibi calcolati con il codice dell'app (Piano.scambi): per il foglio da frigo.
let piano = try! JSONDecoder().decode(Piano.self, from: FileManager.default.contents(atPath: CommandLine.arguments[1])!)

// (gruppo, cibo di riferimento, grammi, fascia)
let riferimenti: [(String, String, Double, String)] = [
    ("Carne e pesce · pranzo", "pollo", 150, "pranzo_on"),
    ("Carne e pesce · cena", "pollo", 200, "cena_on"),
    ("Latticini", "mozz_light", 125, "cena_on"),
    ("Affettati dei panini", "tacchino_fette", 50, "m1"),
    ("Snack dopo cena", "fiocchi_latte", 150, "spuntino"),
]

func m(_ l: Line) -> [String: Any] { ["f": l.f, "nome": piano.foodName(l.f), "g": l.g, "k": l.k, "p": l.p, "c": l.c, "fa": l.fa] }

var out: [[String: Any]] = []
for (gruppo, fid, g, slot) in riferimenti {
    let base = piano.line(fid, g)
    var alt: [[String: Any]] = []
    for x in piano.scambi(fid, g, slot: slot) {
        var d = m(piano.line(x.ref))
        d["olio"] = x.olio
        alt.append(d)
    }
    out.append(["gruppo": gruppo, "slot": slot, "base": m(base), "alt": alt])
}
// tabelle a incrocio: per ogni quantità usata nel piano, gli scambi (grammi e olio) verso gli altri cibi della tabella
let matrici: [(String, [String], [(String, Double, String)])] = [
    ("Patate, Lamb Weston e pane", ["patate", "patate_lw", "pane_comune", "pane_int"],
     [("patate", 300, "pranzo_off"), ("patate", 350, "cena_on"), ("patate", 400, "pranzo_on"), ("patate_lw", 200, "cena_on"),
      ("pane_comune", 50, "cena_off"), ("pane_comune", 80, "pranzo_off"), ("pane_comune", 100, "cena_on")]),
    ("Pasta, riso e piadina", ["pasta", "riso", "pasta_int", "wrap"],
     [("pasta", 80, "pranzo_off"), ("pasta", 100, "pranzo_on"), ("riso", 80, "pranzo_off"), ("riso", 100, "pranzo_on")]),
]
var mat: [[String: Any]] = []
for (titolo, colonne, righe) in matrici {
    var rr: [[String: Any]] = []
    for (fid, g, slot) in righe {
        var celle: [String: Any] = [fid: ["g": g, "olio": 0.0, "dk": 0.0]]
        let b = piano.line(fid, g)
        for x in piano.scambi(fid, g, slot: slot) where colonne.contains(x.ref.f) {
            let n = piano.line(x.ref)
            let dk = n.k - b.k + (x.olio != 0 && piano.conOlio(slot) ? 899 * x.olio / 100 : 0)
            celle[x.ref.f] = ["g": x.ref.g, "olio": piano.conOlio(slot) ? x.olio : 0, "dk": dk]
        }
        rr.append(["base": fid, "slot": slot, "celle": celle])
    }
    mat.append(["titolo": titolo, "colonne": colonne.map { [$0, piano.foodName($0)] }, "righe": rr])
}
let dati = try! JSONSerialization.data(withJSONObject: ["gruppi": out, "matrici": mat], options: [.prettyPrinted, .sortedKeys])
print(String(data: dati, encoding: .utf8)!)
