import HealthKit
import SwiftUI
import UserNotifications
import WatchKit

// Quando il telefono avvia un allenamento chiede a Salute di aprire questa app (HKHealthStore.startWatchApp): arriva qui.
final class WatchAppDelegate: NSObject, WKApplicationDelegate {
    func handle(_ workoutConfiguration: HKWorkoutConfiguration) {
        WatchStore.shared.phoneStartedWorkout()
    }
}

// App per Apple Watch, stile sportivo come l'app: scritte condensate maiuscole, numeri grandi, argento con testo scuro.
// Pagine da scorrere con la corona: Allenamento (prima, se oggi c'è da allenarsi), Oggi, Pasti.
// Le schermate sono pensate per lo schermo più piccolo (Apple Watch SE da 40 mm).
@main
struct RecompWatchApp: App {
    @WKApplicationDelegateAdaptor(WatchAppDelegate.self) private var delegate
    @StateObject private var store = WatchStore.shared
    var body: some Scene {
        WindowGroup {
            RootView()
                .environmentObject(store)
                .environmentObject(store.health)
        }
    }
}

// Una pagina «Oggi» che dice tutto (kcal, macro, prossimo pasto, allenamento); da lì si entra nei Pasti e nelle schede.
// L'allenamento in corso (sull'orologio o avviato sull'iPhone) prende tutto lo schermo finché non finisce.
struct RootView: View {
    @EnvironmentObject var store: WatchStore
    var body: some View {
        NavigationStack {
            if store.session != nil {
                SessionView()
            } else if let s = store.snap, s.isToday {
                TodayHome(s: s)
            } else {
                WaitingView()
            }
        }
    }
}

extension View {
    // sfondo della pagina: vale sia dentro una navigazione sia in una vista a pagine
    func pageBackground(_ color: Color = Palette.accento, _ strength: Double = 0.3) -> some View {
        self.containerBackground(pageTint(color, strength), for: .tabView)
            .containerBackground(pageTint(color, strength), for: .navigation)
    }
}

// MARK: elementi comuni

// pulsante pieno argento con testo scuro, come nell'app (sui watchOS vecchi; dal 26 c'è il vetro, vedi pulsantePrincipale)
struct LimeButton: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.sport(19))
            .foregroundStyle(Palette.ink)
            .frame(maxWidth: .infinity, minHeight: 42)
            .background(Argento(raggio: 21).opacity(configuration.isPressed ? 0.7 : 1))
    }
}

// pulsante scuro con testo bianco, dentro le schede argento (come «Segna come mangiato» sull'iPhone)
struct InkButton: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.sport(18))
            .foregroundStyle(.white)
            .lineLimit(1).minimumScaleFactor(0.7)
            .frame(maxWidth: .infinity, minHeight: 38)
            .background(Palette.ink.opacity(configuration.isPressed ? 0.75 : 1), in: Capsule())
    }
}

// riquadro toccabile (schede, creatina): vetro Liquid Glass da watchOS 26, prima grigio come le schede dell'iPhone
struct CardButton: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        let forma = RoundedRectangle(cornerRadius: 18, style: .continuous)
        let base = configuration.label
            .padding(.horizontal, 12)
            .padding(.vertical, 10)
            .frame(maxWidth: .infinity, alignment: .leading)
            .contentShape(forma)
        return Group {
            if #available(watchOS 26.0, *) {
                base.glassEffect(.regular, in: forma)
            } else {
                base.background(Palette.scheda, in: forma)
            }
        }
        .opacity(configuration.isPressed ? 0.7 : 1)
        .scaleEffect(configuration.isPressed ? 0.97 : 1)
    }
}

extension View {
    // pulsante principale (MANGIATO, INIZIA, SALVA): vetro argento da watchOS 26, prima argento pieno
    @ViewBuilder func pulsantePrincipale() -> some View {
        if #available(watchOS 26.0, *) {
            self.font(.sport(19)).foregroundStyle(Palette.ink).buttonStyle(.glassProminent).tint(Palette.accento)
        } else {
            self.buttonStyle(LimeButton())
        }
    }
}

// argento metallico con riflessi in diagonale: lo stesso della scheda «Adesso» e dell'allenamento di oggi sull'iPhone
struct Argento: View {
    var raggio: CGFloat = 22
    var body: some View {
        RoundedRectangle(cornerRadius: raggio, style: .continuous)
            .fill(LinearGradient(stops: [
                .init(color: Color(red: 0.725, green: 0.733, blue: 0.729), location: 0.00),
                .init(color: Color(red: 0.851, green: 0.859, blue: 0.855), location: 0.18),
                .init(color: Color(red: 0.624, green: 0.631, blue: 0.627), location: 0.38),
                .init(color: Color(red: 0.769, green: 0.776, blue: 0.773), location: 0.55),
                .init(color: Color(red: 0.549, green: 0.557, blue: 0.553), location: 0.78),
                .init(color: Color(red: 0.698, green: 0.706, blue: 0.702), location: 1.00),
            ], startPoint: .topLeading, endPoint: .bottomTrailing))
            .overlay(
                RoundedRectangle(cornerRadius: raggio, style: .continuous)
                    .stroke(LinearGradient(colors: [.white.opacity(0.55), .white.opacity(0.05)], startPoint: .top, endPoint: .bottom), lineWidth: 1)
            )
    }
}

// scheda argento con testo scuro
struct SchedaArgento<C: View>: View {
    @ViewBuilder var contenuto: C
    var body: some View {
        contenuto
            .foregroundStyle(Palette.ink)
            .padding(.horizontal, 12).padding(.vertical, 11)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Argento())
    }
}

// anello (calorie e macro), come sull'iPhone: traccia grigia e arco colorato
struct Anello: View {
    let valore: Double
    let totale: Double
    var spessore: CGFloat = 7
    var colore: Color = .white
    var body: some View {
        ZStack {
            Circle().stroke(Color.white.opacity(0.14), lineWidth: spessore)
            Circle().trim(from: 0, to: totale > 0 ? min(1, valore / totale) : 0)
                .stroke(colore, style: StrokeStyle(lineWidth: spessore, lineCap: .round))
                .rotationEffect(.degrees(-90))
        }
    }
}

// minuti da «20:00»
func minutiDa(_ ora: String) -> Int {
    let p = ora.split(separator: ":").compactMap { Int($0) }
    return (p.first ?? 0) * 60 + (p.count > 1 ? p[1] : 0)
}

struct Tag: View {
    let text: String
    var color: Color = Palette.accento
    var body: some View { Text(text.uppercased()).font(.sport(14, .bold)).foregroundStyle(color).tracking(0.5).lineLimit(1).minimumScaleFactor(0.6) }
}

// nomi lunghi accorciati per lo schermo dell'orologio: «Panca inclinata 30° con manubri» → «Panca inclinata 30°»
func shortName(_ n: String) -> String {
    if n.count > 18, let r = n.range(of: " con ") { return String(n[..<r.lowerBound]) }
    return n
}

// sfondo della pagina: un velo di colore in alto che sfuma nel nero
func pageTint(_ color: Color, _ strength: Double = 0.3) -> LinearGradient {
    LinearGradient(colors: [color.opacity(strength * 0.6), .black], startPoint: .top, endPoint: .center)
}

// battito e calorie dell'allenamento in Salute (se è attivo)
struct HeartLine: View {
    @EnvironmentObject var health: HealthWorkout
    var body: some View {
        if health.running {
            HStack(spacing: 3) {
                Image(systemName: "heart.fill").foregroundStyle(Palette.p)
                Text(health.heartRate.map(String.init) ?? "--").font(.sport(16)).monospacedDigit()
                if health.kcal > 0 { Text("· \(health.kcal) kcal").font(.system(size: 11)).foregroundStyle(.secondary) }
            }
            .font(.system(size: 12))
        }
    }
}

// MARK: serie (la stessa schermata per l'allenamento dal polso e per quello avviato sull'iPhone)

// Nome dell'esercizio, rotelle kg e ripetizioni (la corona gira quella toccata), FATTO.
struct SetEditor: View {
    let key: String       // cambia a ogni nuova serie: riparto dai valori suggeriti
    let name: String
    let kg: Double?
    let reps: Int
    let unit: String
    let inc: Double
    var lb = false        // pesi di questo esercizio in libbre (si vede e si digita in lb; dentro l'app restano kg)
    var editing = false   // serie già fatta: la spunta diventa «SALVA» e corregge kg e ripetizioni
    var canPrev = false   // frecce ‹ › per passare alla serie prima o dopo
    var canNext = false
    var setIndex = 0      // quale serie è (da 0) e quante ne ha l'esercizio: si legge sotto il nome
    var setCount = 0
    var onMove: (Int) -> Void = { _ in }
    var onTimer: ((Int) -> Void)? = nil   // serie a tempo: ▶ fa partire il timer con i secondi scelti
    let onDone: (Double?, Int) -> Void

    // Rotelle di sistema (Picker .wheel): la corona le muove di uno scatto alla volta, con la vibrazione, e il valore scelto
    // è sempre quello che si vede. Prima c'erano riquadri disegnati a mano con la corona collegata: a volte saltavano indietro.
    @State private var pesi: [Double] = []        // i valori della rotella dei kg (o lb), a passi dell'esercizio
    @State private var kgIndice = 0
    @State private var ripetizioni: [Int] = []    // ripetizioni (1…60) o secondi (a passi di 5)
    @State private var repsValue: Int = 0
    @FocusState private var campo: Campo?
    private enum Campo: Hashable { case kg, reps }

    private var kgValue: Double { pesi.indices.contains(kgIndice) ? pesi[kgIndice] : 0 }

    private var sec: Bool { unit == "sec" }
    // sull'orologio niente virgola (non ci sta nella rotella): passi interi di 1 kg (o passo intero in lb)
    private var step: Double { lb ? lbStep(inc) : 1 }
    // kg da salvare: se non hai girato la rotella resta il peso esatto dell'iPhone, altrimenti il valore intero scelto
    private var kgOut: Double? {
        if sec { return nil }
        if lb { if let kg, lbFrom(kg: kg) == kgValue { return kg }; return kgFrom(lb: kgValue) }
        if let kg, kg.rounded() == kgValue { return kg }
        return kgValue
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 3) {
            Text(shortName(name).uppercased()).font(.sport(19)).lineLimit(1).minimumScaleFactor(0.5)
            // a che serie sono: «SERIE 2 DI 4», e «FATTA» in verde se sto guardando (o correggendo) una serie già fatta
            if setCount > 0 {
                HStack(spacing: 5) {
                    Text("SERIE \(setIndex + 1) DI \(setCount)").font(.sport(14, .bold)).foregroundStyle(editing ? .white : Palette.accento)
                    if editing {
                        Label("FATTA", systemImage: "checkmark").font(.sport(12, .bold)).foregroundStyle(Palette.ink)
                            .padding(.horizontal, 6).padding(.vertical, 1).background(Palette.fatto, in: Capsule())
                    }
                }
                .lineLimit(1).minimumScaleFactor(0.7)
                .accessibilityElement(children: .combine)
            }
            // due rotelle: si tocca quella da cambiare (bordo verde) e si gira la corona
            HStack(spacing: 6) {
                if !sec {
                    Picker("Peso", selection: $kgIndice) {
                        ForEach(pesi.indices, id: \.self) { i in
                            (Text(fmtKg(pesi[i])).font(.sport(24)) + Text(lb ? " lb" : " kg").font(.system(size: 11, weight: .semibold)))
                                .monospacedDigit().lineLimit(1).minimumScaleFactor(0.7).tag(i)
                        }
                    }
                    .pickerStyle(.wheel)
                    .labelsHidden()
                    .focused($campo, equals: .kg)
                }
                Picker(sec ? "Secondi" : "Ripetizioni", selection: $repsValue) {
                    ForEach(ripetizioni, id: \.self) { r in
                        (Text("\(r)").font(.sport(24)) + Text(sec ? "″" : " rip.").font(.system(size: 11, weight: .semibold)))
                            .monospacedDigit().lineLimit(1).minimumScaleFactor(0.7).tag(r)
                    }
                }
                .pickerStyle(.wheel)
                .labelsHidden()
                .focused($campo, equals: .reps)
            }
            .frame(height: 62)
            .mask(LinearGradient(stops: [.init(color: .clear, location: 0.04), .init(color: .black, location: 0.30),
                                         .init(color: .black, location: 0.70), .init(color: .clear, location: 0.96)],
                                 startPoint: .top, endPoint: .bottom))
            HStack(spacing: 5) {
                Button { onMove(-1) } label: { Image(systemName: "chevron.left").font(.system(size: 15, weight: .bold)) }
                    .buttonStyle(PillButton(filled: false, height: 32)).frame(width: 40).disabled(!canPrev).opacity(canPrev ? 1 : 0.35)
                    .accessibilityLabel("Serie precedente")
                Button { onMove(1) } label: { Image(systemName: "chevron.right").font(.system(size: 15, weight: .bold)) }
                    .buttonStyle(PillButton(filled: false, height: 32)).frame(width: 40).disabled(!canNext).opacity(canNext ? 1 : 0.35)
                    .accessibilityLabel("Serie successiva")
                if sec && !editing, let onTimer {
                    Button { onTimer(repsValue) } label: { Image(systemName: "play.fill").font(.system(size: 17, weight: .heavy)) }
                        .buttonStyle(PillButton(filled: true, height: 32))
                        .accessibilityLabel("Avvia il timer")
                    Button { onDone(kgOut, repsValue) } label: { Image(systemName: "checkmark").font(.system(size: 15, weight: .heavy)) }
                        .buttonStyle(PillButton(filled: false, height: 32)).frame(width: 40)
                        .accessibilityLabel("Serie fatta")
                } else {
                    Button {
                        onDone(kgOut, repsValue)
                    } label: {
                        if editing { Text("SALVA").font(.sport(17)) } else { Image(systemName: "checkmark").font(.system(size: 18, weight: .heavy)) }
                    }
                        .buttonStyle(PillButton(filled: true, height: 32))
                        .accessibilityLabel("Serie fatta")
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, 4)
        .task(id: key) { load() }
    }

    private func load() {
        // kg: solo numeri interi sull'orologio (niente virgola che viene tagliata in «12,...»)
        let iniziale = (lb ? lbFrom(kg: kg ?? 0) : (kg ?? 0)).rounded()
        var v = stride(from: 0.0, through: lb ? 900 : 400, by: step).map { $0.rounded() }
        if !v.contains(where: { abs($0 - iniziale) < 0.001 }) { v.append(iniziale); v.sort() }
        pesi = v
        kgIndice = v.firstIndex { abs($0 - iniziale) < 0.001 } ?? 0
        // ripetizioni 1…60; secondi a passi di 5 (più quelli di partenza)
        var r = sec ? Array(stride(from: 5, through: 300, by: 5)) : Array(1...60)
        let rip = max(1, reps)
        if !r.contains(rip) { r.append(rip); r.sort() }
        ripetizioni = r
        repsValue = rip
        campo = !sec && kg != nil ? .kg : .reps
    }
}

// Recupero, impostato come la schermata della serie: nome dell'esercizio e «RECUPERO» in alto, il tempo dentro un anello
// argento che si svuota (come nell'isola dell'iPhone) con accanto la serie dopo, sotto i pulsanti della stessa forma
struct RestView: View {
    let end: Date
    var start: Date? = nil
    let next: String?
    var onLess: (() -> Void)?   // −15″: accorcia il recupero
    var onSkip: (() -> Void)?
    var onBack: (() -> Void)?   // ‹: torno a una serie già fatta per correggerla (durante il recupero)

    // «Leg Press (Vision) · serie 2 · 270 lb × 9» → nome, «SERIE 2», «270 lb × 9»
    private var parti: (nome: String, serie: String, carico: String) {
        let p = (next ?? "").components(separatedBy: " · ")
        return (p.first ?? "", p.count > 1 ? p[1].uppercased() : "", p.count > 2 ? p[2...].joined(separator: " · ") : "")
    }

    var body: some View {
        let inizio = min(start ?? end.addingTimeInterval(-90), end)
        VStack(alignment: .leading, spacing: 3) {
            Text(parti.nome.isEmpty ? "RECUPERO" : shortName(parti.nome).uppercased()).font(.sport(19)).lineLimit(1).minimumScaleFactor(0.5)
            Text("RECUPERO").font(.sport(14, .bold)).foregroundStyle(Palette.accento)
            HStack(spacing: 8) {
                TimelineView(.periodic(from: .now, by: 0.5)) { ctx in
                    let totale = max(1, end.timeIntervalSince(inizio))
                    let resto = max(0, end.timeIntervalSince(ctx.date))
                    ZStack {
                        Anello(valore: resto, totale: totale, spessore: 6, colore: Palette.accento)
                        Text(timerInterval: ctx.date...max(ctx.date, end), countsDown: true)
                            .font(.sport(24)).monospacedDigit().lineLimit(1).minimumScaleFactor(0.5)
                            .multilineTextAlignment(.center)
                            .padding(.horizontal, 9)
                    }
                }
                .frame(width: 68, height: 68)
                if !parti.serie.isEmpty || !parti.carico.isEmpty {
                    VStack(alignment: .leading, spacing: 0) {
                        Text("PROSSIMA").font(.sport(11, .bold)).foregroundStyle(.secondary)
                        Text(parti.serie).font(.sport(16)).lineLimit(1).minimumScaleFactor(0.6)
                        Text(parti.carico).font(.sport(18)).lineLimit(2).minimumScaleFactor(0.6)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            if onLess != nil || onSkip != nil {
                HStack(spacing: 5) {
                    if let onBack {
                        Button(action: onBack) { Image(systemName: "chevron.left").font(.system(size: 15, weight: .bold)) }
                            .buttonStyle(PillButton(filled: false, height: 32)).frame(width: 40)
                            .accessibilityLabel("Serie precedente")
                    }
                    if let onLess { Button("−15″", action: onLess).buttonStyle(PillButton(filled: false, height: 32)) }
                    if let onSkip { Button("SALTA", action: onSkip).buttonStyle(PillButton(filled: true, height: 32)) }
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, 4)
    }
}

// il timer di una serie a tempo: la fase (IN POSIZIONE, PRIMO LATO, GIRATI…), i secondi grandi, la barra, FERMA e ✕
struct TimerTempoView: View {
    let t: TimerTempo
    let nome: String
    let ora: Date
    let onFerma: () -> Void
    let onAnnulla: () -> Void
    var body: some View {
        let st = t.stato(ora)
        let attesa = st.fase == 0 || st.fase == 2
        let fase = ["IN POSIZIONE", t.lati > 1 ? "PRIMO LATO" : shortName(nome).uppercased(), "GIRATI", "SECONDO LATO", "FATTO"][st.fase]
        let resto = Int(ceil(st.resto))
        VStack(spacing: 4) {
            Text(fase).font(.sport(16, .bold)).foregroundStyle(attesa ? Palette.c : Palette.accento).lineLimit(1).minimumScaleFactor(0.6)
            Text(attesa ? "\(resto)" : String(format: "%d:%02d", resto / 60, resto % 60))
                .font(.sport(52)).monospacedDigit().lineLimit(1).minimumScaleFactor(0.6)
            ProgressView(value: st.fatto).tint(attesa ? Palette.c : Palette.fatto)
            HStack(spacing: 6) {
                Button(action: onAnnulla) { Image(systemName: "xmark").font(.system(size: 15, weight: .bold)) }
                    .buttonStyle(PillButton(filled: false)).frame(width: 44)
                    .accessibilityLabel("Annulla il timer")
                Button("FERMA", action: onFerma).buttonStyle(PillButton(filled: true))
            }
            HeartLine()
        }
        .frame(maxWidth: .infinity)
        .padding(.horizontal, 4)
    }
}

// pulsante a pillola: pieno argento (azione principale) o grigio scuro (secondaria)
struct PillButton: ButtonStyle {
    let filled: Bool
    var height: CGFloat = 34
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.sport(17))
            .lineLimit(1).minimumScaleFactor(0.6)
            .foregroundStyle(filled ? Palette.ink : .white)
            .frame(maxWidth: .infinity, minHeight: height)
            .background(filled ? Palette.accento.opacity(configuration.isPressed ? 0.7 : 1) : Color.white.opacity(configuration.isPressed ? 0.25 : 0.14), in: Capsule())
    }
}

// MARK: allenamento

// in alto a sinistra: solo il tempo di allenamento che scorre. Più largo toccherebbe l'ora e l'icona dell'allenamento al centro
struct ElapsedHeart: View {
    let start: Date
    var body: some View {
        Text(timerInterval: start...Date.distantFuture, countsDown: false, showsHours: false)
            .font(.sport(16)).monospacedDigit().foregroundStyle(Palette.accento)
            .lineLimit(1).fixedSize()
    }
}

// battito piccolo accanto alla barra delle serie (se Salute lo registra)
struct HeartMini: View {
    @EnvironmentObject var health: HealthWorkout
    var body: some View {
        if health.running, let hr = health.heartRate {
            HStack(spacing: 2) {
                Image(systemName: "heart.fill").font(.system(size: 9)).foregroundStyle(Palette.p)
                Text("\(hr)").font(.sport(14)).monospacedDigit()
            }
            .fixedSize()
        }
    }
}

// La barra delle serie: un segmento per ogni serie dell'esercizio di adesso. Piena = fatta, bianca = quella da fare, spenta = le altre.
struct SetsBar: View {
    let s: WorkoutSession
    var body: some View {
        let c = s.current
        let index = c?[0] ?? max(0, s.items.count - 1)
        if s.items.indices.contains(index) {
            let sets = s.items[index].sets
            HStack(spacing: 3) {
                ForEach(sets.indices, id: \.self) { j in
                    let adesso = c?[1] == j
                    Capsule()
                        .fill(sets[j].done ? Palette.fatto : (adesso ? Color.white : Color.white.opacity(0.22)))
                        .frame(height: adesso ? 8 : 5)
                        .overlay(Capsule().stroke(adesso && sets[j].done ? Color.white : .clear, lineWidth: 1.5))
                }
            }
            .frame(height: 8)
            .padding(.horizontal, 4)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("Serie \((c?[1] ?? sets.count - 1) + 1) di \(sets.count)")
        }
    }
}

// scelta della scheda: quella di oggi in grande, le altre sotto
struct StartView: View {
    @EnvironmentObject var store: WatchStore
    @Environment(\.dismiss) private var dismiss
    let s: WatchSnapshot
    var body: some View {
        let plans = s.plans ?? []
        ScrollView {
            VStack(alignment: .leading, spacing: 8) {
                if let p = s.todayPlan {
                    SchedaArgento {
                        VStack(alignment: .leading, spacing: 2) {
                            Text(s.doneToday == true ? "FATTO OGGI ✓" : "OGGI").font(.sport(13, .bold)).opacity(0.65)
                            Text(p.name.uppercased()).font(.sport(32)).lineLimit(1).minimumScaleFactor(0.6)
                            Text("\(p.items.count) esercizi · \(p.setCount) serie").font(.system(size: 12, weight: .medium)).opacity(0.75)
                            Button { store.start(p) } label: { Label("INIZIA", systemImage: "play.fill") }
                                .buttonStyle(InkButton())
                                .padding(.top, 5)
                        }
                    }
                } else {
                    Tag(text: "Oggi")
                    Text("RIPOSO").font(.sport(36))
                    Text("Se vuoi allenarti lo stesso, scegli una scheda.").font(.system(size: 13)).foregroundStyle(.secondary)
                }
                let others = plans.filter { $0.rid != s.todayPlan?.rid }
                if !others.isEmpty {
                    Tag(text: "Altre schede", color: .secondary).padding(.top, 8).padding(.leading, 4)
                    ForEach(others) { p in
                        Button { store.start(p) } label: {
                            HStack {
                                VStack(alignment: .leading, spacing: 0) {
                                    Text(p.name.uppercased()).font(.sport(19))
                                    Text(p.day.isEmpty ? "\(p.setCount) serie" : p.day).font(.system(size: 12)).foregroundStyle(.secondary)
                                }
                                Spacer(minLength: 4)
                                Image(systemName: "play.circle.fill").font(.system(size: 24)).foregroundStyle(Palette.accento)
                            }
                        }
                        .buttonStyle(CardButton())
                    }
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, 6)   // le scritte non devono toccare il bordo curvo dello schermo
        }
        .navigationTitle("Allenamento")
        .pageBackground()
        // quando parte l'allenamento torno alla pagina principale, che si trasforma nella schermata della serie
        .onChange(of: store.session != nil) { _, started in if started { dismiss() } }
    }
}

// allenamento in corso sull'orologio: serie da fare, recupero, fine
struct SessionView: View {
    @EnvironmentObject var store: WatchStore
    @State private var showList = false
    @State private var askEnd = false

    // due pagine, si scorre di lato: la serie (o il recupero) e il riepilogo con la fine dell'allenamento
    var body: some View {
        TabView {
            Group {
                if let s = store.session {
                    VStack(spacing: 5) {
                        // in alto una barra con un segmento per ogni serie dell'esercizio (fatte piene, quella di adesso bianca)
                        if s.current != nil { HStack(spacing: 6) { SetsBar(s: s); HeartMini() } }
                        if let t = store.tempo, s.items.indices.contains(t.dove[0]) {
                            TimelineView(.periodic(from: .now, by: 0.5)) { ctx in
                                TimerTempoView(t: t, nome: s.items[t.dove[0]].n, ora: ctx.date, onFerma: { store.fermaTempo() }, onAnnulla: { store.annullaTempo() })
                            }
                        } else if let end = s.restEnd, end > Date(), s.browsing != true {
                            RestView(end: end, start: s.restStart, next: s.restNext, onLess: { store.addRest(-15) }, onSkip: { store.skipRest() },
                                     onBack: store.canMove(-1) ? { store.moveSet(-1) } : nil)
                        } else if let c = s.current {
                            let it = s.items[c[0]], set = it.sets[c[1]]
                            SetEditor(key: "\(c[0])-\(c[1])-\(set.kg ?? -1)-\(set.r)-\(set.done)-\(store.isLb(it.ex))", name: it.n, kg: set.kg, reps: set.r, unit: it.unit, inc: it.inc, lb: store.isLb(it.ex),
                                      editing: set.done, canPrev: store.canMove(-1), canNext: store.canMove(1), setIndex: c[1], setCount: it.sets.count,
                                      onMove: { store.moveSet($0) }, onTimer: it.unit == "sec" ? { store.avviaTempo($0) } : nil) { kg, reps in
                                store.complete(kg: kg, reps: reps)
                            }
                        } else {
                            done(s)
                        }
                    }
                }
            }
            .pageBackground(Palette.accento, store.session?.restEnd != nil ? 0.55 : 0.3)

            if let s = store.session {
                summary(s)
                    .pageBackground(Palette.accento, 0.2)
                // la musica che stai ascoltando, con i comandi di sistema (come nell'app Allenamento di Apple)
                NowPlayingView()
            }
        }
        .tabViewStyle(.page)
        // in alto a sinistra il tempo di allenamento che scorre, su tutte le pagine
        .toolbar {
            ToolbarItem(placement: .topBarLeading) {
                if let start = store.session?.start { ElapsedHeart(start: start) }
            }
        }
        .sheet(isPresented: $showList) { ExerciseList() }
        .confirmationDialog("Terminare l'allenamento?", isPresented: $askEnd, titleVisibility: .visible) {
            Button("Salva e termina") { store.finish() }
            Button("Annulla senza salvare", role: .destructive) { store.cancel() }
        }
    }

    // pagina 2: a che serie sono, da quanto mi alleno, battito e calorie; da qui si vede la lista e si termina
    private func summary(_ s: WorkoutSession) -> some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 6) {
                HStack(alignment: .firstTextBaseline, spacing: 6) {
                    Tag(text: "Serie")
                    Spacer(minLength: 0)
                    Text("\(s.done)").font(.sport(30)).monospacedDigit() + Text("/\(s.total)").font(.system(size: 14)).foregroundColor(.secondary)
                }
                ProgressView(value: s.total > 0 ? Double(s.done) / Double(s.total) : 0).tint(Palette.accento)
                HeartLine()
                // kg o lb per l'esercizio di adesso (alcuni macchinari hanno i pesi in libbre); la scelta resta per quell'esercizio
                if let c = s.current, s.items[c[0]].unit != "sec" {
                    let it = s.items[c[0]]
                    VStack(alignment: .leading, spacing: 3) {
                        Text(shortName(it.n).uppercased()).font(.sport(12, .bold)).foregroundStyle(.secondary).lineLimit(1).minimumScaleFactor(0.6)
                        HStack(spacing: 0) {
                            ForEach(["kg", "lb"], id: \.self) { u in
                                let on = (u == "lb") == store.isLb(it.ex)
                                Text(u.uppercased()).font(.sport(18)).frame(maxWidth: .infinity, minHeight: 30)
                                    .foregroundStyle(on ? Palette.ink : .white)
                                    .background(on ? Palette.accento : Color.clear, in: Capsule())
                            }
                        }
                        .background(Color.white.opacity(0.12), in: Capsule())
                        .contentShape(Capsule())
                        .onTapGesture { store.toggleLb(it.ex) }
                        .accessibilityElement(children: .ignore)
                        .accessibilityLabel("Unità dei pesi: \(store.isLb(it.ex) ? "libbre" : "chilogrammi")")
                        .accessibilityAddTraits(.isButton)
                    }
                    .padding(.top, 2)
                }
                Button { showList = true } label: {
                    HStack { Image(systemName: "list.bullet").foregroundStyle(Palette.accento); Text("ESERCIZI").font(.sport(17)); Spacer() }
                }
                .buttonStyle(CardButton())
                .padding(.top, 2)
                Button { askEnd = true } label: {
                    HStack { Image(systemName: "flag.checkered").foregroundStyle(Palette.accento); Text("TERMINA").font(.sport(17)); Spacer() }
                }
                .buttonStyle(CardButton())
            }
            .padding(.horizontal, 6)
        }
    }

    private func done(_ s: WorkoutSession) -> some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 6) {
                Text("FINITO!").font(.sport(40)).foregroundStyle(Palette.accento)
                Text("\(s.done) serie · \(fmtKg(s.volume)) kg di volume").font(.system(size: 14, weight: .semibold))
                Text("\(max(1, Int(Date().timeIntervalSince(s.start) / 60))) minuti. Ora il cardio!").font(.system(size: 13)).foregroundStyle(.secondary)
                HeartLine()
                Button { store.finish() } label: { Label("SALVA", systemImage: "square.and.arrow.down").frame(maxWidth: .infinity) }
                    .pulsantePrincipale()
                    .padding(.top, 4)
                Button { store.reviewLast() } label: { Label("RIVEDI SERIE", systemImage: "chevron.left") }
                    .buttonStyle(CardButton())
                Text("Va nella cronologia dell'iPhone e in Salute, anche se ora il telefono è lontano.").font(.system(size: 11)).foregroundStyle(.secondary)
            }
            .padding(.horizontal, 6)
        }
    }
}

struct ExerciseList: View {
    @EnvironmentObject var store: WatchStore
    @Environment(\.dismiss) private var dismiss
    var body: some View {
        let items = store.session?.items ?? []
        List(Array(items.enumerated()), id: \.offset) { pair in
            let i = pair.offset, it = pair.element
            let done = it.sets.filter(\.done).count
            Button {
                store.focus(i)
                dismiss()
            } label: {
                HStack {
                    Text(shortName(it.n)).font(.system(size: 14, weight: .semibold)).lineLimit(2)
                    Spacer(minLength: 4)
                    Text("\(done)/\(it.sets.count)").font(.sport(17)).foregroundStyle(done == it.sets.count ? Palette.fatto : .secondary)
                }
            }
            .disabled(done == it.sets.count)
        }
        .navigationTitle("Esercizi")
    }
}

// MARK: oggi

// Tre pagine che si passano con la corona (dall'alto in basso): ALIMENTAZIONE · ORA · ALLENAMENTO. Si apre su ORA, al centro: la prossima cosa
// da fare in argento (pasto con MANGIATO o allenamento con INIZIA). Sopra kcal, creatina e pasti; sotto le schede.
struct TodayHome: View {
    @EnvironmentObject var store: WatchStore
    let s: WatchSnapshot
    @State private var pagina = 1

    var body: some View {
        // si legge lo stato aggiornato: dopo «Mangiato» o la creatina le pagine cambiano da sole
        let s = store.snap ?? self.s
        TabView(selection: $pagina) {
            AlimentazionePagina(s: s).tag(0)
            ScrollView {
                AdessoPagina(s: s).padding(.horizontal, 4)
            }
            .navigationTitle("Ora")
            .pageBackground(Palette.accento, 0.24)
            .tag(1)
            StartView(s: s).tag(2)
        }
        .tabViewStyle(.verticalPage)   // si passa da una pagina all'altra con la corona
    }
}

// kcal mangiate su quelle di oggi e una barra sola: la parte piena è quanto hai mangiato, divisa nei colori di
// proteine, carboidrati e grassi (come la barra dei macro dell'iPhone); sotto i grammi di ognuno
struct KcalRiga: View {
    let s: WatchSnapshot
    var body: some View {
        VStack(alignment: .leading, spacing: 5) {
            HStack(alignment: .firstTextBaseline, spacing: 4) {
                (Text("\(s.kcal)").font(.sport(24)).monospacedDigit()
                    + Text(" / \(s.kcalTarget)").font(.sport(14, .bold)).foregroundColor(.secondary))
                    .lineLimit(1).minimumScaleFactor(0.6)
                    .layoutPriority(1)
                Spacer(minLength: 0)
                Text("−\(s.left)").font(.sport(15)).monospacedDigit().foregroundStyle(.secondary)
                    .lineLimit(1).fixedSize()
            }
            GeometryReader { g in
                let target = Double(max(1, s.kcalTarget))
                let kP = Double(s.p * 4), kC = Double(s.c * 4), kF = Double(s.f * 9)
                let pieno = min(1, (kP + kC + kF) / target)
                let somma = max(1, kP + kC + kF)
                let larga = g.size.width * pieno
                ZStack(alignment: .leading) {
                    Capsule().fill(Color.white.opacity(0.14))
                    HStack(spacing: 2) {
                        Capsule().fill(Palette.p).frame(width: max(0, larga * kP / somma - 1))
                        Capsule().fill(Palette.c).frame(width: max(0, larga * kC / somma - 1))
                        Capsule().fill(Palette.f).frame(width: max(0, larga * kF / somma - 1))
                    }
                }
            }
            .frame(height: 7)
            HStack(spacing: 4) {
                macro("P", s.p, s.pTarget, Palette.p)
                macro("C", s.c, s.cTarget, Palette.c)
                macro("G", s.f, s.fTarget, Palette.f)
            }
        }
        .padding(.horizontal, 12).padding(.vertical, 10)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Palette.scheda, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
        .accessibilityElement(children: .combine)
    }

    private func macro(_ l: String, _ v: Int, _ t: Int, _ c: Color) -> some View {
        (Text(l + " ").font(.sport(12, .bold)).foregroundColor(c) + Text("\(v)").font(.sport(15)).monospacedDigit()
            + Text("/\(t)").font(.sport(11, .bold)).foregroundColor(.secondary))
            .lineLimit(1).minimumScaleFactor(0.5)
            .frame(maxWidth: .infinity, alignment: .leading)
    }
}

// la prossima cosa da fare, in argento, come «Adesso» sull'iPhone
struct AdessoPagina: View {
    @EnvironmentObject var store: WatchStore
    let s: WatchSnapshot

    private enum Voce { case pasto(WatchMeal), palestra(WatchPlan) }

    // come sull'iPhone: la prima cosa non fatta da un'ora fa in poi (palestra alle 16:30), se no la prima non fatta
    private var prossima: (Voce, String)? {
        let c = Calendar.current, adesso = Date()
        let ora = c.component(.hour, from: adesso) * 60 + c.component(.minute, from: adesso)
        var voci: [(Int, Voce)] = s.meals.filter { !$0.eaten }.map { (minutiDa($0.time), .pasto($0)) }
        if let p = s.todayPlan, s.doneToday != true, store.session == nil { voci.append((minutiDa("16:30"), .palestra(p))) }
        voci.sort { $0.0 < $1.0 }
        guard let v = voci.first(where: { $0.0 >= ora - 60 }) ?? voci.first else { return nil }
        let d = v.0 - ora
        let passato: String = { if case .palestra = v.1 { return "da fare" }; return "da segnare" }()
        let quando = d < -15 ? passato : d <= 0 ? "adesso" : d < 60 ? "tra \(d) min" : "tra \(d / 60) h \(String(format: "%02d", d % 60))"
        return (v.1, quando == "adesso" ? "ADESSO" : "ADESSO · \(quando.uppercased())")
    }

    var body: some View {
            Group {
                if let (voce, titolo) = prossima {
                    switch voce {
                    case .pasto(let m): pasto(m, titolo)
                    case .palestra(let p): palestra(p, titolo)
                    }
                } else {
                    VStack(alignment: .leading, spacing: 4) {
                        Image(systemName: "checkmark.circle.fill").font(.system(size: 26)).foregroundStyle(Palette.fatto)
                        Text("GIORNATA COMPLETATA").font(.sport(20)).fixedSize(horizontal: false, vertical: true)
                        Text("Pasti segnati\(s.todayPlan != nil ? " e allenamento fatto" : ""). Domani si continua.")
                            .font(.system(size: 12)).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
                    }
                    .padding(12)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(Palette.scheda, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
                }
            }
    }

    private func pasto(_ m: WatchMeal, _ titolo: String) -> some View {
        SchedaArgento {
            VStack(alignment: .leading, spacing: 3) {
                Text(titolo).font(.sport(13, .bold)).opacity(0.65).lineLimit(1).minimumScaleFactor(0.7)
                Text("\(m.time) · \(m.label.uppercased())").font(.sport(22)).lineLimit(1).minimumScaleFactor(0.6)
                Text(m.name).font(.system(size: 13, weight: .semibold)).lineLimit(3).fixedSize(horizontal: false, vertical: true)
                Text("\(m.k) kcal · P \(m.p) g").font(.system(size: 12, weight: .medium)).opacity(0.75)
                HStack(spacing: 4) {
                    Button { store.eat(m) } label: {
                        HStack(spacing: 3) {
                            Image(systemName: "checkmark").font(.system(size: 12, weight: .heavy))
                            Text("MANGIATO").lineLimit(1).minimumScaleFactor(0.6)
                        }
                    }
                    .buttonStyle(InkButton())
                    NavigationLink { MealDetail(si: m.si) } label: {
                        Image(systemName: "ellipsis").font(.system(size: 14, weight: .bold)).foregroundStyle(Palette.ink)
                            .frame(width: 32, height: 38).background(Palette.ink.opacity(0.14), in: Capsule())
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("Dettagli del pasto")
                }
                .padding(.top, 4)
            }
        }
    }

    private func palestra(_ p: WatchPlan, _ titolo: String) -> some View {
        SchedaArgento {
            VStack(alignment: .leading, spacing: 3) {
                Text(titolo).font(.sport(13, .bold)).opacity(0.65).lineLimit(1).minimumScaleFactor(0.7)
                Text("16:30 · \(p.name.uppercased())").font(.sport(24)).lineLimit(1).minimumScaleFactor(0.6)
                Text("\(p.items.count) esercizi · \(p.setCount) serie").font(.system(size: 12, weight: .medium)).opacity(0.75)
                Button { store.start(p) } label: { Label("INIZIA", systemImage: "play.fill") }
                    .buttonStyle(InkButton())
                    .padding(.top, 4)
            }
        }
    }
}

// alimentazione in uno schermo: kcal e macro, creatina, e PASTI che apre l'elenco di oggi
struct AlimentazionePagina: View {
    @EnvironmentObject var store: WatchStore
    let s: WatchSnapshot
    var body: some View {
        ScrollView {
            VStack(spacing: 6) {
                KcalRiga(s: s)
                Button { store.creatine() } label: {
                    HStack(spacing: 8) {
                        Image(systemName: s.crea ? "checkmark.circle.fill" : "pills.fill")
                            .font(.system(size: 17)).foregroundStyle(s.crea ? Palette.fatto : Palette.accento)
                        VStack(alignment: .leading, spacing: 0) {
                            Text("CREATINA").font(.sport(17)).lineLimit(1)
                            Text(s.crea ? "presa oggi" : "3–5 g").font(.system(size: 10)).foregroundStyle(.secondary).lineLimit(1)
                        }
                        Spacer(minLength: 0)
                    }
                }
                .buttonStyle(CardButton())
                // l'elenco dei pasti si apre da qui: la pagina resta di uno schermo (il prossimo pasto è già nella pagina Ora)
                NavigationLink { MealsPage(s: s) } label: {
                    HStack(spacing: 8) {
                        Image(systemName: "fork.knife").font(.system(size: 15)).foregroundStyle(Palette.accento)
                        Text("PASTI").font(.sport(17)).lineLimit(1).fixedSize()
                        Spacer(minLength: 4)
                        Text("\(s.meals.filter(\.eaten).count)/\(s.meals.count)").font(.sport(17)).monospacedDigit().foregroundStyle(.secondary)
                            .lineLimit(1).fixedSize()
                    }
                }
                .buttonStyle(CardButton())
            }
            .padding(.horizontal, 4)
        }
        .navigationTitle("Alimentazione")
        .pageBackground(Palette.accento, 0.12)
    }
}

// MARK: pasti

struct MealsPage: View {
    @EnvironmentObject var store: WatchStore
    let s: WatchSnapshot
    var body: some View {
        // si legge lo stato aggiornato (non la copia passata): dopo «Mangiato» o un cambio piatto l'elenco si aggiorna da solo
        let meals = store.snap?.meals ?? s.meals
        List(meals) { m in
            // schermo piccolo (SE 40 mm): ora e kcal sulla prima riga, il nome del pasto da solo, poi il piatto per intero
            NavigationLink {
                MealDetail(si: m.si)
            } label: {
                HStack(alignment: .top, spacing: 6) {
                    Image(systemName: m.eaten ? "checkmark.circle.fill" : "circle")
                        .foregroundStyle(m.eaten ? Palette.fatto : .secondary)
                        .font(.system(size: 17))
                        .padding(.top, 1)
                    VStack(alignment: .leading, spacing: 0) {
                        HStack(alignment: .firstTextBaseline) {
                            Text(m.time).font(.sport(15)).foregroundStyle(m.eaten ? .secondary : Palette.accento)
                            Spacer(minLength: 2)
                            Text("\(m.k)").font(.sport(15)).monospacedDigit() + Text(" kcal").font(.system(size: 10)).foregroundColor(.secondary)
                        }
                        Text(m.label.uppercased()).font(.sport(18)).lineLimit(1).minimumScaleFactor(0.6)
                        Text(m.name).font(.system(size: 12)).foregroundStyle(.secondary)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
                .opacity(m.eaten ? 0.6 : 1)
            }
        }
        .navigationTitle("Pasti")
        .pageBackground(Palette.accento, 0.12)
    }
}

// dettaglio di un pasto: quanto pesare di ogni ingrediente, i numeri, «Mangiato» o «Annulla», e il cambio piatto
struct MealDetail: View {
    @EnvironmentObject var store: WatchStore
    let si: Int
    private var meal: WatchMeal? { store.snap?.meals.first { $0.si == si } }

    var body: some View {
        ScrollView {
            if let m = meal {
                VStack(alignment: .leading, spacing: 8) {
                    // il nome del pasto è già nel titolo in alto: qui solo l'ora e il piatto
                    VStack(alignment: .leading, spacing: 1) {
                        Tag(text: m.fuori == true ? "\(m.time) · \(m.eaten ? "fuori piano" : "il tuo pasto")" : m.time,
                            color: m.fuori == true ? Palette.c : m.eaten ? .secondary : Palette.accento)
                        Text(m.name).font(.system(size: 15, weight: .semibold)).fixedSize(horizontal: false, vertical: true)
                    }
                    macros(m)
                    // il pulsante sta subito sotto i numeri: non serve scorrere tutti gli ingredienti per segnare il pasto
                    if m.eaten {
                        Button { store.uneat(m) } label: {
                            Label("ANNULLA", systemImage: "arrow.uturn.backward").font(.sport(17)).frame(maxWidth: .infinity)
                        }
                        .buttonStyle(CardButton())
                    } else {
                        Button { store.eat(m) } label: { Label("MANGIATO", systemImage: "checkmark").frame(maxWidth: .infinity) }
                            .pulsantePrincipale()
                    }
                    ingredients(m)
                    if (m.alt?.count ?? 0) > 1 || !(store.snap?.miei ?? []).isEmpty {
                        NavigationLink { AltPicker(si: m.si) } label: {
                            HStack {
                                Image(systemName: "arrow.triangle.2.circlepath").foregroundStyle(Palette.accento)
                                Text("CAMBIA PIATTO").font(.sport(17)).lineLimit(1).minimumScaleFactor(0.6)
                                Spacer(minLength: 0)
                            }
                        }
                        .buttonStyle(CardButton())
                    }
                }
                .padding(.horizontal, 6)
            }
        }
        .navigationTitle(meal?.label ?? "Pasto")
        .pageBackground(Palette.accento, 0.12)
    }

    // kcal grandi e, sotto, proteine, carboidrati e grassi con i loro colori
    private func macros(_ m: WatchMeal) -> some View {
        HStack(alignment: .center, spacing: 8) {
            // numero e «KCAL» impilati e centrati in altezza rispetto alle tre righe dei macro
            VStack(spacing: -4) {
                Text("\(m.k)").font(.sport(34)).monospacedDigit().lineLimit(1).minimumScaleFactor(0.6)
                Text("KCAL").font(.sport(11, .bold)).foregroundStyle(.secondary)
            }
            Spacer(minLength: 0)
            VStack(alignment: .trailing, spacing: 0) {
                macro("P", m.p, Palette.p)
                if let c = m.c { macro("C", c, Palette.c) }
                if let f = m.f { macro("G", f, Palette.f) }
            }
        }
    }

    private func macro(_ letter: String, _ v: Int, _ color: Color) -> some View {
        (Text(letter + " ").font(.sport(12, .bold)).foregroundColor(color) + Text("\(v)").font(.sport(13)).monospacedDigit() + Text(" g").font(.system(size: 10)).foregroundColor(.secondary))
    }

    @ViewBuilder private func ingredients(_ m: WatchMeal) -> some View {
        if let ing = m.ing {
            VStack(spacing: 4) {
                Tag(text: "Ingredienti", color: .secondary).frame(maxWidth: .infinity, alignment: .leading).padding(.top, 2)
                ForEach(Array(ing.enumerated()), id: \.offset) { _, it in
                    // il nome senza le parentesi («Insalata mista cruda (lattuga, pomodori…)» → «Insalata mista cruda»): sul polso non c'è spazio
                    // il nome per intero (fino a 3 righe) e i grammi a destra: «Latte parzialmente scremato» non si tronca più
                    VStack(alignment: .leading, spacing: 1) {
                        Text(it.n.components(separatedBy: " (").first ?? it.n).font(.system(size: 13, weight: .semibold))
                            .fixedSize(horizontal: false, vertical: true)
                        HStack(alignment: .lastTextBaseline, spacing: 4) {
                            Text(it.h ?? "").font(.system(size: 10)).foregroundStyle(.secondary).lineLimit(1).minimumScaleFactor(0.7)
                            Spacer(minLength: 2)
                            (Text("\(it.g)").font(.sport(19)).monospacedDigit().foregroundColor(.white) + Text(" \(it.u)").font(.system(size: 10)).foregroundColor(.secondary))
                                .lineLimit(1).fixedSize()
                        }
                    }
                    .padding(.horizontal, 10)
                    .padding(.vertical, 7)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(Palette.scheda, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                }
            }
        } else {
            Text("Ingredienti in aggiornamento: apri Recomp sull'iPhone.").font(.system(size: 11)).foregroundStyle(.secondary)
        }
    }
}

// i piatti della stessa fascia, con la differenza di kcal rispetto a quello di adesso
struct AltPicker: View {
    @EnvironmentObject var store: WatchStore
    @Environment(\.dismiss) private var dismiss
    let si: Int

    var body: some View {
        let m = store.snap?.meals.first { $0.si == si }
        let miei = store.snap?.miei ?? []
        List {
          // i tuoi pasti salvati sul telefono: al posto di questo, da mangiare
          if !miei.isEmpty {
            Section("I miei pasti") {
              ForEach(miei) { r in
                Button {
                    if let m { store.mettiMio(m, r) }
                    dismiss()
                } label: {
                    HStack(alignment: .top, spacing: 6) {
                        Image(systemName: "star.fill").foregroundStyle(Palette.c).font(.system(size: 15)).padding(.top, 1)
                        VStack(alignment: .leading, spacing: 0) {
                            Text(r.name).font(.system(size: 13, weight: .semibold)).fixedSize(horizontal: false, vertical: true)
                            HStack(spacing: 4) {
                                Text("\(r.k) kcal").font(.sport(13)).monospacedDigit()
                                Text("P \(r.p)").font(.system(size: 11)).foregroundStyle(.secondary)
                            }
                        }
                    }
                }
              }
            }
          }
          Section("Piatti del piano") {
            ForEach(m?.alt ?? []) { a in
            Button {
                if let m { store.swap(m, to: a) }
                dismiss()
            } label: {
                HStack(alignment: .top, spacing: 6) {
                    Image(systemName: a.cur == true ? "checkmark.circle.fill" : "circle")
                        .foregroundStyle(a.cur == true ? Palette.fatto : .secondary)
                        .font(.system(size: 17))
                        .padding(.top, 1)
                    VStack(alignment: .leading, spacing: 0) {
                        Text(a.name).font(.system(size: 13, weight: .semibold)).fixedSize(horizontal: false, vertical: true)
                        HStack(spacing: 4) {
                            Text("\(a.k) kcal").font(.sport(13)).monospacedDigit()
                            Text("P \(a.p)").font(.system(size: 11)).foregroundStyle(.secondary)
                            if a.cur != true, let m {
                                let d = a.k - m.k
                                Text("\(d > 0 ? "+" : d < 0 ? "−" : "±")\(abs(d))").font(.system(size: 11, weight: .bold))
                                    .foregroundStyle(d > 0 ? Palette.c : d < 0 ? Palette.fatto : .secondary)
                            }
                        }
                    }
                }
            }
            }
          }
        }
        .navigationTitle("Cambia")
        .pageBackground(Palette.accento, 0.12)
    }
}

struct WaitingView: View {
    var body: some View {
        ScrollView {
            VStack(spacing: 6) {
                Image(systemName: "iphone.radiowaves.left.and.right").font(.system(size: 28)).foregroundStyle(Palette.accento)
                Text("APRI RECOMP SULL'IPHONE").font(.sport(20)).multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
                Text("Il piano di oggi arriva da lì.").font(.system(size: 13)).foregroundStyle(.secondary).multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .frame(maxWidth: .infinity)
            .padding(.horizontal, 6)
        }
        .navigationTitle("Recomp")
    }
}
