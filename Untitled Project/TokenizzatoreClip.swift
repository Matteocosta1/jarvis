#if os(iOS)
import Foundation

// 5 dic · RICERCA in tutto il rullino (punto 3): il tokenizzatore di CLIP, cioè come il modello di Apple (MobileCLIP) legge una
// frase. Riscritto da quello dell'app di esempio di Apple (ml-mobileclip, MobileCLIPExplore/Tokenizer), con due correzioni:
// valgono solo le prime 48.894 fusioni (quelle di CLIP: le altre producevano pezzi che il vocabolario non ha, e sparivano) e una
// frase lunga si taglia a 75 pezzi invece di uscire dalla lista. I file clip-vocab.json e clip-merges.txt vengono dalla stessa app.
//
// MIT License · Copyright © 2024 Apple Inc. · Copyright © 2019–2023 Hugging Face (swift-coreml-transformers)
// Permission is hereby granted, free of charge, to any person obtaining a copy of this software and associated documentation files
// (the "Software"), to deal in the Software without restriction, including without limitation the rights to use, copy, modify,
// merge, publish, distribute, sublicense, and/or sell copies of the Software, and to permit persons to whom the Software is
// furnished to do so, subject to the following conditions: The above copyright notice and this permission notice shall be
// included in all copies or substantial portions of the Software. THE SOFTWARE IS PROVIDED "AS IS", WITHOUT WARRANTY OF ANY KIND,
// EXPRESS OR IMPLIED, INCLUDING BUT NOT LIMITED TO THE WARRANTIES OF MERCHANTABILITY, FITNESS FOR A PARTICULAR PURPOSE AND
// NONINFRINGEMENT. IN NO EVENT SHALL THE AUTHORS OR COPYRIGHT HOLDERS BE LIABLE FOR ANY CLAIM, DAMAGES OR OTHER LIABILITY,
// WHETHER IN AN ACTION OF CONTRACT, TORT OR OTHERWISE, ARISING FROM, OUT OF OR IN CONNECTION WITH THE SOFTWARE OR THE USE OR
// OTHER DEALINGS IN THE SOFTWARE.

/// Una frase → 77 numeri (inizio, i pezzi della frase, fine, poi zeri), come li vuole il modello del testo.
/// Si crea una volta sola (legge 1,7 MB di file) e la usa solo l'indice (IndiceClip), mai il thread principale.
nonisolated final class TokenizzatoreClip {
    static let lunghezza = 77
    static let fusioniClip = 48_894

    nonisolated struct Coppia: Hashable {
        let a: String
        let b: String
    }

    private let ranghi: [Coppia: Int]
    private let vocabolario: [String: Int]
    private let caratteri: [String]                 // byte → carattere, come GPT-2 e CLIP
    private let espressione: NSRegularExpression
    private let inizio: Int
    private let fine: Int

    init?() {
        guard let uf = Bundle.main.url(forResource: "clip-merges", withExtension: "txt"),
              let uv = Bundle.main.url(forResource: "clip-vocab", withExtension: "json"),
              let testo = try? String(contentsOf: uf, encoding: .utf8),
              let dati = try? Data(contentsOf: uv),
              let voc = try? JSONDecoder().decode([String: Int].self, from: dati),
              let s = voc["<|startoftext|>"], let e = voc["<|endoftext|>"],
              let re = try? NSRegularExpression(pattern: #"<\|startoftext\|>|<\|endoftext\|>|'s|'t|'re|'ve|'m|'ll|'d|[\p{L}]+|[\p{N}]|[^\s\p{L}\p{N}]+"#)
        else { return nil }
        var r: [Coppia: Int] = [:]
        r.reserveCapacity(TokenizzatoreClip.fusioniClip)
        let righe = testo.split(separator: "\n", omittingEmptySubsequences: true)
        for (k, riga) in righe.dropFirst().prefix(TokenizzatoreClip.fusioniClip).enumerated() {     // la prima riga è «#version»
            let p = riga.split(separator: " ")
            if p.count == 2 { r[Coppia(a: String(p[0]), b: String(p[1]))] = k }
        }
        ranghi = r
        vocabolario = voc
        caratteri = TokenizzatoreClip.tabellaByte()
        espressione = re
        inizio = s
        fine = e
    }

    /// I 77 numeri della frase (minuscola, spazi in più tolti).
    func codifica(_ frase: String) -> [Int32] {
        let pulita = frase.lowercased().split(whereSeparator: { $0.isWhitespace }).joined(separator: " ")
        let ns = pulita as NSString
        var pezzi: [Int] = []
        for m in espressione.matches(in: pulita, range: NSRange(location: 0, length: ns.length)) {
            let parola = ns.substring(with: m.range)
            let byte = parola.utf8.map { caratteri[Int($0)] }.joined()
            for p in bpe(byte) {
                if let id = vocabolario[p] { pezzi.append(id) }
            }
        }
        var tutti = [Int32](repeating: 0, count: TokenizzatoreClip.lunghezza)
        tutti[0] = Int32(inizio)
        let corpo = pezzi.prefix(TokenizzatoreClip.lunghezza - 2)
        for (k, p) in corpo.enumerated() { tutti[k + 1] = Int32(p) }
        tutti[corpo.count + 1] = Int32(fine)
        return tutti
    }

    /// Le fusioni di CLIP su una parola: si unisce sempre la coppia col rango più basso, finché ce ne sono.
    private func bpe(_ parola: String) -> [String] {
        var pezzi = parola.map { String($0) }
        guard let ultimo = pezzi.popLast() else { return [] }
        pezzi.append(ultimo + "</w>")
        while pezzi.count > 1 {
            var migliore: (rango: Int, posto: Int)?
            for i in 0..<(pezzi.count - 1) {
                if let r = ranghi[Coppia(a: pezzi[i], b: pezzi[i + 1])], r < (migliore?.rango ?? Int.max) { migliore = (rango: r, posto: i) }
            }
            guard let m = migliore else { break }
            let a = pezzi[m.posto], b = pezzi[m.posto + 1]
            var nuovi: [String] = []
            nuovi.reserveCapacity(pezzi.count)
            var i = 0
            while i < pezzi.count {
                if i < pezzi.count - 1, pezzi[i] == a, pezzi[i + 1] == b {
                    nuovi.append(a + b)
                    i += 2
                } else {
                    nuovi.append(pezzi[i])
                    i += 1
                }
            }
            pezzi = nuovi
        }
        return pezzi
    }

    /// I 256 byte come caratteri stampabili (la tabella di GPT-2 che usa anche CLIP).
    private static func tabellaByte() -> [String] {
        var bs: [Int] = Array(33...126) + Array(161...172) + Array(174...255)
        var cs: [Int] = bs
        var n = 0
        for b in 0..<256 where !bs.contains(b) {
            bs.append(b)
            cs.append(256 + n)
            n += 1
        }
        var t = [String](repeating: "", count: 256)
        for (b, c) in zip(bs, cs) {
            if let u = Unicode.Scalar(UInt32(c)) { t[b] = String(Character(u)) }
        }
        return t
    }
}
#endif
