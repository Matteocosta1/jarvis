// Il finto telefono per i dialoghi delle chiamate: l'app vera (ChiamateAVoce, dal file ComandoChiamata.swift) con l'orologio fermo. Legge da stdin l'ora o una frase, scrive
// «CHIAMA {…}» quando parla col server (e aspetta la risposta) e «DICE …» quello che direbbe JARVIS. Lo usa dialoghi.ts.
enum OraFinta { nonisolated(unsafe) static var adesso = Date(timeIntervalSince1970: 0) }

@main struct Banco {
    @MainActor static func main() async {
        setvbuf(stdout, nil, _IOLBF, 0)
        TimeZone.ReferenceType.default = TimeZone(identifier: "Europe/Rome")!
        while let r = readLine() {
            guard let o = try? JSONSerialization.jsonObject(with: Data(r.utf8)) as? [String: Any] else { continue }
            if let q = o["ora"] as? String { OraFinta.adesso = ISO8601DateFormatter().date(from: q)!; continue }
            guard let f = o["frase"] as? String else { continue }
            guard let c = ChiamateAVoce.capisci(f, consuma: true) else { print("DICE (cervello)"); continue }
            let detta = await ChiamateAVoce.esegui(c) { corpo in
                print("CHIAMA " + String(decoding: try! JSONSerialization.data(withJSONObject: corpo), as: UTF8.self))
                return readLine().flatMap { try? JSONSerialization.jsonObject(with: Data($0.utf8)) as? [String: Any] }
            }
            print("DICE " + detta)
        }
    }
}
