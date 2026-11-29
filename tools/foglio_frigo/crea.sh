#!/bin/bash
# Foglio da frigo di Recomp (una pagina A4 orizzontale): settimana, piatti scambiabili, scambi dei cibi.
# Gli scambi li calcola il codice dell'app (Piano.swift) compilato su Linux, il PDF lo disegna frigo.py (reportlab).
# Uso, da PowerShell nella cartella del repository:
#   wsl -d Ubuntu -u root --cd tools/foglio_frigo -- bash crea.sh
#   python tools/foglio_frigo/frigo.py app-ios/swiftui/Resources/piano.json tools/foglio_frigo/scambi.json Recomp-frigo.pdf
set -euo pipefail
. "$HOME/.local/share/swiftly/env.sh"
QUI="$(cd "$(dirname "$0")" && pwd)"
S="$QUI/../../app-ios/swiftui"
D=/root/scambi-pdf
mkdir -p "$D/Sources/ScambiPDF"
cp "$S/Sources/RecompNuova/"{Piano,Modelli,Cibi,Aiuti,CibiFuori}.swift "$QUI/main.swift" "$D/Sources/ScambiPDF/"
cat > "$D/Package.swift" <<'EOF'
// swift-tools-version:5.9
import PackageDescription
let package = Package(name: "ScambiPDF", targets: [.executableTarget(name: "ScambiPDF")])
EOF
(cd "$D" && swift build -q)
"$D/.build/debug/ScambiPDF" "$S/Resources/piano.json" > "$QUI/scambi.json"
echo "Scritto $QUI/scambi.json: ora lancia frigo.py da Windows (vedi sopra)."
