#if os(iOS)
import Foundation
import SwiftUI
import UIKit
import AVFoundation
import ARKit
import SceneKit
import Vision
import Combine
import CoreVideo
import ImageIO
import Metal
import QuartzCore
import CoreGraphics
import simd

// MARK: - X-RAY (15.0 (23)) — il mockup approvato dal signore il 15 dic («è bellissimo… realizzale con la massima competenza»)
// I raggi X dentro la persona inquadrata, negli Occhi: come «X-Ray Mirror» di hashem.alghaili, rifatti da noi.
// SELFIE (fotocamera davanti): ARKit segue il viso (posizione, misura degli occhi, bocca → mandibola); da vicino il busto segue
// la testa e Vision la mano; da lontano (15 dic, il signore: «agganci la persona e la mostri tutta, con entrambe le fotocamere»)
// Vision segue il corpo intero, portato alla distanza del viso (con la frontale ARKit non segue il corpo). CORPO (fotocamera dietro): ARKit segue lo scheletro (solo la fotocamera dietro lo fa) e ogni segmento
// del corpo (busto, braccia, avambracci, cosce, gambe) si muove col suo. Gli strati, l'aspetto, la realtà e le misure sono
// quelli del pannello del mockup. 16 dic (il signore: «un raggi X completo… anche le persone di un video, anche le altre persone»):
// le mani complete (ossa, muscoli, vasi, pelle) piegate dalle dita viste da Vision, il braccio del SELFIE che segue la mano, e fino
// a 3 altre persone (vicine, lontane, in un video) viste da Vision, col modello leggero. Anatomia: BodyParts3D, © The Database Center for Life Science (4.0 CC BY 4.0; muscoli del viso,
// mano, polmoni, fegato, intestino tenue, retto dell'addome e gran dorsale 3.0 CC BY-SA 2.1 JP), in xray-testa.bin e
// xray-corpo.bin (tools/xray/app.py). Tutto sul telefono: niente cervello, 0 $.

// MARK: Le scelte del pannello (16 dic: ripartono da quelle di base a ogni apertura degli Occhi)

nonisolated enum ModoRaggiX: String, Codable, Sendable { case selfie, corpo }
nonisolated enum ParteRaggiX: String, Codable, Sendable, CaseIterable { case intera, sinistra, destra, lente }
nonisolated enum SchedaRaggiX: String, Sendable, CaseIterable { case strati, aspetto, realta, misure }

nonisolated enum StratoRaggiX: String, Codable, Sendable, CaseIterable {
    case cranio, cervello, muscoli, occhi, contorno, mano, scheletro, organi, vasi
    var titolo: String {
        switch self {
        case .cranio: return "Cranio"
        case .cervello: return "Cervello"
        case .muscoli: return "Muscoli"
        case .occhi: return "Occhi"
        case .contorno: return "Contorno"
        case .mano: return "Mano"
        case .scheletro: return "Scheletro"
        case .organi: return "Organi"
        case .vasi: return "Vasi"
        }
    }
    /// I colori del mockup (#rrggbb): il pallino del pannello, i raggi X e i nomi.
    var colore: UInt32 {
        switch self {
        case .cranio: return 0xd6ecff
        case .cervello: return 0xff9cc0
        case .muscoli: return 0xff6363
        case .occhi: return 0xffe58a
        case .contorno: return 0x5aa8ff
        case .mano: return 0xeef7ff
        case .scheletro: return 0xcfe6ff
        case .organi: return 0xffb35c
        case .vasi: return 0xc98bff
        }
    }
}

nonisolated struct MisureRaggiX: Codable, Equatable, Sendable {
    var grandezza: Double = 100, larghezza: Double = 100, altezza: Double = 100, profondita: Double = 100
    var x: Double = 0, y: Double = 0, z: Double = 0
}

nonisolated struct ScelteRaggiX: Codable, Equatable, Sendable {
    var accesi: Set<StratoRaggiX> = Set(StratoRaggiX.allCases)
    var etichette = true
    var solido = false
    var luce: Double = 45
    var volto: Double = 60
    var sfuma: Double = 17
    var parte: ParteRaggiX = .intera
    var misure = MisureRaggiX()

    /// Le scorciatoie del mockup: Ossa, Cervello, Muscoli, Organi, Tutto.
    static var scorciatoie: [(id: String, titolo: String, strati: Set<StratoRaggiX>)] {
        let ossa: Set<StratoRaggiX> = [.cranio, .scheletro, .mano, .contorno], cervello: Set<StratoRaggiX> = [.cranio, .cervello, .contorno]
        let muscoli: Set<StratoRaggiX> = [.muscoli, .occhi, .contorno], organi: Set<StratoRaggiX> = [.organi, .vasi, .scheletro, .mano, .contorno]
        return [(id: "ossa", titolo: "Ossa", strati: ossa), (id: "cervello", titolo: "Cervello", strati: cervello),
                (id: "muscoli", titolo: "Muscoli", strati: muscoli), (id: "organi", titolo: "Organi", strati: organi),
                (id: "tutto", titolo: "Tutto", strati: Set(StratoRaggiX.allCases))]
    }
}

/// Lo stato che gli Occhi vedono: il modo (SELFIE o CORPO), le righe sotto OCCHI · RAGGI X, il guasto.
final class StatoRaggiX: ObservableObject {
    @Published var modo: ModoRaggiX = .corpo              // 15.0 (30): di base il CORPO (la fotocamera dietro)
    @Published private(set) var righe: [(chiave: String, testo: String)] = [("xr", "RAGGI X · CARICO L'ANATOMIA")]
    /// L'anatomia non si è caricata: gli Occhi lo dicono e spengono i raggi X (come il mockup).
    @Published var guasto = false
    /// Le scelte del pannello, a parte: un cursore che scorre ridisegna il pannello e la vista AR, non tutti gli Occhi.
    let pannello = DatiPannelloRaggiX()

    /// Cambia le righe solo se il testo cambia: il regista le scrive a ogni fotogramma.
    func mostra(_ r: [(chiave: String, testo: String)]) {
        if r.map(\.testo) != righe.map(\.testo) { righe = r }
    }
}

/// Le scelte del pannello e la scheda aperta. 16 dic (il signore: «se chiudo l'app e la riapro lascia le impostazioni di prima:
/// vorrei che si resettasse e lo potessi settare io ogni volta»): non si salvano più, a ogni apertura degli Occhi si riparte da quelle
/// di base (restano finché gli Occhi sono aperti, anche spegnendo e riaccendendo i raggi X).
final class DatiPannelloRaggiX: ObservableObject {
    @Published var scelte = ScelteRaggiX()
    @Published var scheda: SchedaRaggiX = .strati
    @Published var aperto = false                 // 15 dic: parte chiuso (si vede la persona); una scheda lo apre
}

/// Chi può fare cosa: il selfie vuole il tracciamento del viso (fotocamera davanti), il corpo quello dello scheletro (dietro).
enum SupportoRaggiX {
    static var selfie: Bool { !ProcessInfo.processInfo.isiOSAppOnMac && ARFaceTrackingConfiguration.isSupported }
    static var corpo: Bool { !ProcessInfo.processInfo.isiOSAppOnMac && ARBodyTrackingConfiguration.isSupported }
    static var almenoUno: Bool { selfie || corpo }
}

// MARK: - Il modello (letto una volta, fuori dal thread principale)

nonisolated struct StratoIntestX: Decodable, Sendable {
    let nome: String
    let v: Int, t: Int, p: Int, j: Int, i: Int
    let i32: Bool
    let segmenti: [[Int]]?
    /// 16 dic, la mano: per ogni vertice 4 ossa e 4 pesi (byte, i pesi sommano 255)
    let o: Int?
}
/// 16 dic: un osso della mano (17: palmo, 3 del pollice, 3 per dito, avambraccio), dalle giunture `da` → `a` (i nomi di Vision).
nonisolated struct OssoManoIntestX: Decodable, Sendable {
    let n: String
    let da: String, a: String
    let padre: Int
}
nonisolated struct EtichettaManoX: Decodable, Sendable {
    let s: String, t: String
    let p: [Float]
    let o: Int
}
/// 16 dic: la mano completa (destra; la sinistra è allo specchio più `sx`), con le giunture a riposo nel sistema del corpo.
nonisolated struct ManoIntestX: Decodable, Sendable {
    let ossa: [OssoManoIntestX]
    let giunture: [String: [Float]]
    let sx: [Float]
    let etichette: [EtichettaManoX]
}
nonisolated struct EtichettaIntestX: Decodable, Sendable {
    let s: String, t: String
    let p: [Float]
    let j: Int?, g: Int?
}
nonisolated struct IntestRaggiX: Decodable, Sendable {
    let riquadro: [[Float]]
    let strati: [StratoIntestX]
    let etichette: [EtichettaIntestX]
    let perno: [Float]?
    let occhi: [String: [Float]]?
    let collo: [Float]?
    let giunture: [String: [Float]]?
    let segmenti: [String]?
    let mano: ManoIntestX?
}

/// Un pezzo di strato pronto per SceneKit (uno strato intero, un segmento del corpo o un osso della mano): solo i suoi vertici,
/// posizioni e normali (Float32 ×3), il peso della mandibola nel colore del vertice (rosso; SceneKit passa sempre i colori dei
/// vertici allo shader, le coordinate di texture solo se il materiale ha una trama), gli indici rinumerati.
nonisolated struct ParteX: Sendable {
    let nv: Int
    let posizioni: Data, normali: Data, pesi: Data
    let indici: [UInt16]
    /// 16 dic, la mano: 4 ossa per vertice (UInt16) e i loro pesi (Float), per SCNSkinner
    var ossa: Data? = nil
    var pesiOssa: Data? = nil
}

/// Uno strato letto dal file: le normali morbide su tutto lo strato, poi diviso nei suoi pezzi (segmenti o ossa), ognuno coi
/// suoi vertici soli (così la memoria della scheda grafica non si moltiplica per nove).
nonisolated final class StratoProntoX: @unchecked Sendable {
    let info: StratoIntestX
    /// Nell'ordine di `info.segmenti` (corpo), se no uno solo (lo strato intero).
    let parti: [ParteX]

    init?(_ s: StratoIntestX, _ dati: Data, base: Int, lo: [Float], hi: [Float]) {
        let nv = s.v, nt = s.t
        guard !s.i32, nv > 0, nv <= 65536, nt > 0, lo.count == 3, hi.count == 3, base + s.p + nv * 6 <= dati.count,
              base + s.j + nv <= dati.count, base + s.i + nt * 6 <= dati.count, base + (s.o ?? 0) + (s.o == nil ? 0 : nv * 8) <= dati.count
        else { return nil }
        var pos = [SIMD3<Float>](repeating: .zero, count: nv)
        var peso = [Float](repeating: 0, count: nv)
        var ind = [UInt16](repeating: 0, count: nt * 3)
        let k = SIMD3<Float>((hi[0] - lo[0]) / 65535, (hi[1] - lo[1]) / 65535, (hi[2] - lo[2]) / 65535)
        let l0 = SIMD3<Float>(lo[0], lo[1], lo[2])
        dati.withUnsafeBytes { (b: UnsafeRawBufferPointer) in
            for v in 0..<nv {
                let o = base + s.p + v * 6
                let q = SIMD3<Float>(Float(b.loadUnaligned(fromByteOffset: o, as: UInt16.self).littleEndian),
                                     Float(b.loadUnaligned(fromByteOffset: o + 2, as: UInt16.self).littleEndian),
                                     Float(b.loadUnaligned(fromByteOffset: o + 4, as: UInt16.self).littleEndian))
                pos[v] = l0 + q * k
                peso[v] = Float(b[base + s.j + v]) / 255
            }
            for x in 0..<(nt * 3) { ind[x] = b.loadUnaligned(fromByteOffset: base + s.i + x * 2, as: UInt16.self).littleEndian }
        }
        // 16 dic, la mano: le 4 ossa e i 4 pesi di ogni vertice
        var ossaV = [UInt16](), pesiV = [Float]()
        if let o = s.o {
            ossaV = [UInt16](repeating: 0, count: nv * 4); pesiV = [Float](repeating: 0, count: nv * 4)
            dati.withUnsafeBytes { (b: UnsafeRawBufferPointer) in
                for v in 0..<nv {
                    for h in 0..<4 {
                        ossaV[v * 4 + h] = UInt16(b[base + o + v * 8 + h])
                        pesiV[v * 4 + h] = Float(b[base + o + v * 8 + 4 + h]) / 255
                    }
                }
            }
        }
        let conOssa = !ossaV.isEmpty
        var nor = [SIMD3<Float>](repeating: .zero, count: nv)
        for t in 0..<nt {
            let a = Int(ind[t * 3]), c = Int(ind[t * 3 + 1]), d = Int(ind[t * 3 + 2])
            guard a < nv, c < nv, d < nv else { return nil }
            let n = simd_cross(pos[c] - pos[a], pos[d] - pos[a])      // lunga quanto il doppio dell'area: pesa da sola
            nor[a] += n; nor[c] += n; nor[d] += n
        }
        for v in 0..<nv { let l = simd_length(nor[v]); nor[v] = l > 0 ? nor[v] / l : SIMD3<Float>(0, 1, 0) }
        // i pezzi: [t0, nt] per segmento o per osso; senza pezzi lo strato intero
        let tagli: [(Int, Int)]
        if let g = s.segmenti {
            tagli = g.map { $0.count == 3 ? ($0[1], $0[2]) : (0, 0) }
        } else {
            tagli = [(0, nt)]
        }
        var parti: [ParteX] = []
        var mappa = [Int32](repeating: -1, count: nv)
        for (t0, n) in tagli {
            guard t0 >= 0, n >= 0, t0 + n <= nt else { return nil }
            var fp: [Float] = [], fn: [Float] = [], fw: [Float] = [], fi: [UInt16] = [], fo: [UInt16] = [], fx: [Float] = []
            var usati: [Int] = []
            fi.reserveCapacity(n * 3)
            let stima = min(nv, n * 3)
            fp.reserveCapacity(stima * 3); fn.reserveCapacity(stima * 3); fw.reserveCapacity(stima * 4); usati.reserveCapacity(stima)
            for x in (t0 * 3)..<((t0 + n) * 3) {
                let v = Int(ind[x])
                if mappa[v] < 0 {
                    mappa[v] = Int32(usati.count); usati.append(v)
                    let q = pos[v], m = nor[v]
                    fp.append(q.x); fp.append(q.y); fp.append(q.z)
                    fn.append(m.x); fn.append(m.y); fn.append(m.z)
                    fw.append(peso[v]); fw.append(0); fw.append(0); fw.append(1)
                    if conOssa { for h in 0..<4 { fo.append(ossaV[v * 4 + h]); fx.append(pesiV[v * 4 + h]) } }
                }
                fi.append(UInt16(mappa[v]))
            }
            for v in usati { mappa[v] = -1 }
            parti.append(ParteX(nv: usati.count, posizioni: fp.withUnsafeBytes { Data($0) }, normali: fn.withUnsafeBytes { Data($0) },
                                pesi: fw.withUnsafeBytes { Data($0) }, indici: fi,
                                ossa: conOssa ? fo.withUnsafeBytes { Data($0) } : nil, pesiOssa: conOssa ? fx.withUnsafeBytes { Data($0) } : nil))
        }
        info = s
        self.parti = parti
    }
}

nonisolated final class ModelloRaggiX: @unchecked Sendable {
    let intest: IntestRaggiX
    let strati: [String: StratoProntoX]

    private init(intest: IntestRaggiX, strati: [String: StratoProntoX]) { self.intest = intest; self.strati = strati }

    /// `xray-testa` o `xray-corpo`: DEFLATE grezzo; dentro 'XRA1', la lunghezza dell'intestazione, l'intestazione JSON e i blocchi.
    static func carica(_ nome: String) -> ModelloRaggiX? {
        guard let url = Bundle.main.url(forResource: nome, withExtension: "bin"),
              let compresso = try? Data(contentsOf: url),
              let aperto = try? (compresso as NSData).decompressed(using: .zlib) else { return nil }
        let dati = aperto as Data
        guard dati.count > 8, dati.prefix(4) == Data("XRA1".utf8) else { return nil }
        let n = Int(dati.withUnsafeBytes { $0.loadUnaligned(fromByteOffset: 4, as: UInt32.self).littleEndian })
        guard n > 0, 8 + n <= dati.count, let intest = try? JSONDecoder().decode(IntestRaggiX.self, from: dati.subdata(in: 8..<(8 + n))),
              intest.riquadro.count == 2 else { return nil }
        var strati: [String: StratoProntoX] = [:]
        for s in intest.strati {
            guard let p = StratoProntoX(s, dati, base: 8 + n, lo: intest.riquadro[0], hi: intest.riquadro[1]) else { return nil }
            strati[s.nome] = p
        }
        return ModelloRaggiX(intest: intest, strati: strati)
    }
}

/// I due modelli, letti la prima volta che si accendono i raggi X e poi tenuti (3,4 MB compressi). 16 dic: e i due leggeri (circa un
/// quarto dei triangoli, 0,9 MB) per le altre persone, letti solo quando ne compare una.
enum ArchivioRaggiX {
    private static var pronti: (testa: ModelloRaggiX, corpo: ModelloRaggiX)?
    private static var inCorso: Task<(testa: ModelloRaggiX, corpo: ModelloRaggiX)?, Never>?
    private static var leggeriPronti: (testa: ModelloRaggiX, corpo: ModelloRaggiX)?
    private static var leggeriInCorso: Task<(testa: ModelloRaggiX, corpo: ModelloRaggiX)?, Never>?

    static func leggeri() async -> (testa: ModelloRaggiX, corpo: ModelloRaggiX)? {
        if let leggeriPronti { return leggeriPronti }
        if let leggeriInCorso { return await leggeriInCorso.value }
        let t = Task.detached(priority: .utility) { () -> (testa: ModelloRaggiX, corpo: ModelloRaggiX)? in
            guard let a = ModelloRaggiX.carica("xray-testa-leggera"), let b = ModelloRaggiX.carica("xray-corpo-leggero") else { return nil }
            return (a, b)
        }
        leggeriInCorso = t
        let r = await t.value
        leggeriPronti = r; leggeriInCorso = nil
        return r
    }

    static func modelli() async -> (testa: ModelloRaggiX, corpo: ModelloRaggiX)? {
        if let pronti { return pronti }
        if let inCorso { return await inCorso.value }
        let t = Task.detached(priority: .userInitiated) { () -> (testa: ModelloRaggiX, corpo: ModelloRaggiX)? in
            guard let a = ModelloRaggiX.carica("xray-testa"), let b = ModelloRaggiX.carica("xray-corpo") else { return nil }
            return (a, b)
        }
        inCorso = t
        let r = await t.value
        pronti = r; inCorso = nil
        return r
    }
}

// MARK: - I materiali (shader di SceneKit in Metal, come l'ologramma dell'Organismo)

enum MaterialiRaggiX {
    /// La mandibola: i vertici col peso (il rosso del colore del vertice) ruotano attorno al perno, sull'asse x (solo la testa).
    static let mandibola = """
    #pragma arguments
    float4 xrMandibola;
    #pragma body
    float xrW = _geometry.color.r;
    if (xrW > 0.0f) {
        float xrA = xrMandibola.w * xrW;
        float xrC = cos(xrA);
        float xrS = sin(xrA);
        float3 xrP = _geometry.position.xyz - xrMandibola.xyz;
        _geometry.position.xyz = float3(xrP.x, xrP.y * xrC - xrP.z * xrS, xrP.y * xrS + xrP.z * xrC) + xrMandibola.xyz;
        float3 xrN = _geometry.normal;
        _geometry.normal = float3(xrN.x, xrN.y * xrC - xrN.z * xrS, xrN.y * xrS + xrN.z * xrC);
    }
    """
    private static let argomenti = """
    #pragma arguments
    float4 xrColore;
    float4 xrForma;
    float4 xrOvale;
    float4 xrLente;
    float4 xrPiano;
    float4 xrOpzioni;
    float4 xrTaglio;
    """
    /// L'ovale della testa sfumato ai bordi (xrForma.w = 1, solo la testa) e la lente, sullo schermo (coordinate normalizzate);
    /// la metà spenta col piano, nel mondo (xrOpzioni.x = 1). 15.0 (32): il busto tagliato (xrTaglio, vedi PersonaRaggiX.taglio):
    /// sotto il piano la persona sfuma nel buio in 8 cm.
    private static let maschera = """
    float4 xrClip = scn_frame.projectionTransform * float4(_surface.position, 1.0f);
    float2 xrNdc = xrClip.xy / xrClip.w;
    float xrM = 1.0f;
    if (xrForma.w > 0.5f) {
        float2 xrQ = (xrNdc - xrOvale.xy) / xrOvale.zw;
        xrM = 1.0f - smoothstep(1.0f - xrOpzioni.y, 1.0f, length(xrQ));
    }
    if (xrLente.z > 0.0f) {
        float2 xrL = (xrNdc - xrLente.xy) / xrLente.zw;
        xrM = xrM * (1.0f - smoothstep(0.9f, 1.0f, length(xrL)));
    }
    if (xrOpzioni.x > 0.5f) {
        float4 xrMondo = scn_frame.inverseViewTransform * float4(_surface.position, 1.0f);
        if (dot(xrMondo.xyz, xrPiano.xyz) + xrPiano.w < 0.0f) {
            discard_fragment();
        }
    }
    if (dot(xrTaglio.xyz, xrTaglio.xyz) > 0.5f) {
        float4 xrSotto = scn_frame.inverseViewTransform * float4(_surface.position, 1.0f);
        xrM = xrM * saturate((dot(xrSotto.xyz, xrTaglio.xyz) + xrTaglio.w) * 12.5f);
    }
    """
    /// I raggi X: il bordo che brilla (fresnel), additivo, senza profondità. Il colore come nel mockup, portato in lineare.
    static let raggi = """
    \(argomenti)
    #pragma transparent
    #pragma body
    \(maschera)
    float xrF = 1.0f - abs(dot(normalize(_surface.normal), normalize(_surface.view)));
    float3 xrCol = xrColore.rgb * (xrForma.x + xrForma.y * pow(max(xrF, 0.0001f), xrForma.z)) * xrColore.w * xrM;
    xrCol = pow(saturate(xrCol), float3(2.2f));
    _output.color = float4(xrCol, 1.0f);
    """
    /// Il solido: luce di chiave e di riempimento, un filo di riflesso, solo dentro l'ovale e la lente. Pieno (alfa 1) ma disegnato
    /// coi trasparenti, così viene dopo il velo del VOLTO (renderingOrder 10 → 20) e il velo non lo scurisce.
    static let solido = """
    \(argomenti)
    #pragma transparent
    #pragma body
    \(maschera)
    if (xrM < 0.5f) {
        discard_fragment();
    }
    float3 xrN = normalize(_surface.normal);
    float3 xrV = normalize(_surface.view);
    if (dot(xrN, xrV) < 0.0f) {
        xrN = -xrN;
    }
    float3 xrL1 = normalize(float3(-0.45f, 0.4f, 0.8f));
    float3 xrL2 = normalize(float3(0.75f, 0.1f, 0.35f));
    float xrD1 = max(dot(xrN, xrL1), 0.0f);
    float xrD2 = max(dot(xrN, xrL2), 0.0f);
    float xrNV = max(dot(xrN, xrV), 0.0f);
    float xrSp = pow(max(dot(xrN, normalize(xrL1 + xrV)), 0.0f), 26.0f) * 0.3f;
    float3 xrCol = xrColore.rgb * (0.2f + 0.82f * xrD1 + 0.22f * xrD2) * xrColore.w + float3(1.0f, 0.9f, 0.82f) * xrSp + xrColore.rgb * pow(1.0f - xrNV, 2.0f) * 0.22f;
    xrCol = pow(saturate(xrCol), float3(2.2f));
    _output.color = float4(xrCol, 1.0f);
    """
    /// Il velo sul viso vero (VOLTO): scurisce dentro, lascia i bordi.
    static let velo = """
    \(argomenti)
    #pragma transparent
    #pragma body
    \(maschera)
    float xrNV = abs(dot(normalize(_surface.normal), normalize(_surface.view)));
    float xrA = xrColore.w * xrM * smoothstep(0.04f, 0.42f, xrNV);
    _output.color = float4(0.0f, 0.0f, 0.0f, xrA);
    """
    /// 15.0 (32): il velo sotto le persone (corpo, testa, mani), da un lato solo. La pelle del modello è un guscio chiuso (fuori e
    /// dentro a 2 mm, girato bene): dai due lati ogni punto della persona passava 4 volte, da un lato 2, metà del lavoro per la scheda
    /// grafica (SELFIE 417–475 immagini su 600 nella 31, 538–591 nella 30 senza velo). Lo stesso scuro di prima con la metà delle
    /// passate: 1 − (1 − a)² = a·(2 − a) per passata (provato in tools/xray/prova_mani.py, sezione 11: entro lo 0,8%).
    static let veloPersona = """
    \(argomenti)
    #pragma transparent
    #pragma body
    \(maschera)
    float xrNV = abs(dot(normalize(_surface.normal), normalize(_surface.view)));
    float xrA = xrColore.w * xrM * smoothstep(0.04f, 0.42f, xrNV);
    xrA = xrA * (2.0f - xrA);
    _output.color = float4(0.0f, 0.0f, 0.0f, xrA);
    """

    static func rgb(_ hex: UInt32) -> SIMD3<Float> {
        SIMD3(Float((hex >> 16) & 255) / 255, Float((hex >> 8) & 255) / 255, Float(hex & 255) / 255)
    }

    static func nuovo(_ tipo: String, conMandibola: Bool) -> SCNMaterial {
        let m = SCNMaterial()
        m.lightingModel = .constant
        m.isDoubleSided = true
        var mod: [SCNShaderModifierEntryPoint: String] = [:]
        if conMandibola { mod[.geometry] = mandibola }
        switch tipo {
        case "raggi":
            m.blendMode = .add
            m.writesToDepthBuffer = false
            m.readsFromDepthBuffer = false
            mod[.fragment] = raggi
        case "velo":
            m.blendMode = .alpha
            m.writesToDepthBuffer = false
            m.readsFromDepthBuffer = false
            mod[.fragment] = velo
        case "veloPersona":                                   // 15.0 (32): da un lato solo (vedi `veloPersona`)
            m.isDoubleSided = false
            m.cullMode = .back
            m.blendMode = .alpha
            m.writesToDepthBuffer = false
            m.readsFromDepthBuffer = false
            mod[.fragment] = veloPersona
        default:
            m.blendMode = .alpha
            m.writesToDepthBuffer = true
            m.readsFromDepthBuffer = true
            mod[.fragment] = solido
        }
        m.shaderModifiers = mod
        if conMandibola { imposta(m, "xrMandibola", SIMD4<Float>(0, 0, 0, 0)) }
        imposta(m, "xrColore", SIMD4<Float>(1, 1, 1, 1))
        imposta(m, "xrForma", SIMD4<Float>(0, 1, 2, 0))
        imposta(m, "xrOvale", SIMD4<Float>(0, 0, 1, 1))
        imposta(m, "xrLente", SIMD4<Float>(0, 0, 0, 1))
        imposta(m, "xrPiano", SIMD4<Float>(1, 0, 0, 0))
        imposta(m, "xrOpzioni", SIMD4<Float>(0, 0.14, 0, 0))
        imposta(m, "xrTaglio", SIMD4<Float>(0, 0, 0, 0))
        return m
    }

    static func imposta(_ m: SCNMaterial, _ chiave: String, _ v: SIMD4<Float>) {
        m.setValue(NSValue(scnVector4: SCNVector4(v.x, v.y, v.z, v.w)), forKey: chiave)
    }
}

// MARK: - I nomi sopra la ripresa

/// I nomi anatomici in due colonne ai lati, con la riga fino al punto (come il mockup), e l'anello della lente. Sono livelli (testo,
/// fondino, riga, punto) che a ogni fotogramma si spostano soltanto: niente ridisegno dello schermo intero 60 volte al secondo.
final class TelaRaggiX: UIView {
    struct Voce { let testo: String; let colore: UInt32; let punto: CGPoint }
    var cima: CGFloat = 100
    var fondo: CGFloat = 600

    private final class Etichetta {
        let testo = CATextLayer(), fondino = CALayer(), riga = CAShapeLayer(), punto = CALayer()
        var scritto = "", colore: UInt32 = 0
        var livelli: [CALayer] { [riga, punto, fondino, testo] }
    }
    private var etichette: [Etichetta] = []
    private let anello = CAShapeLayer()
    private let carattere = UIFont.monospacedSystemFont(ofSize: 8.5, weight: .semibold)
    private var larghezze: [String: CGFloat] = [:]

    override init(frame: CGRect) {
        super.init(frame: frame)
        isOpaque = false; backgroundColor = .clear; isUserInteractionEnabled = false
        anello.fillColor = nil
        anello.strokeColor = UIColor(red: 0.282, green: 0.886, blue: 0.91, alpha: 0.75).cgColor
        anello.lineWidth = 1
        anello.isHidden = true
        layer.addSublayer(anello)
    }
    required init?(coder: NSCoder) { fatalError("init(coder:) non usato") }

    static func colore(_ c: UInt32, alfa: CGFloat = 1) -> UIColor {
        UIColor(red: CGFloat((c >> 16) & 255) / 255, green: CGFloat((c >> 8) & 255) / 255, blue: CGFloat(c & 255) / 255, alpha: alfa)
    }

    private func larghezza(_ t: String) -> CGFloat {
        if let w = larghezze[t] { return w }
        let w = ceil((t as NSString).size(withAttributes: [.font: carattere]).width)
        larghezze[t] = w
        return w
    }

    private func etichetta(_ i: Int) -> Etichetta {
        while etichette.count <= i {
            let e = Etichetta()
            e.riga.fillColor = nil
            e.riga.lineWidth = 0.7
            e.punto.cornerRadius = 1.8
            e.fondino.backgroundColor = UIColor.black.withAlphaComponent(0.45).cgColor
            e.testo.font = carattere
            e.testo.fontSize = carattere.pointSize
            e.testo.alignmentMode = .left
            e.testo.contentsScale = max(1, traitCollection.displayScale)
            for l in e.livelli { layer.addSublayer(l) }
            etichette.append(e)
        }
        return etichette[i]
    }

    /// Le colonne come il mockup: metà dei nomi a sinistra e metà a destra (per x), in ordine di altezza, a 14 punti l'uno
    /// dall'altro, fra la testata (`cima`) e il pannello (`fondo`).
    func mostra(_ voci: [Voce], lente: (centro: CGPoint, raggio: CGFloat)?) {
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        defer { CATransaction.commit() }
        if let l = lente {
            anello.path = UIBezierPath(ovalIn: CGRect(x: l.centro.x - l.raggio, y: l.centro.y - l.raggio, width: l.raggio * 2, height: l.raggio * 2)).cgPath
            anello.isHidden = false
        } else {
            anello.isHidden = true
        }
        let W = bounds.width
        let ordinate = voci.sorted { $0.punto.x < $1.punto.x }
        let meta = (voci.count + 1) / 2
        var usate = 0
        for sinistra in [true, false] {
            let colonna = (sinistra ? Array(ordinate.prefix(meta)) : Array(ordinate.dropFirst(meta))).sorted { $0.punto.y < $1.punto.y }
            guard !colonna.isEmpty else { continue }
            var ys = colonna.map { $0.punto.y }
            var ultimo = cima - 6
            for i in ys.indices { ys[i] = max(ys[i], ultimo + 14); ultimo = ys[i] }
            var sotto = fondo + 8
            for i in ys.indices.reversed() { ys[i] = min(ys[i], sotto - 14); sotto = ys[i] }
            for (i, v) in colonna.enumerated() {
                let e = etichetta(usate)
                usate += 1
                let testo = v.testo.uppercased()
                let tw = larghezza(testo)
                if e.scritto != testo { e.testo.string = testo; e.scritto = testo }
                if e.colore != v.colore || e.riga.strokeColor == nil {
                    e.colore = v.colore
                    e.testo.foregroundColor = Self.colore(v.colore).cgColor
                    e.punto.backgroundColor = Self.colore(v.colore).cgColor
                    e.riga.strokeColor = Self.colore(v.colore, alfa: 0.6).cgColor
                }
                let bx: CGFloat = sinistra ? 10 : W - 10
                let ex = sinistra ? bx + tw + 6 : bx - tw - 6
                let percorso = CGMutablePath()
                percorso.move(to: v.punto)
                percorso.addLine(to: CGPoint(x: ex + (sinistra ? 10 : -10), y: ys[i]))
                percorso.addLine(to: CGPoint(x: ex, y: ys[i]))
                e.riga.path = percorso
                e.punto.frame = CGRect(x: v.punto.x - 1.8, y: v.punto.y - 1.8, width: 3.6, height: 3.6)
                e.fondino.frame = CGRect(x: sinistra ? bx - 3 : bx - tw - 3, y: ys[i] - 6, width: tw + 6, height: 12)
                e.testo.frame = CGRect(x: sinistra ? bx : bx - tw, y: ys[i] + 0.5 - carattere.lineHeight / 2, width: tw + 1, height: ceil(carattere.lineHeight))
                for l in e.livelli where l.isHidden { l.isHidden = false }
            }
        }
        for k in usate..<etichette.count { for l in etichette[k].livelli where !l.isHidden { l.isHidden = true } }
    }
}

// MARK: - La vista: ARKit + SceneKit (sopra la fotocamera degli Occhi, che intanto è spenta: la fotocamera la usa ARKit)

/// 15.0 (23): come `SceneKitConMisura` di Vitals (14.0 (43)): la scena si mette e la sessione AR parte solo quando la vista ha
/// larghezza, altezza e finestra vere (SwiftUI la crea con misura zero; una scena partita subito poteva restare rosa). Dietro
/// (MARK XI) non si ridisegna più: la sessione è ferma e l'ultima immagine resta, senza lavoro per la scheda grafica.
final class ARSCNViewConMisura: ARSCNView {
    var scenaDaMettere: SCNScene?
    /// Chiamata una volta sola, appena la vista ha la sua misura e la sua scena: lì parte la sessione AR.
    var pronta: (() -> Void)?
    var vuoleGirare = true { didSet { if vuoleGirare != oldValue { aggiorna() } } }
    private var messa = false
    private var suonava = false

    override func layoutSubviews() {
        super.layoutSubviews()
        aggiorna()
    }
    override func didMoveToWindow() {
        super.didMoveToWindow()
        aggiorna()
    }
    private func aggiorna() {
        // 15.0 (24) (il signore, 15 dic 21:40: «sì», pezzo 1 della fluidità): la vista 3D si disegna a 2× invece che a 3× (il 56% di
        // pixel in meno da colorare: gli strati trasparenti sono circa 500.000 triangoli); i nomi sono livelli a parte, nitidi.
        if window != nil {
            let voluta = min(2, max(1, traitCollection.displayScale))
            if contentScaleFactor != voluta { contentScaleFactor = voluta }
        }
        if !messa, bounds.width > 1, bounds.height > 1, window != nil, let s = scenaDaMettere {
            scene = s
            messa = true
            let p = pronta
            pronta = nil
            p?()
        }
        let si = messa && vuoleGirare
        if rendersContinuously != si { rendersContinuously = si }
        if !si, messa, isPlaying { suonava = true; isPlaying = false } else if si, suonava { suonava = false; isPlaying = true }
    }
}

/// 15.0 (24) · pezzo 1 della fluidità degli X-RAY (il signore, 15 dic 21:40: «sì, 1 → 2 → 3»): prima si misura. Le immagini che la
/// vista 3D disegna davvero (le conta il filo di SceneKit, non l'app): quante, e il buco più lungo tra due. 60 al secondo = nessuna persa.
nonisolated final class DisegniRaggiX: NSObject, ARSCNViewDelegate, @unchecked Sendable {
    private let chiave = NSLock()
    private var quante = 0
    private var ultimo: CFTimeInterval = 0
    private var buco: CFTimeInterval = 0

    func renderer(_ renderer: any SCNSceneRenderer, didRenderScene scene: SCNScene, atTime time: TimeInterval) {
        let ora = CACurrentMediaTime()
        chiave.lock()
        if ultimo > 0 { buco = max(buco, ora - ultimo) }
        ultimo = ora
        quante += 1
        chiave.unlock()
    }

    /// Quante dall'ultima lettura e il buco più lungo; poi da capo. `daCapo`: anche il buco a cavallo non conta (finestra nuova).
    func leggi(daCapo: Bool = false) -> (quante: Int, buco: CFTimeInterval) {
        chiave.lock()
        defer { chiave.unlock() }
        let r = (quante: quante, buco: buco)
        quante = 0
        buco = 0
        if daCapo { ultimo = 0 }
        return r
    }
}

struct VistaRaggiX: UIViewRepresentable {
    /// Lo stato (le righe) e il modo, passato come valore: un modo nuovo arriva sempre qui (updateUIView), non solo se gli Occhi
    /// ridisegnano la vista. Le scelte del pannello si osservano qui.
    let stato: StatoRaggiX
    let modo: ModoRaggiX
    @ObservedObject var dati: DatiPannelloRaggiX
    /// La fascia libera per i nomi (in coordinate dello schermo): sotto la testata, sopra il pannello.
    var cima: CGFloat
    var fondo: CGFloat

    func makeCoordinator() -> RegistaRaggiX { RegistaRaggiX(stato: stato) }

    func makeUIView(context: Context) -> UIView {
        let c = UIView(frame: .zero)
        c.backgroundColor = .black
        let v = ARSCNViewConMisura(frame: .zero)
        v.automaticallyUpdatesLighting = false
        v.rendersCameraGrain = false
        v.rendersMotionBlur = false
        v.antialiasingMode = .multisampling4X                 // i bordi più lisci (il signore, 15 dic: «più lisci possibili»)
        v.preferredFramesPerSecond = 60                       // la fotocamera di ARKit dà 60 immagini al secondo
        v.translatesAutoresizingMaskIntoConstraints = false
        let t = TelaRaggiX(frame: .zero)
        t.translatesAutoresizingMaskIntoConstraints = false
        c.addSubview(v); c.addSubview(t)
        for x in [v, t] as [UIView] {
            NSLayoutConstraint.activate([x.leadingAnchor.constraint(equalTo: c.leadingAnchor), x.trailingAnchor.constraint(equalTo: c.trailingAnchor),
                                         x.topAnchor.constraint(equalTo: c.topAnchor), x.bottomAnchor.constraint(equalTo: c.bottomAnchor)])
        }
        let r = context.coordinator
        r.vista = v; r.tela = t
        r.inPausa = context.environment.sezioneDietro
        v.vuoleGirare = !r.inPausa
        v.session.delegate = r
        v.delegate = r.disegni                                // pezzo 1: le immagini disegnate (la misura)
        v.addGestureRecognizer(UIPanGestureRecognizer(target: r, action: #selector(RegistaRaggiX.trascina(_:))))
        r.avvia()
        v.scenaDaMettere = r.scena
        v.pronta = { [weak r] in r?.vistaPronta() }
        return c
    }

    func updateUIView(_ c: UIView, context: Context) {
        let r = context.coordinator
        r.tela?.cima = cima
        r.tela?.fondo = fondo
        r.aggiornaScelte(dati.scelte)
        r.cambiaModo(modo)
        let dietro = context.environment.sezioneDietro                   // MARK XI: dietro la sessione AR si ferma, davanti riprende
        if dietro != r.inPausa { r.pausa(dietro) }
    }

    static func dismantleUIView(_ c: UIView, coordinator: RegistaRaggiX) { coordinator.ferma() }
}

/// Vision: le mani (21 punti) e le persone (i punti del corpo e della testa), nelle coordinate dell'immagine grezza della fotocamera,
/// normalizzate (0…1, origine in alto a sinistra).
nonisolated enum VisioneRaggiX {
    static var nomi: [(VNHumanHandPoseObservation.JointName, String)] {
        [(.wrist, "wrist"), (.thumbCMC, "thumbCMC"), (.thumbMP, "thumbMP"), (.thumbIP, "thumbIP"), (.thumbTip, "thumbTip"),
         (.indexMCP, "indexMCP"), (.indexPIP, "indexPIP"), (.indexDIP, "indexDIP"), (.indexTip, "indexTip"),
         (.middleMCP, "middleMCP"), (.middlePIP, "middlePIP"), (.middleDIP, "middleDIP"), (.middleTip, "middleTip"),
         (.ringMCP, "ringMCP"), (.ringPIP, "ringPIP"), (.ringDIP, "ringDIP"), (.ringTip, "ringTip"),
         (.littleMCP, "littleMCP"), (.littlePIP, "littlePIP"), (.littleDIP, "littleDIP"), (.littleTip, "littleTip")]
    }

    /// I punti del corpo che muovono i segmenti (gli stessi nomi delle giunture del CORPO) e, 16 dic, quelli della testa (le altre persone).
    static var nomiCorpo: [(VNHumanBodyPoseObservation.JointName, String)] {
        [(.root, "bacino"), (.neck, "collo"), (.leftShoulder, "spalla_sx"), (.rightShoulder, "spalla_dx"),
         (.leftElbow, "gomito_sx"), (.rightElbow, "gomito_dx"), (.leftWrist, "polso_sx"), (.rightWrist, "polso_dx"),
         (.leftHip, "anca_sx"), (.rightHip, "anca_dx"), (.leftKnee, "ginocchio_sx"), (.rightKnee, "ginocchio_dx"),
         (.leftAnkle, "caviglia_sx"), (.rightAnkle, "caviglia_dx"),
         (.nose, "naso"), (.leftEye, "occhio_sx"), (.rightEye, "occhio_dx"), (.leftEar, "orecchio_sx"), (.rightEar, "orecchio_dx")]
    }

    /// `davanti`: la fotocamera del selfie. Vision guarda l'immagine raddrizzata: col selfie `.leftMirrored` (EXIF 5, la trasposta),
    /// dietro `.right` (EXIF 6, girata di un quarto in senso orario); la sua origine è in basso a sinistra. Si torna all'immagine grezza
    /// esatta: davanti x = 1 − y, y = x; dietro x = 1 − y, y = 1 − x.
    private static func grezzo(_ p: CGPoint, davanti: Bool) -> SIMD2<Float> {
        davanti ? SIMD2<Float>(Float(1 - p.y), Float(p.x)) : SIMD2<Float>(Float(1 - p.y), Float(1 - p.x))
    }

    /// 15.0 (27): le mani da sole (prima insieme al corpo, che le rallentava), fino a `quante`.
    static func mani(_ immagine: CVPixelBuffer, davanti: Bool, quante: Int) -> [[String: SIMD2<Float>]] {
        let r = VNDetectHumanHandPoseRequest()
        r.maximumHandCount = max(1, quante)
        let h = VNImageRequestHandler(cvPixelBuffer: immagine, orientation: davanti ? .leftMirrored : .right, options: [:])
        do { try h.perform([r]) } catch { return [] }
        var esito: [[String: SIMD2<Float>]] = []
        for o in (r.results ?? []).prefix(max(1, quante)) {
            guard let pp = try? o.recognizedPoints(.all) else { continue }
            var punti: [String: SIMD2<Float>] = [:]
            for (k, n) in nomi { if let q = pp[k], q.confidence > 0.3 { punti[n] = grezzo(q.location, davanti: davanti) } }
            if punti.count >= 6 { esito.append(punti) }
        }
        return esito
    }

    /// Tutte le persone, una per persona.
    static func persone(_ immagine: CVPixelBuffer, davanti: Bool) -> [[String: SIMD2<Float>]] {
        let r = VNDetectHumanBodyPoseRequest()
        let h = VNImageRequestHandler(cvPixelBuffer: immagine, orientation: davanti ? .leftMirrored : .right, options: [:])
        do { try h.perform([r]) } catch { return [] }
        var esito: [[String: SIMD2<Float>]] = []
        for o in r.results ?? [] {
            guard let pp = try? o.recognizedPoints(.all) else { continue }
            var punti: [String: SIMD2<Float>] = [:]
            for (k, n) in nomiCorpo { if let q = pp[k], q.confidence > 0.3 { punti[n] = grezzo(q.location, davanti: davanti) } }
            if punti.count >= 3 { esito.append(punti) }
        }
        return esito
    }
}

// MARK: - Le cornici e le pose (calcoli puri, provati in tools/xray/prova_mani.py)

/// Una cornice: origine e tre assi, per portare il modello sulla persona.
nonisolated struct CorniceX {
    let o: SIMD3<Float>, x: SIMD3<Float>, y: SIMD3<Float>, z: SIMD3<Float>
    func matrice(scala s: Float) -> simd_float4x4 {
        simd_float4x4(columns: (SIMD4(x * s, 0), SIMD4(y * s, 0), SIMD4(z * s, 0), SIMD4(o, 1)))
    }
}

nonisolated enum PoseRaggiX {
    /// Una cornice da due punti (l'asse lungo) e un riferimento: `laterale` (verso la sinistra della persona) o `avanti`.
    /// `verso` = 1: l'asse y va dal primo punto al secondo (busto, testa, mano); −1 (gli arti): dal secondo al primo, così col
    /// braccio giù y punta in su, come nel modello.
    static func cornice(_ a: SIMD3<Float>, _ b: SIMD3<Float>, laterale: SIMD3<Float>?, avanti: SIMD3<Float>? = nil, verso: Float = -1) -> CorniceX? {
        let d = (b - a) * verso
        guard simd_length(d) > 0.001 else { return nil }
        let y = simd_normalize(d)
        var x: SIMD3<Float>
        if let l = laterale {
            x = l - y * simd_dot(l, y)
        } else {
            x = simd_cross(y, avanti ?? SIMD3<Float>(0, 0, 1))
            if simd_length(x) < 0.05 { x = simd_cross(y, SIMD3<Float>(0, 1, 0)) }
        }
        guard simd_length(x) > 0.0001 else { return nil }
        x = simd_normalize(x)
        return CorniceX(o: a, x: x, y: y, z: simd_cross(x, y))
    }

    static func punto(_ M: simd_float4x4, _ p: SIMD3<Float>) -> SIMD3<Float> {
        let q = M * SIMD4<Float>(p.x, p.y, p.z, 1)
        return SIMD3<Float>(q.x, q.y, q.z)
    }

    /// L'asse `i` (0 x, 1 y, 2 z) di una matrice, lungo 1.
    static func asse(_ M: simd_float4x4, _ i: Int) -> SIMD3<Float> {
        let c = i == 0 ? M.columns.0 : (i == 1 ? M.columns.1 : M.columns.2)
        let v = SIMD3<Float>(c.x, c.y, c.z)
        let l = simd_length(v)
        return l > 0.000001 ? v / l : v
    }

    static func traslazione(_ v: SIMD3<Float>) -> simd_float4x4 {
        var m = matrix_identity_float4x4
        m.columns.3 = SIMD4<Float>(v.x, v.y, v.z, 1)
        return m
    }

    /// Il gomito tra la spalla e il polso, con le due ossa lunghe `lu` (braccio) e `lf` (avambraccio), piegato dalla parte di `polo`.
    /// Se il polso è troppo lontano il braccio è teso; se è troppo vicino, piegato del tutto.
    static func gomito(spalla S: SIMD3<Float>, polso W: SIMD3<Float>, lu: Float, lf: Float, polo: SIMD3<Float>) -> SIMD3<Float> {
        let d = W - S
        let D0 = simd_length(d)
        let u = D0 > 0.00001 ? d / D0 : SIMD3<Float>(0, -1, 0)
        let D = min(max(D0, abs(lu - lf) + 0.001), lu + lf - 0.001)
        let a = (lu * lu - lf * lf + D * D) / (2 * D)
        let h = max(0, lu * lu - a * a).squareRoot()
        var p = polo - u * simd_dot(polo, u)
        if simd_length(p) < 0.0001 { p = simd_cross(u, SIMD3<Float>(1, 0, 0)) }
        if simd_length(p) < 0.0001 { p = simd_cross(u, SIMD3<Float>(0, 0, 1)) }
        return S + u * a + simd_normalize(p) * h
    }

    /// Sul raggio della fotocamera (da `C`, direzione `u` lunga 1) il punto a distanza `L` da `P`: dei due, quello verso la fotocamera
    /// se `vicino`, se no l'altro; se il raggio non ci arriva, il punto del raggio più vicino a `P`.
    static func sulRaggio(_ C: SIMD3<Float>, _ u: SIMD3<Float>, da P: SIMD3<Float>, lungo L: Float, vicino: Bool) -> SIMD3<Float> {
        let oc = P - C
        let b = simd_dot(u, oc)
        let disc = b * b - (simd_length_squared(oc) - L * L)
        let t = disc < 0 ? b : (vicino ? b - disc.squareRoot() : b + disc.squareRoot())
        return C + u * max(0.01, t)
    }
}

/// 16 dic, 15.0 (27) (il signore: «lagga un bel po'… bisogna renderlo molto molto più fluido»): dove cade un punto sullo schermo, e
/// il punto del mondo dietro un punto dello schermo, coi numeri della fotocamera di ARKit (la proiezione e la vista che usa ARSCNView),
/// senza chiedere niente a SceneKit. Ogni domanda a SceneKit (projectPoint, unprojectPoint, simdConvertPosition) aspettava che finisse
/// di disegnare: nella 26 l'ovale, la lente, la metà e i nomi arrivavano a 220 ms per immagine (jarvis_fotogrammi, «-nomi»). Una
/// volta al secondo si confronta con SceneKit (RegistaRaggiX.aggiornaProiezione): lo specchio del selfie si prende da lì, e se i conti
/// non tornano si torna a chiedere a SceneKit.
/// 15.0 (30) · FLUIDITÀ (il signore, 16 dic: «ammorbidisci ancora… taglia ancora dei frame»): una molla critica (senza rimbalzi) che
/// porta un punto verso la sua meta a ogni immagine, in modo continuo anche quando la meta salta. Il passo è la soluzione esatta della
/// molla (vale con qualsiasi tempo tra un'immagine e l'altra). `w` (1/s): più è alto, più segue svelta (25 → 95% in 0,19 s).
nonisolated struct MollaX: Sendable {
    var posto: SIMD3<Float>
    var velocita = SIMD3<Float>(repeating: 0)
    init(_ p: SIMD3<Float>) { posto = p }
    mutating func verso(_ meta: SIMD3<Float>, w: Float, dt: Float) {
        let e = posto - meta, ex = exp(-w * dt)
        let nuovo = (e + (velocita + w * e) * dt) * ex
        velocita = (velocita - (velocita + w * e) * (w * dt)) * ex
        posto = meta + nuovo
    }
}

/// 15.0 (30) · FLUIDITÀ: le giunture di una persona vista da Vision (circa 15 analisi al secondo, 90–140 ms dopo la foto). Ogni analisi
/// passa dal filtro One Euro (che tiene anche la velocità); a ogni immagine la meta è il punto filtrato più la velocità per il tempo
/// passato dalla foto (fino a 100 ms, solo se si muove davvero) e la molla ci va in modo continuo. Prima: il 35% verso l'ultimo punto a
/// ogni immagine, cioè uno scatto e poi fermo, 15 volte al secondo (prova_mani.py, sezione 7: scatti 2–4 volte meno).
nonisolated struct TracciaX: Sendable {
    private var filtri: [String: (x: SIMD3<Float>, dx: SIMD3<Float>, vista: TimeInterval)] = [:]
    private var molle: [String: MollaX] = [:]
    private var ultimo: TimeInterval = 0

    mutating func azzera() { filtri = [:]; molle = [:]; ultimo = 0 }
    /// La prossima immagine parte dalla meta, senza scie (dopo un tratto senza persona).
    mutating func riparti() { molle = [:]; ultimo = 0 }

    /// Un'analisi nuova: i punti nel mondo e l'ora della foto. 15.0 (30): una giuntura che manca resta 0,3 s (Vision a volte la perde
    /// per un'analisi sola: prima il braccio o la gamba saltava sul busto e tornava, un lampeggio); poi esce.
    mutating func aggiorna(_ punti: [String: SIMD3<Float>], quando t: TimeInterval) {
        var nuovi: [String: (x: SIMD3<Float>, dx: SIMD3<Float>, vista: TimeInterval)] = [:]
        for (k, f) in filtri where punti[k] == nil && t - f.vista < 0.3 { nuovi[k] = f }
        for (k, p) in punti {
            if let f = filtri[k], t > f.vista, t - f.vista < 0.6 {
                let dt = Float(max(0.004, t - f.vista))
                func alfa(_ taglio: Float) -> Float { 1 / (1 + 1 / (2 * Float.pi * taglio * dt)) }
                let dx = f.dx + ((p - f.x) / dt - f.dx) * alfa(1)
                nuovi[k] = (x: f.x + (p - f.x) * alfa(1.2 + 12 * simd_length(dx)), dx: dx, vista: t)
            } else if let f = filtri[k], t <= f.vista {
                nuovi[k] = f
            } else {
                nuovi[k] = (x: p, dx: SIMD3<Float>(repeating: 0), vista: t)
            }
        }
        filtri = nuovi
        molle = molle.filter { nuovi[$0.key] != nil }
    }

    /// Le giunture da disegnare all'ora `t` (l'ora della foto che è sullo schermo).
    mutating func giunture(_ t: TimeInterval) -> [String: SIMD3<Float>] {
        let dt = Float(min(0.1, max(1.0 / 240, ultimo > 0 ? t - ultimo : 1.0 / 60)))
        ultimo = t
        var g: [String: SIMD3<Float>] = [:]
        for (k, f) in filtri {
            let a = Float(min(0.1, max(0, t - f.vista)))
            let quanto = min(1, max(0, (simd_length(f.dx) - 0.05) / 0.10))
            let meta = f.x + f.dx * (a * quanto)
            var m = molle[k] ?? MollaX(meta)
            m.verso(meta, w: 35, dt: dt)
            molle[k] = m
            g[k] = m.posto
        }
        return g
    }
}

/// 15.0 (30) · «la grafica esattamente sopra la figura umana, come un livello sopra perfettamente allineato» (il signore, 17 dic).
/// Un punto visto sullo schermo sta su un raggio che parte dalla fotocamera: dove sia lungo il raggio (più vicino o più lontano) lo
/// schermo non lo dice. Prima braccia e gambe stavano tutte alla stessa distanza (o a quella di ARKit) e, se l'osso così veniva
/// troppo corto o troppo lungo, il segmento si allungava o si accorciava fino al limite (0,75–1,3) e oltre il limite usciva dal punto
/// vero (un braccio che punta verso la fotocamera sporgeva oltre la mano). Ora ogni figlio (gomito, polso, ginocchio, caviglia, occhi)
/// resta esattamente sul suo raggio, cioè dov'è sullo schermo, e va avanti o indietro finché l'osso è lungo come quello del modello:
/// sullo schermo combacia, in 3D ha le proporzioni giuste. Delle due posizioni possibili si tiene quella dell'immagine prima (niente
/// salti avanti e indietro); si passa all'altra solo se ARKit (la distanza vera, nel CORPO) la indica chiaramente per 0,1 s di fila;
/// la prima volta, quella di ARKit, se no verso la fotocamera (o lontano, se la persona è di spalle).
nonisolated enum SollevaX {
    /// Le immagini di fila in cui ARKit deve indicare l'altra posizione (oltre 4 cm più vicina) prima di passarci: 0,1 s a 60 Hz.
    static let cambioDopo = 6

    static let ossa: [(da: String, a: String)] = [("spalla_sx", "gomito_sx"), ("gomito_sx", "polso_sx"), ("spalla_dx", "gomito_dx"),
                                                  ("gomito_dx", "polso_dx"), ("anca_sx", "ginocchio_sx"), ("ginocchio_sx", "caviglia_sx"),
                                                  ("anca_dx", "ginocchio_dx"), ("ginocchio_dx", "caviglia_dx")]

    /// Quanto avanzare lungo il raggio C + u·t perché il punto stia a distanza L da A. Se il raggio passa più lontano di L (l'osso
    /// visto è più lungo di quello del modello) il punto del raggio più vicino ad A. Delle due posizioni: quella più vicina
    /// all'immagine prima (`prima`); se `vicino` (ARKit) indica l'altra, più vicina di oltre 4 cm, per `cambioDopo` immagini di fila
    /// (`contro` le conta), l'altra. Senza l'immagine prima: quella di ARKit, se no verso la fotocamera (`davanti`) o lontano.
    static func sulRaggio(C: SIMD3<Float>, u: SIMD3<Float>, A: SIMD3<Float>, L: Float, vicino: SIMD3<Float>?, prima: SIMD3<Float>?,
                          davanti: Bool, contro: inout Int) -> Float {
        let w = A - C, b = simd_dot(u, w)
        let disc = b * b - (simd_dot(w, w) - L * L)
        guard disc > 0 else { contro = 0; return b }
        let r = disc.squareRoot()
        let t1 = b - r, t2 = b + r
        guard t1 > 0.05 else { contro = 0; return t2 }        // la prima sarebbe dietro la fotocamera
        let p1 = C + u * t1, p2 = C + u * t2
        guard let q = prima else {
            contro = 0
            if let h = vicino { return simd_distance(p1, h) <= simd_distance(p2, h) ? t1 : t2 }
            return davanti ? t1 : t2
        }
        let tieni = simd_distance(p1, q) <= simd_distance(p2, q) ? t1 : t2
        let altra = tieni == t1 ? t2 : t1
        guard let h = vicino else { contro = 0; return tieni }
        if simd_distance(C + u * altra, h) + 0.04 < simd_distance(C + u * tieni, h) { contro += 1 } else { contro = 0 }
        guard contro >= cambioDopo else { return tieni }
        contro = 0
        return altra
    }

    /// Le giunture con braccia e gambe lunghe come il modello (`lunghezza`), ognuna nello stesso posto sullo schermo.
    static func solleva(_ P: [String: SIMD3<Float>], camera C: SIMD3<Float>, lunghezza: (String, String) -> Float,
                        vicino: [String: SIMD3<Float>], prima: [String: SIMD3<Float>], davanti: Bool,
                        contro: inout [String: Int]) -> [String: SIMD3<Float>] {
        var Q = P
        for o in ossa {
            guard let A = Q[o.da], let B = P[o.a] else { continue }
            let L = lunghezza(o.da, o.a)
            let v = B - C, lu = simd_length(v)
            guard L > 0.01, lu > 0.0001 else { continue }
            let u = v / lu
            var n = contro[o.a] ?? 0
            let t = sulRaggio(C: C, u: u, A: A, L: L, vicino: vicino[o.a], prima: prima[o.a], davanti: davanti, contro: &n)
            contro[o.a] = n
            if t > 0.05 { Q[o.a] = C + u * t }
        }
        return Q
    }

    /// Gli occhi: il loro centro a distanza L da A (il collo del busto), ognuno sul suo raggio (si avvicinano o allontanano insieme).
    static func occhi(_ P: inout [String: SIMD3<Float>], camera C: SIMD3<Float>, da A: SIMD3<Float>, L: Float,
                      vicino: SIMD3<Float>?, prima: SIMD3<Float>?, davanti: Bool, contro: inout [String: Int]) {
        guard let eS = P["occhio_sx"], let eD = P["occhio_dx"] else { return }
        let m = (eS + eD) / 2, lu = simd_length(m - C)
        guard L > 0.01, lu > 0.0001 else { return }
        var n = contro["occhi"] ?? 0
        let t = sulRaggio(C: C, u: (m - C) / lu, A: A, L: L, vicino: vicino, prima: prima, davanti: davanti, contro: &n)
        contro["occhi"] = n
        guard t > 0.05 else { return }
        let k = t / lu
        P["occhio_sx"] = C + (eS - C) * k
        P["occhio_dx"] = C + (eD - C) * k
    }

    /// Il centro di due punti, se ci sono tutti e due.
    static func centro(_ P: [String: SIMD3<Float>], _ a: String, _ b: String) -> SIMD3<Float>? {
        guard let x = P[a], let y = P[b] else { return nil }
        return (x + y) / 2
    }
}

/// 15.0 (31) · CORPO (il video del 17 dic: su una foto nello schermo del Mac lo scheletro veniva gigante, grande come tutto il
/// telefono). ARKit dà due scheletri della stessa persona: quello 2D (`detectedBody`, dove sono le giunture nell'immagine, a ogni
/// immagine) e quello 3D (l'ancora). Il 3D da solo non combacia con l'immagine: la distanza la prende dal LiDAR (lo schermo del Mac a
/// mezzo metro) e la misura la suppone di un adulto, e così una persona in foto diventava enorme. Ora ogni giuntura sta esattamente
/// dove la vede il 2D (sul suo raggio), alla distanza che dice il 3D; quelle che il 2D non vede (fuori dall'inquadratura) seguono il
/// 3D portato sull'immagine (stessa misura, rotazione e spostamento del 2D). Poi la persona si porta (lungo i raggi, quindi sullo
/// schermo non cambia niente) alla distanza in cui è grande come un adulto: una foto, un televisore e una persona vera si vedono uguali.
nonisolated enum Scheletro2DX {
    /// Le giunture nostre e i loro nomi nello scheletro 2D di ARKit (la sinistra è la sinistra della persona, come nel 3D e in Vision).
    static let nomi: [(nostro: String, arkit: String)] = [
        ("spalla_sx", "left_shoulder_1_joint"), ("spalla_dx", "right_shoulder_1_joint"), ("gomito_sx", "left_forearm_joint"),
        ("gomito_dx", "right_forearm_joint"), ("polso_sx", "left_hand_joint"), ("polso_dx", "right_hand_joint"),
        ("anca_sx", "left_upLeg_joint"), ("anca_dx", "right_upLeg_joint"), ("ginocchio_sx", "left_leg_joint"),
        ("ginocchio_dx", "right_leg_joint"), ("caviglia_sx", "left_foot_joint"), ("caviglia_dx", "right_foot_joint"),
        ("occhio_sx", "left_eye_joint"), ("occhio_dx", "right_eye_joint"), ("collo", "neck_1_joint"), ("bacino", "root")]

    /// La similitudine (misura, rotazione, spostamento) che porta i punti `da` sui punti `a`, coi minimi quadrati. Torna il centro di
    /// `da`, quello di `a` e il numero complesso (a, b) della misura con la rotazione.
    static func simile(_ da: [SIMD2<Float>], _ a: [SIMD2<Float>]) -> (cDa: SIMD2<Float>, cA: SIMD2<Float>, k: SIMD2<Float>)? {
        guard da.count == a.count, da.count >= 3 else { return nil }
        let n = Float(da.count)
        let cDa = da.reduce(SIMD2<Float>(0, 0), +) / n, cA = a.reduce(SIMD2<Float>(0, 0), +) / n
        var re: Float = 0, im: Float = 0, den: Float = 0
        for (p, q) in zip(da, a) {
            let s = p - cDa, d = q - cA
            re += s.x * d.x + s.y * d.y
            im += s.x * d.y - s.y * d.x
            den += s.x * s.x + s.y * s.y
        }
        guard den > 1 else { return nil }                     // punti tutti nello stesso posto (meno di un punto di schermo)
        return (cDa, cA, SIMD2<Float>(re / den, im / den))
    }

    static func applica(_ t: (cDa: SIMD2<Float>, cA: SIMD2<Float>, k: SIMD2<Float>), _ p: SIMD2<Float>) -> SIMD2<Float> {
        let s = p - t.cDa
        return t.cA + SIMD2<Float>(t.k.x * s.x - t.k.y * s.y, t.k.y * s.x + t.k.x * s.y)
    }

    /// La persona portata lungo i raggi della fotocamera finché il busto (dal centro delle anche a quello delle spalle) è fra 0,85 e
    /// 1,2 volte quello del modello (`busto`). Sullo schermo resta identica. Senza anche e spalle resta com'è.
    static func normalizza(_ P: [String: SIMD3<Float>], camera C: SIMD3<Float>, busto: Float) -> [String: SIMD3<Float>] {
        guard let aS = P["anca_sx"], let aD = P["anca_dx"], let sS = P["spalla_sx"], let sD = P["spalla_dx"], busto > 0.01 else { return P }
        let k = simd_distance((aS + aD) / 2, (sS + sD) / 2) / busto
        guard k > 0.0001, k < 0.85 || k > 1.2 else { return P }
        let f = min(1.2, max(0.85, k)) / k
        return P.mapValues { C + ($0 - C) * f }
    }

    /// Un passo del filtro One Euro sullo schermo (in punti): fermo liscia molto, in movimento quasi niente (niente ritardo).
    static func filtra(_ vecchio: (x: SIMD2<Float>, dx: SIMD2<Float>)?, _ p: SIMD2<Float>, dt: Float) -> (x: SIMD2<Float>, dx: SIMD2<Float>) {
        guard let f = vecchio, dt > 0 else { return (p, SIMD2<Float>(0, 0)) }
        func alfa(_ taglio: Float) -> Float { 1 / (1 + 1 / (2 * Float.pi * taglio * dt)) }
        let dx = f.dx + ((p - f.x) / dt - f.dx) * alfa(1)
        return (f.x + (p - f.x) * alfa(1.5 + 0.04 * simd_length(dx)), dx)
    }
}

nonisolated struct ProiezioneX {
    let P: simd_float4x4, V: simd_float4x4, Vinv: simd_float4x4
    let W: Float, H: Float
    var specchio = false

    init(P: simd_float4x4, V: simd_float4x4, W: Float, H: Float) {
        self.P = P; self.V = V; self.Vinv = V.inverse; self.W = W; self.H = H
    }

    /// La fotocamera nel mondo e dove guarda.
    var camera: SIMD3<Float> { SIMD3<Float>(Vinv.columns.3.x, Vinv.columns.3.y, Vinv.columns.3.z) }
    var avanti: SIMD3<Float> {
        let z = SIMD3<Float>(Vinv.columns.2.x, Vinv.columns.2.y, Vinv.columns.2.z)
        return simd_length(z) > 0.000001 ? -simd_normalize(z) : SIMD3<Float>(0, 0, -1)
    }

    /// Il punto sullo schermo (in punti, come projectPoint); z = 0,5 davanti alla fotocamera, 2 dietro.
    func schermo(_ p: SIMD3<Float>) -> SIMD3<Float> {
        let c = P * (V * SIMD4<Float>(p.x, p.y, p.z, 1))
        guard c.w > 0.000001 else { return SIMD3<Float>(0, 0, 2) }
        let x = (c.x / c.w + 1) / 2 * W
        return SIMD3<Float>(specchio ? W - x : x, (1 - c.y / c.w) / 2 * H, 0.5)
    }

    /// Il punto dello schermo `s` alla distanza `d` davanti alla fotocamera (sul piano perpendicolare a dove guarda).
    func nelMondo(_ s: CGPoint, distanza d: Float) -> SIMD3<Float> {
        let x = specchio ? W - Float(s.x) : Float(s.x)
        let nx = x / W * 2 - 1, ny = 1 - Float(s.y) / H * 2
        let xc = (nx + P.columns.2.x) / P.columns.0.x, yc = (ny + P.columns.2.y) / P.columns.1.y
        let q = Vinv * SIMD4<Float>(xc * d, yc * d, -d, 1)
        return SIMD3<Float>(q.x, q.y, q.z)
    }
}

// MARK: - 15.0 (33): la profondità vera del selfie (il sensore TrueDepth)

/// 15.0 (33) (il signore, 18 dic: «correggi questi con massima competenza… non devi andare a tentativi»): la profondità che il
/// sensore del selfie misura davvero (640×480, circa 15 volte al secondo), copiata piccola (un punto ogni 4: 160×120) e in metri
/// (0 = nessuna misura), su una coda a parte. Dice dove sta davvero il viso (la testa che ARKit mette di lato: 104 s del video del
/// 17 dic) e se davanti al viso c'è davvero una mano (102,6–103 s; la mano dietro la testa delle 06:42).
/// Provato in tools/xray/prova_mani.py (sezione 12) con una scena finta: testa, naso, collo, spalle, muro, mani, occhiali, sole.
nonisolated struct ProfonditaX: Sendable {
    let w: Int, h: Int
    let metri: [Float]

    init(w: Int, h: Int, metri: [Float]) { self.w = w; self.h = h; self.metri = metri }

    /// Dalla mappa del sensore (profondità o disparità, a 16 o 32 bit). Il mezzo float si legge a bit (niente Float16, come Ologramma).
    init?(_ px: CVPixelBuffer, passo: Int = 4) {
        let tipo = CVPixelBufferGetPixelFormatType(px)
        let disparita: Bool, mezzi: Bool
        switch tipo {
        case kCVPixelFormatType_DepthFloat32: disparita = false; mezzi = false
        case kCVPixelFormatType_DepthFloat16: disparita = false; mezzi = true
        case kCVPixelFormatType_DisparityFloat32: disparita = true; mezzi = false
        case kCVPixelFormatType_DisparityFloat16: disparita = true; mezzi = true
        default: return nil
        }
        let W = CVPixelBufferGetWidth(px), H = CVPixelBufferGetHeight(px)
        guard passo >= 1, W >= passo * 16, H >= passo * 16 else { return nil }
        CVPixelBufferLockBaseAddress(px, .readOnly)
        defer { CVPixelBufferUnlockBaseAddress(px, .readOnly) }
        guard let base = CVPixelBufferGetBaseAddress(px) else { return nil }
        let riga = CVPixelBufferGetBytesPerRow(px)
        let w = W / passo, h = H / passo
        var dati = [Float](repeating: 0, count: w * h)
        for y in 0..<h {
            let r = base.advanced(by: (y * passo + passo / 2) * riga)
            for x in 0..<w {
                let i = x * passo + passo / 2
                let v = mezzi ? Self.mezzo(r.assumingMemoryBound(to: UInt16.self)[i]) : r.assumingMemoryBound(to: Float.self)[i]
                let z: Float = disparita ? (v > 0 ? 1 / v : 0) : v
                dati[y * w + x] = z.isFinite && z > 0.05 && z < 5 ? z : 0
            }
        }
        self.w = w; self.h = h; metri = dati
    }

    /// Un mezzo float (IEEE 754, 16 bit) in Float.
    static func mezzo(_ b: UInt16) -> Float {
        let segno = UInt32(b & 0x8000) << 16
        let e = UInt32((b >> 10) & 0x1f), m = UInt32(b & 0x3ff)
        if e == 0 {
            let v = Float(m) * 5.9604645e-8                   // sottonormale: m · 2⁻²⁴ (0 se m = 0)
            return segno != 0 ? -v : v
        }
        if e == 31 { return m == 0 ? (segno != 0 ? -Float.infinity : Float.infinity) : Float.nan }
        return Float(bitPattern: segno | ((e + 112) << 23) | (m << 13))
    }

    /// I metri nel punto `q` della mappa (0…1): la mediana dei valori buoni in un 3×3; nil con meno di 3 (nessuna superficie misurata).
    func distanza(_ q: SIMD2<Float>) -> Float? {
        guard q.x >= 0, q.x <= 1, q.y >= 0, q.y <= 1, w > 2, h > 2 else { return nil }
        let cx = min(w - 1, Int(q.x * Float(w))), cy = min(h - 1, Int(q.y * Float(h)))
        var b = SIMD16<Float>(repeating: 0)
        var n = 0
        for y in max(0, cy - 1)...min(h - 1, cy + 1) {
            for x in max(0, cx - 1)...min(w - 1, cx + 1) {
                let z = metri[y * w + x]
                if z > 0 { b[n] = z; n += 1 }
            }
        }
        guard n >= 3 else { return nil }
        for i in 1..<n {                                      // al massimo 9 valori: in ordine senza allocare niente
            let v = b[i]
            var j = i - 1
            while j >= 0, b[j] > v { b[j + 1] = b[j]; j -= 1 }
            b[j + 1] = v
        }
        return b[n / 2]
    }
}

/// 15.0 (33): come un punto dell'immagine della fotocamera (0…1, nel verso del sensore) cade sulla mappa della profondità: girata o
/// specchiata, ritagliata se le due hanno proporzioni diverse (la mappa 4:3, l'immagine 16:9), e la distanza lungo l'asse della
/// fotocamera o in linea retta dal suo centro. Non si indovina: la sceglie la taratura (`TaraturaProfonditaX`).
nonisolated struct LetturaProfonditaX: Equatable, Sendable {
    let specchioU: Bool, specchioV: Bool
    let kx: Float, ky: Float
    let radiale: Bool

    func punto(_ p: SIMD2<Float>) -> SIMD2<Float> {
        let u = specchioU ? 1 - p.x : p.x, v = specchioV ? 1 - p.y : p.y
        return SIMD2<Float>(0.5 + (u - 0.5) * kx, 0.5 + (v - 0.5) * ky)
    }

    /// Legge la mappa nello stesso modo (le due distanze dello stesso verso non sono letture diverse).
    func stessaMappa(_ o: LetturaProfonditaX) -> Bool { specchioU == o.specchioU && specchioV == o.specchioV && kx == o.kx && ky == o.ky }

    /// Il numero della lettura per la misura (-profondita): 1 dritta, 2 specchiata in orizzontale, 3 in verticale, 4 girata;
    /// +4 in linea retta, +8 ritagliata.
    var numero: Int { 1 + (specchioU ? 1 : 0) + (specchioV ? 2 : 0) + (radiale ? 4 : 0) + (kx < 1 || ky < 1 ? 8 : 0) }

    /// Tutte le letture da provare: le quattro girate, ritagliate se le proporzioni non sono le stesse, con le due distanze.
    static func candidate(immagine: SIMD2<Float>, mappa: SIMD2<Float>) -> [LetturaProfonditaX] {
        let ri = immagine.y / max(1, immagine.x), rm = mappa.y / max(1, mappa.x)         // alto su largo
        var ritagli: [SIMD2<Float>] = [SIMD2<Float>(1, 1)]
        if abs(ri - rm) > 0.01 * rm { ritagli.append(ri < rm ? SIMD2<Float>(1, ri / rm) : SIMD2<Float>(rm / ri, 1)) }
        var tutte: [LetturaProfonditaX] = []
        for k in ritagli {
            for su in [false, true] {
                for sv in [false, true] {
                    for r in [false, true] { tutte.append(LetturaProfonditaX(specchioU: su, specchioV: sv, kx: k.x, ky: k.y, radiale: r)) }
                }
            }
        }
        return tutte
    }
}

/// 15.0 (33): un punto del viso di ARKit in un'immagine: dove cade sull'immagine grezza (0…1, come i punti di Vision) e a che
/// distanza sta (lungo l'asse della fotocamera e in linea retta).
nonisolated struct PuntoVisoX: Sendable {
    let q: SIMD2<Float>
    let z: Float, r: Float
}

/// 15.0 (33): l'esame di una mappa: quanti punti del viso di ARKit stanno sulla superficie che il sensore vede (entro 1,5 cm,
/// tolta la differenza di tutto il viso), al loro posto (`accordo`) e spostati su una griglia di decimi della larghezza del viso:
/// lo spostamento con l'accordo `migliore` dice dove sta davvero il viso. `lontani`: i punti dove il sensore vede qualcosa almeno
/// 10 cm dietro il viso di ARKit (il fondo); `validi`: quelli con una misura.
nonisolated struct EsameVisoX: Sendable {
    let punti: Int
    let accordo: Float, migliore: Float, spostamento: Float
    let lontani: Float, validi: Float
    let scarto: Float

    /// Il viso di ARKit non è dove il sensore vede il viso: il viso vero sta almeno 0,15 larghezze più in là e ci combacia molto
    /// meglio, o il viso di ARKit galleggia davanti al fondo (provato: spostato di 0,16 larghezze e oltre sì, fino a 0,12 no).
    var fuori: Bool {
        (migliore >= 0.6 && migliore - accordo >= 0.25 && spostamento >= 0.15) || (validi >= 0.5 && lontani >= 0.5)
    }
    var bene: Bool { accordo >= 0.5 && !fuori }

    static func esame(_ punti: [PuntoVisoX], mappa: ProfonditaX, lettura L: LetturaProfonditaX, passo: Float, ampiezza: Int) -> EsameVisoX? {
        let dentro = punti.filter { $0.q.x >= 0 && $0.q.x <= 1 && $0.q.y >= 0 && $0.q.y <= 1 }
        let n0 = dentro.count
        guard n0 >= 15 else { return nil }
        var lo = dentro[0].q, hi = dentro[0].q
        for p in dentro { lo = simd_min(lo, p.q); hi = simd_max(hi, p.q) }
        let larga = hi - lo
        guard larga.x > 0.01, larga.y > 0.01 else { return nil }
        var diff: [Float] = []
        diff.reserveCapacity(n0)
        func prova(_ s: SIMD2<Float>) -> (accordo: Float, scarto: Float, validi: Int, lontani: Int) {
            diff.removeAll(keepingCapacity: true)
            var lontani = 0
            for p in dentro {
                let q = p.q + s
                guard q.x >= 0, q.x <= 1, q.y >= 0, q.y <= 1, let d = mappa.distanza(L.punto(q)) else { continue }
                let x = d - (L.radiale ? p.r : p.z)
                diff.append(x)
                if x > 0.10 { lontani += 1 }
            }
            guard diff.count >= 3 else { return (0, 0, diff.count, lontani) }
            diff.sort()
            let scarto = min(0.10, max(-0.10, diff[diff.count / 2]))
            var buoni = 0
            for x in diff where abs(x - scarto) < 0.015 { buoni += 1 }
            return (Float(buoni) / Float(n0), scarto, diff.count, lontani)
        }
        let zero = prova(SIMD2<Float>(0, 0))
        var migliore = zero.accordo, spostamento: Float = 0
        if ampiezza > 0 {
            for i in -ampiezza...ampiezza {
                for j in -ampiezza...ampiezza where i != 0 || j != 0 {
                    let a = prova(SIMD2<Float>(Float(i) * passo * larga.x, Float(j) * passo * larga.y)).accordo
                    if a > migliore { migliore = a; spostamento = Float(i * i + j * j).squareRoot() * passo }
                }
            }
        }
        return EsameVisoX(punti: n0, accordo: zero.accordo, migliore: migliore, spostamento: spostamento,
                          lontani: Float(zero.lontani) / Float(n0), validi: Float(zero.validi) / Float(n0), scarto: zero.scarto)
    }
}

/// 15.0 (33): la taratura della profondità e l'esame del viso, a ogni mappa nuova (circa 15 al secondo), su una coda a parte.
/// - Taratura: la lettura con cui il viso di ARKit combacia con la mappa al suo posto (e non spostato), dopo 6 mappe (mezzo
///   secondo), con un punteggio di almeno 0,6 e 0,2 sopra ogni lettura diversa. Poi si ricontrolla una mappa su 4 e si cambia solo
///   se un'altra è nettamente meglio. Finché non c'è, niente cambia (provato: si tara dopo 6 mappe anche col viso quasi al centro).
/// - Il viso fuori posto per due mappe di fila (un ottavo di secondo): la testa si nasconde; torna alla prima mappa buona.
nonisolated struct TaraturaProfonditaX: Sendable {
    private(set) var lettura: LetturaProfonditaX?
    private(set) var candidate: [LetturaProfonditaX] = []
    private(set) var punteggi: [Float] = []
    private(set) var mappe = 0
    private(set) var storto = false
    private(set) var ultimo: EsameVisoX?
    private var diFila = 0

    private static func punteggio(_ e: EsameVisoX?) -> Float {
        guard let e else { return 0 }
        return e.accordo - 2 * max(0, e.migliore - e.accordo - 0.05)
    }

    /// Torna se la testa va nascosta (il viso di ARKit non sta dove il sensore vede il viso).
    mutating func esamina(_ punti: [PuntoVisoX], mappa: ProfonditaX, immagine: SIMD2<Float>) -> Bool {
        if candidate.isEmpty {
            candidate = LetturaProfonditaX.candidate(immagine: immagine, mappa: SIMD2<Float>(Float(mappa.w), Float(mappa.h)))
            punteggi = [Float](repeating: 0, count: candidate.count)
        }
        mappe += 1
        if lettura == nil || mappe % 4 == 0 {
            for (i, c) in candidate.enumerated() {
                let p = Self.punteggio(EsameVisoX.esame(punti, mappa: mappa, lettura: c, passo: 0.15, ampiezza: 2))
                punteggi[i] = mappe == 1 ? p : punteggi[i] * 0.7 + p * 0.3
            }
            if let b = punteggi.indices.max(by: { punteggi[$0] < punteggi[$1] }) {
                let cb = candidate[b]
                if let l = lettura {
                    if !cb.stessaMappa(l) {
                        let ora = candidate.indices.filter { candidate[$0].stessaMappa(l) }.map { punteggi[$0] }.max() ?? 0
                        if punteggi[b] >= 0.6, punteggi[b] - ora >= 0.3 { lettura = cb }
                    }
                } else if mappe >= 6 {
                    let seconda = candidate.indices.filter { !candidate[$0].stessaMappa(cb) }.map { punteggi[$0] }.max() ?? 0
                    if punteggi[b] >= 0.6, punteggi[b] - seconda >= 0.2 { lettura = cb }
                }
            }
        }
        guard let l = lettura else { ultimo = nil; return false }
        ultimo = EsameVisoX.esame(punti, mappa: mappa, lettura: l, passo: 0.1, ampiezza: 6)
        guard let e = ultimo else { diFila = 0; return storto }
        if e.fuori {
            diFila += 1
            if diFila >= 2 { storto = true }
        } else {
            diFila = 0
            if e.bene { storto = false }
        }
        return storto
    }

    /// 15.0 (33) · la mano del selfie: i punti del palmo (polso, base del pollice, nocche) sopra il viso, dove il sensore vede la
    /// superficie del viso (o più lontano) e non una mano davanti: la mano non c'è (Vision la immagina sul viso, 102,6 s del video) o
    /// sta dietro la testa (il palmo nascosto, le dita di lato). Il viso lì: la media dei tre punti del viso più vicini (entro 0,15
    /// larghezze del viso), più lo scarto di tutto il viso. Torna quanti punti hanno la misura e quanti sono «dietro»; la mano si
    /// scarta con almeno 3 dietro e almeno il 60% (provato: la mano vera davanti, anche appoggiata alla guancia, resta).
    static func manoSulViso(_ palmo: [SIMD2<Float>], viso: [PuntoVisoX], mappa: ProfonditaX, lettura L: LetturaProfonditaX,
                            scarto: Float, lato: SIMD2<Float>) -> (misurati: Int, dietro: Int) {
        guard viso.count >= 15 else { return (0, 0) }
        var minX = Float.greatestFiniteMagnitude, maxX = -Float.greatestFiniteMagnitude
        for p in viso { let x = p.q.x * lato.x; minX = min(minX, x); maxX = max(maxX, x) }
        let raggio = 0.15 * (maxX - minX)
        guard raggio > 1.5 else { return (0, 0) }
        var misurati = 0, dietro = 0
        for q in palmo {
            let pq = q * lato
            var vicini: [(d: Float, e: Float)] = []
            for p in viso {
                let d = simd_distance(p.q * lato, pq)
                guard d <= raggio else { continue }
                let e = L.radiale ? p.r : p.z
                if vicini.count < 3 { vicini.append((d: d, e: e)); vicini.sort { $0.d < $1.d } } else if d < vicini[2].d { vicini[2] = (d: d, e: e); vicini.sort { $0.d < $1.d } }
            }
            guard !vicini.isEmpty, let d = mappa.distanza(L.punto(q)) else { continue }
            var somma: Float = 0, pesi: Float = 0
            for v in vicini { let w = 1 / max(v.d, 1); somma += v.e * w; pesi += w }
            misurati += 1
            if d >= somma / pesi + scarto - 0.015 { dietro += 1 }
        }
        return (misurati, dietro)
    }
}

/// La geometria di SceneKit di un pezzo di strato.
enum ForgiaRaggiX {
    static func geometria(_ p: ParteX) -> SCNGeometry? {
        guard p.nv > 0, !p.indici.isEmpty else { return nil }
        let fonti = [SCNGeometrySource(data: p.posizioni, semantic: .vertex, vectorCount: p.nv, usesFloatComponents: true, componentsPerVector: 3,
                                       bytesPerComponent: 4, dataOffset: 0, dataStride: 12),
                     SCNGeometrySource(data: p.normali, semantic: .normal, vectorCount: p.nv, usesFloatComponents: true, componentsPerVector: 3,
                                       bytesPerComponent: 4, dataOffset: 0, dataStride: 12),
                     SCNGeometrySource(data: p.pesi, semantic: .color, vectorCount: p.nv, usesFloatComponents: true, componentsPerVector: 4,
                                       bytesPerComponent: 4, dataOffset: 0, dataStride: 16)]
        return SCNGeometry(sources: fonti, elements: [SCNGeometryElement(indices: p.indici, primitiveType: .triangles)])
    }
}

// MARK: - La mano completa (16 dic)

/// 16 dic (il signore: «la mano fa vedere solo le ossa… vorrei un raggi X completo»): una mano con ossa, muscoli, vasi e pelle, piegata
/// dalle sue 17 ossa (palmo, 3 del pollice, 3 per dito, avambraccio) con SCNSkinner. Tutto sta nello spazio della persona: la radice e
/// gli strati restano fermi (identità) e ogni osso ha la matrice che porta il modello (la mano destra del corpo) sulla persona, così il
/// conto è lo stesso qualunque sia la convenzione di SceneKit. Il riquadro degli strati è largo: SceneKit non scarta la mano quando le
/// ossa la portano lontano dal suo posto a riposo. La sinistra è la destra allo specchio (`specchio`).
final class ManoRaggiX {
    let destra: Bool
    let radice = SCNNode()
    var ossa: [SCNNode] = []
    var nodi: [(strato: StratoRaggiX, nodo: SCNNode)] = []
    /// 15.0 (31): il velo sotto la mano (la stessa pelle, scura dentro), come il mockup (veloC)
    var velo: SCNNode?
    let info: ManoIntestX
    /// Le giunture a riposo di questa mano (la sinistra allo specchio) e la matrice dalla mano destra del modello a questa.
    var riposo: [String: SIMD3<Float>] = [:]
    let specchio: simd_float4x4
    private var corniciRiposo: [CorniceX?] = []
    /// Le giunture vive (nel mondo, filtrate), la loro velocità e quando Vision l'ha vista l'ultima volta.
    var punti: [String: SIMD3<Float>] = [:]
    var velocita: [String: SIMD3<Float>] = [:]
    var vista: TimeInterval = 0
    /// 15.0 (27): le matrici di ora (per i nomi, senza chiedere a SceneKit) e il filtro One Euro di ogni giuntura
    var matrici: [simd_float4x4] = []
    private var filtro: [String: (x: SIMD3<Float>, dx: SIMD3<Float>)] = [:]

    init?(modello: ModelloRaggiX, destra: Bool) {
        guard let info = modello.intest.mano, info.ossa.count >= 2 else { return nil }
        self.destra = destra
        self.info = info
        let sp = info.sx.count == 3 ? SIMD3<Float>(info.sx[0], info.sx[1], info.sx[2]) : SIMD3<Float>(0, 0, 0)
        specchio = destra ? matrix_identity_float4x4 : PoseRaggiX.traslazione(sp) * simd_float4x4(diagonal: SIMD4<Float>(-1, 1, 1, 1))
        for (k, v) in info.giunture where v.count == 3 {
            let p = SIMD3<Float>(v[0], v[1], v[2])
            riposo[k] = destra ? p : SIMD3<Float>(-p.x, p.y, p.z) + sp
        }
        let lat = (riposo["indexMCP"] ?? SIMD3<Float>(0, 0, 0)) - (riposo["littleMCP"] ?? SIMD3<Float>(0, 0, 0))
        let r = riposo
        corniciRiposo = info.ossa.map { o -> CorniceX? in
            guard let a = r[o.da], let b = r[o.a] else { return nil }
            return PoseRaggiX.cornice(a, b, laterale: lat, verso: 1)
        }
        let base = radice
        ossa = info.ossa.map { _ -> SCNNode in let n = SCNNode(); base.addChildNode(n); return n }
        let identita = info.ossa.map { _ in NSValue(scnMatrix4: SCNMatrix4Identity) }
        let strati: [(String, StratoRaggiX)] = [("mano_ossa", .mano), ("mano_muscoli", .muscoli), ("mano_vasi", .vasi), ("mano_pelle", .contorno)]
        for (nome, s) in strati {
            guard let st = modello.strati[nome], let parte = st.parti.first, let oi = parte.ossa, let ow = parte.pesiOssa,
                  let geo = ForgiaRaggiX.geometria(parte) else { continue }
            let fi = SCNGeometrySource(data: oi, semantic: .boneIndices, vectorCount: parte.nv, usesFloatComponents: false,
                                       componentsPerVector: 4, bytesPerComponent: 2, dataOffset: 0, dataStride: 8)
            let fw = SCNGeometrySource(data: ow, semantic: .boneWeights, vectorCount: parte.nv, usesFloatComponents: true,
                                       componentsPerVector: 4, bytesPerComponent: 4, dataOffset: 0, dataStride: 16)
            let pelle = SCNSkinner(baseGeometry: geo, bones: ossa, boneInverseBindTransforms: identita, boneWeights: fw, boneIndices: fi)
            pelle.skeleton = radice
            geo.boundingBox = (min: SCNVector3(-50, -50, -50), max: SCNVector3(50, 50, 50))
            let n = SCNNode(geometry: geo)
            n.skinner = pelle
            n.renderingOrder = s == .contorno ? 30 : 20
            radice.addChildNode(n)
            nodi.append((strato: s, nodo: n))
            // 15.0 (31): il velo, sulla stessa pelle (i dati della geometria in comune), mosso dalle stesse ossa
            if s == .contorno, let g2 = geo.copy() as? SCNGeometry {
                let pelle2 = SCNSkinner(baseGeometry: g2, bones: ossa, boneInverseBindTransforms: identita, boneWeights: fw, boneIndices: fi)
                pelle2.skeleton = radice
                let nv = SCNNode(geometry: g2)
                nv.skinner = pelle2
                nv.renderingOrder = 10
                radice.addChildNode(nv)
                velo = nv
            }
        }
        if nodi.isEmpty { return nil }
    }

    /// Tutta la mano sull'avambraccio, le dita a riposo: `M` porta il modello del corpo sulla persona (la matrice dell'avambraccio).
    func rigida(_ M: simd_float4x4) {
        let T = M * specchio
        for o in ossa { o.simdTransform = T }
        matrici = [simd_float4x4](repeating: T, count: ossa.count)
    }

    /// 15.0 (27): le giunture nuove di Vision col filtro «One Euro» (Casiez, 2012: quello delle mani nei visori). Ferma, la mano si
    /// ammorbidisce molto (taglio 1,2 Hz, niente tremolio); più si muove, più il taglio sale (12 Hz ogni metro al secondo), così non
    /// resta indietro. Prima: sempre il 55% verso il punto nuovo, cioè un ritardo fisso anche quando la mano corre.
    func filtra(_ L: [String: SIMD3<Float>], quando t: TimeInterval) {
        if vista == 0 || t - vista > 0.35 { filtro = [:]; vistoA = [:] }
        let dt = Float(max(0.004, t - vista))
        func alfa(_ taglio: Float) -> Float { 1 / (1 + 1 / (2 * Float.pi * taglio * dt)) }
        var nuovo: [String: (x: SIMD3<Float>, dx: SIMD3<Float>)] = [:]
        // 15.0 (30): una giuntura che manca in un'analisi resta 0,3 s (prima il dito saltava sul padre e tornava: un lampeggio)
        for (k, f) in filtro where L[k] == nil { if let v = vistoA[k], t - v < 0.3 { nuovo[k] = f } }
        for (k, x) in L {
            vistoA[k] = t
            guard let f = filtro[k] else { nuovo[k] = (x: x, dx: SIMD3<Float>(0, 0, 0)); continue }
            let dx = f.dx + ((x - f.x) / dt - f.dx) * alfa(1)
            nuovo[k] = (x: f.x + (x - f.x) * alfa(1.2 + 12 * simd_length(dx)), dx: dx)
        }
        vistoA = vistoA.filter { nuovo[$0.key] != nil }
        filtro = nuovo
        punti = nuovo.mapValues { $0.x }
        velocita = nuovo.mapValues { $0.dx }
        vista = t
    }

    /// Dove sta adesso: i punti filtrati più la loro velocità per il tempo passato da quando la fotocamera li ha presi (al massimo
    /// 80 ms; 15.0 (30): prima 50, ma le misure della 28 dicono che ogni analisi arriva dopo più di 50 ms): la mano si disegna dov'è,
    /// non dov'era. Solo quando si muove davvero (da 5 cm al secondo in su, tutta da 15): ferma, la previsione porterebbe il tremolio
    /// di Vision (prova_mani.py: ferma 1,3 mm invece di 2,3).
    func adesso(_ t: TimeInterval) -> [String: SIMD3<Float>] {
        let a = Float(min(0.08, max(0, t - vista)))
        guard a > 0 else { return punti }
        var L = punti
        for (k, v) in velocita {
            guard let p = L[k] else { continue }
            let quanto = min(1, max(0, (simd_length(v) - 0.05) / 0.10))
            if quanto > 0 { L[k] = p + v * (a * quanto) }
        }
        return L
    }

    /// 15.0 (30) · FLUIDITÀ: il disegno passa da una molla per giuntura (MollaX): a ogni analisi nuova la meta salta, la mano no.
    /// Prima la mano scattava a ogni analisi (prova_mani.py, sezione 7: scatti 3,5 volte meno, con 7 mm in più di ritardo a 1 m/s).
    /// Dopo 0,2 s senza disegno si riparte dalla meta.
    private var molle: [String: MollaX] = [:]
    private var vistoA: [String: TimeInterval] = [:]          // 15.0 (30): quando Vision ha visto ogni giuntura l'ultima volta
    private var ultimoDisegno: TimeInterval = 0
    private var disegnatoA: TimeInterval = -1
    private var disegnati: [String: SIMD3<Float>] = [:]

    func liscia(_ meta: [String: SIMD3<Float>], _ t: TimeInterval, w: Float) -> [String: SIMD3<Float>] {
        if ultimoDisegno == 0 || t - ultimoDisegno > 0.2 { molle = [:] }
        let dt = Float(min(0.1, max(1.0 / 240, ultimoDisegno > 0 ? t - ultimoDisegno : 1.0 / 60)))
        ultimoDisegno = t
        var L: [String: SIMD3<Float>] = [:]
        for (k, p) in meta {
            var m = molle[k] ?? MollaX(p)
            m.verso(p, w: w, dt: dt)
            molle[k] = m
            L[k] = m.posto
        }
        molle = molle.filter { meta[$0.key] != nil }
        return L
    }

    /// SELFIE: la mano da disegnare all'ora `t` (una volta per immagine: la usano il braccio e le dita).
    func disegno(_ t: TimeInterval) -> [String: SIMD3<Float>] {
        if t == disegnatoA { return disegnati }
        disegnati = liscia(adesso(t), t, w: 80)
        disegnatoA = t
        return disegnati
    }

    func ripartiDisegno() { molle = [:]; ultimoDisegno = 0; disegnatoA = -1; disegnati = [:] }

    /// Le dita viste: dalle giunture vive (nel mondo) le matrici delle 17 ossa. `avambraccio`: la matrice del segmento (il bordo del
    /// polso resta attaccato al braccio); senza, segue il palmo. Un osso senza i suoi due punti segue suo padre.
    func posa(_ L: [String: SIMD3<Float>], avambraccio A: simd_float4x4?) -> Bool {
        guard ossa.count == info.ossa.count, corniciRiposo.count == info.ossa.count, let W = L["wrist"], let MM = L["middleMCP"],
              let MI = L["indexMCP"], let ML = L["littleMCP"], let rW = riposo["wrist"], let rM = riposo["middleMCP"],
              let r0 = corniciRiposo[0], let v0 = PoseRaggiX.cornice(W, MM, laterale: MI - ML, verso: 1) else { return false }
        let lat = MI - ML
        let sP = min(1.8, max(0.5, simd_distance(W, MM) / max(0.001, simd_distance(rW, rM))))
        var M = [simd_float4x4](repeating: matrix_identity_float4x4, count: ossa.count)
        M[0] = v0.matrice(scala: sP) * r0.matrice(scala: 1).inverse * specchio
        for (i, o) in info.ossa.enumerated() where i > 0 {
            if o.padre < 0 {                                                   // l'avambraccio
                M[i] = A.map { $0 * specchio } ?? M[0]
                continue
            }
            if let a = L[o.da], let b = L[o.a], let ra = riposo[o.da], let rb = riposo[o.a], let r = corniciRiposo[i],
               let v = PoseRaggiX.cornice(a, b, laterale: lat, verso: 1) {
                let s = min(1.8, max(0.5, simd_distance(a, b) / max(0.001, simd_distance(ra, rb))))
                M[i] = v.matrice(scala: s) * r.matrice(scala: 1).inverse * specchio
            } else {
                M[i] = o.padre < i ? M[o.padre] : M[0]
            }
        }
        for (i, n) in ossa.enumerated() { n.simdTransform = M[i] }
        matrici = M
        return true
    }
}

// MARK: - Una persona ai raggi X (16 dic)

/// Una persona: la testa (strati), i nove segmenti del corpo (strati), le due mani. La principale (slot 0) è quella di sempre (il viso
/// col SELFIE, lo scheletro di ARKit nel CORPO); le altre (slot 1…3) le vede Vision e hanno il modello leggero.
final class PersonaRaggiX {
    let slot: Int
    let radice = SCNNode()
    let testa = SCNNode()
    let misure = SCNNode()
    var nodiTesta: [StratoRaggiX: SCNNode] = [:]
    var segmenti: [SCNNode] = []
    var indiceSegmento: [String: Int] = [:]
    var nodiCorpo: [StratoRaggiX: [SCNNode]] = [:]
    /// 15.0 (31) (il signore, 17 dic: «velo sotto ogni persona»): la pelle del corpo e della testa, scura dentro e chiara ai bordi,
    /// disegnata prima dei raggi X: sulle foto chiare e sugli schermi bianchi i raggi X si vedono come al buio. Come il mockup (veloC)
    var nodiVelo: [SCNNode] = []
    var veloTesta: SCNNode?
    /// La destra e la sinistra.
    var mani: [ManoRaggiX] = []
    /// 15.0 (27): le matrici della testa, delle misure (il pannello MISURE, solo la principale) e dei segmenti, tenute qui: i calcoli
    /// di ogni immagine (ovale, metà, nomi, mani) le leggono da qui e non da SceneKit.
    var mTesta = matrix_identity_float4x4
    var mMisure = matrix_identity_float4x4
    var mSegmenti: [simd_float4x4] = []

    /// Visibile o no (si dice a SceneKit solo quando cambia).
    private(set) var visibile = false
    func mostra(_ si: Bool) { guard si != visibile else { return }; visibile = si; radice.isHidden = !si }

    func poniTesta(_ M: simd_float4x4) { mTesta = M; testa.simdTransform = M }
    func poni(_ i: Int, _ M: simd_float4x4) {
        guard i >= 0, i < segmenti.count, i < mSegmenti.count else { return }
        mSegmenti[i] = M; segmenti[i].simdTransform = M
    }
    func poniTutti(_ M: simd_float4x4) { for i in segmenti.indices { poni(i, M) } }
    /// 15.0 (29): i segmenti nascosti (nel CORPO le gambe che la fotocamera non vede). A SceneKit solo quando cambia.
    /// 15.0 (32): anche le braccia; la mano dell'avambraccio nascosto si nasconde con lui, se Vision non la vede (`maniViste`).
    private(set) var nascosti = Set<Int>()
    private(set) var maniNascoste = Set<Bool>()
    func nascondi(_ nomi: Set<String>, maniViste: Set<Bool> = []) {
        let nuovi = Set(nomi.compactMap { indiceSegmento[$0] })
        if nuovi != nascosti {
            for i in nascosti.symmetricDifference(nuovi) where i < segmenti.count { segmenti[i].isHidden = nuovi.contains(i) || soloTesta }
            nascosti = nuovi
        }
        let viaMani = Set([true, false].filter { nomi.contains($0 ? "avambraccio_dx" : "avambraccio_sx") && !maniViste.contains($0) })
        guard viaMani != maniNascoste else { return }
        maniNascoste = viaMani
        for m in mani { m.radice.isHidden = soloTesta || viaMani.contains(m.destra) }
    }
    /// 15.0 (32) (il signore, 17 dic: «basta errori e risultati come questo»): il busto tagliato quando le anche non si vedono (mezzo
    /// busto: una foto dalla vita in su, un primo piano con le spalle). Un piano nel mondo (n verso le spalle, d): sotto, la persona
    /// sfuma nel buio in 8 cm (nel shader, `xrTaglio`). Zero: niente taglio. Ai materiali della persona in `maschere`.
    var taglio = SIMD4<Float>(repeating: 0)
    /// Un punto sotto il taglio (a metà della sfumatura o più giù): lì il disegno non c'è più e i nomi non si scrivono.
    func tagliato(_ p: SIMD3<Float>) -> Bool {
        let n = SIMD3<Float>(taglio.x, taglio.y, taglio.z)
        return simd_length_squared(n) > 0.5 && simd_dot(n, p) + taglio.w < 0.04
    }
    /// 15.0 (31) (il signore: «solo testa o mezzo busto o in piedi»): una persona di cui si vede solo la testa (un primo piano, una
    /// foto tessera): la testa sì, il corpo e le mani no. A SceneKit solo quando cambia.
    private(set) var soloTesta = false
    func mostraSoloTesta(_ si: Bool) {
        guard si != soloTesta else { return }
        soloTesta = si
        for (i, n) in segmenti.enumerated() { n.isHidden = si || nascosti.contains(i) }
        for m in mani { m.radice.isHidden = si || maniNascoste.contains(m.destra) }
    }
    func matrice(_ nome: String) -> simd_float4x4? {
        guard let i = indiceSegmento[nome], i < mSegmenti.count else { return nil }
        return mSegmenti[i]
    }

    init(slot: Int) {
        self.slot = slot
        radice.addChildNode(testa)
        testa.addChildNode(misure)
    }

    func costruisci(testa t: ModelloRaggiX, corpo c: ModelloRaggiX) {
        // la testa: cranio, cervello, muscoli, occhi e il contorno (la pelle)
        let stratiTesta: [(StratoRaggiX, String)] = [(.cranio, "cranio"), (.cervello, "cervello"), (.muscoli, "muscoli"), (.occhi, "occhi"), (.contorno, "pelle")]
        for (s, nome) in stratiTesta {
            guard let st = t.strati[nome], let parte = st.parti.first, let g = ForgiaRaggiX.geometria(parte) else { continue }
            let n = SCNNode(geometry: g)
            n.renderingOrder = s == .contorno ? 30 : 20
            misure.addChildNode(n); nodiTesta[s] = n
            if s == .contorno, let g2 = g.copy() as? SCNGeometry {    // 15.0 (31): il velo della testa (la stessa pelle)
                let nv = SCNNode(geometry: g2)
                nv.renderingOrder = 10
                misure.addChildNode(nv); veloTesta = nv
            }
        }
        // il corpo: un nodo per segmento (nell'ordine dell'intestazione), dentro uno per strato (i triangoli del segmento)
        let nomi = c.intest.segmenti ?? []
        let base = radice
        segmenti = nomi.map { _ -> SCNNode in let n = SCNNode(); base.addChildNode(n); return n }
        mSegmenti = nomi.map { _ in matrix_identity_float4x4 }
        for (i, n) in nomi.enumerated() { indiceSegmento[n] = i }
        let stratiCorpo: [(StratoRaggiX, String)] = [(.scheletro, "scheletro"), (.organi, "organi"), (.muscoli, "muscoli"), (.vasi, "vasi"), (.contorno, "pelle")]
        for (s, nome) in stratiCorpo {
            guard let st = c.strati[nome], let tagli = st.info.segmenti, tagli.count == st.parti.count else { continue }
            var nodi: [SCNNode] = []
            for (g, parte) in zip(tagli, st.parti) where g.count == 3 && g[0] >= 0 && g[0] < segmenti.count {
                guard let geo = ForgiaRaggiX.geometria(parte) else { continue }
                let n = SCNNode(geometry: geo)
                n.renderingOrder = s == .contorno ? 30 : 20
                segmenti[g[0]].addChildNode(n); nodi.append(n)
                if s == .contorno, let g2 = geo.copy() as? SCNGeometry {  // 15.0 (31): il velo del segmento (la stessa pelle)
                    let nv = SCNNode(geometry: g2)
                    nv.renderingOrder = 10
                    segmenti[g[0]].addChildNode(nv); nodiVelo.append(nv)
                }
            }
            nodiCorpo[s] = nodi
        }
        // le mani (16 dic): complete, la destra e la sinistra
        mani = [true, false].compactMap { ManoRaggiX(modello: c, destra: $0) }
        for m in mani { radice.addChildNode(m.radice) }
    }

    func segmento(_ nome: String) -> SCNNode? {
        guard let i = indiceSegmento[nome], i < segmenti.count else { return nil }
        return segmenti[i]
    }

    func mano(destra: Bool) -> ManoRaggiX? { mani.first { $0.destra == destra } }

    /// Le mani sugli avambracci (le dita a riposo), tranne quelle già messe in posa con le dita viste (`tranne`).
    func maniSuiPolsi(tranne viste: Set<Bool> = []) {
        for m in mani where !viste.contains(m.destra) {
            if let a = matrice(m.destra ? "avambraccio_dx" : "avambraccio_sx") { m.rigida(a) }
        }
    }
}

/// 16 dic: un'altra persona vista da Vision (accanto, dietro, in un video): i suoi punti nel mondo, seguiti a ogni immagine.
final class AltraPersonaX {
    let persona: PersonaRaggiX
    var traccia = TracciaX()                                  // 15.0 (30): One Euro + molla (vedi TracciaX)
    var sollevate: [String: SIMD3<Float>] = [:]               // 15.0 (30): l'immagine prima (SollevaX), per restare dalla stessa parte
    var bersagli: [String: SIMD3<Float>] = [:]
    var giunture: [String: SIMD3<Float>] = [:]
    var vista: TimeInterval = 0
    /// Il collo sullo schermo, per riconoscerla al giro dopo.
    var schermo = CGPoint.zero
    var scambia = false
    var dietro = false
    /// 15.0 (33) (il signore, 18 dic: le persone restavano fino a 0,6 s dopo che la pagina scorre): le analisi di fila che non la
    /// trovano col telefono fermo e se per questo è sparita (resta pronta: se torna vicino entro 0,6 s riparte da dov'era).
    var mancate = 0
    var persa = false

    init(_ p: PersonaRaggiX) { persona = p }
}

/// Il regista degli X-RAY: la sessione AR (viso o corpo), la scena, le maschere, le mani, le altre persone, i nomi.
final class RegistaRaggiX: NSObject, ARSessionDelegate {
    typealias Cornice = CorniceX
    let stato: StatoRaggiX
    weak var vista: ARSCNViewConMisura?
    weak var tela: TelaRaggiX?
    var inPausa = false
    /// La scena: la vista la prende quando ha la sua misura (ARSCNViewConMisura).
    let scena = SCNScene()
    private var vistaMisurata = false
    private var fermato = false
    private var modo: ModoRaggiX?
    private var scelte = ScelteRaggiX()
    private var pronto = false
    private var testaM: ModelloRaggiX?
    private var corpoM: ModelloRaggiX?

    // la scena: radice (la persona principale) → testa (modello → persona) → misure (il pannello MISURE) → gli strati della testa;
    // → i nove segmenti del corpo → gli strati; → le due mani (16 dic); → il velo sul viso. Le altre persone (16 dic) accanto alla radice.
    private let principale = PersonaRaggiX(slot: 0)
    private var radice: SCNNode { principale.radice }
    private var testa: SCNNode { principale.testa }
    private var misure: SCNNode { principale.misure }
    private var segmenti: [SCNNode] { principale.segmenti }
    private var indiceSegmento: [String: Int] { principale.indiceSegmento }
    private var velo: SCNNode?
    private var veloMateriale: SCNMaterial?
    private var veloAcceso = false
    private var materiali: [String: SCNMaterial] = [:]   // "raggi.cranio.t.0", "solido.organi.c.2"… (in fondo la persona)
    private var materialiPersona: [Int: [SCNMaterial]] = [:]
    private var materialiTesta: [SCNMaterial] = []       // quelli con la mandibola (la persona principale)

    // il viso, la mano, il corpo
    private var scala: Float = 1                         // la persona rispetto al modello (dagli occhi)
    private var scalaCorpo: Float = 1                    // 16 dic: nel CORPO, dal busto (per le dita)
    private var bocca: Float = 0
    // 15.0 (24) · la misura (pezzo 1 della fluidità). Ogni 10 s di raggi X davanti, quattro righe in jarvis_fotogrammi, al massimo 6
    // finestre (un minuto) per ogni sessione: «xray-selfie-…» o «xray-corpo-…»
    //   -disegno: immagini disegnate dalla vista 3D (attese 60 al secondo), perse, buco più lungo;
    //   -camera: immagini della fotocamera arrivate all'app (ARKit), perse, buco più lungo;
    //   -lavoro: il lavoro dell'app per immagine: fotogrammi = lavorate, persi = quelle sopra 8 ms, buco = la più lunga;
    //   -nomi: la parte del lavoro per ovale, lente, metà e nomi (le proiezioni sullo schermo): persi = sopra 4 ms, buco = la più lunga.
    // Esempio: 10 s a 60 Hz sono 600 immagini; se la vista ne disegna 540, 60 sono perse.
    let disegni = DisegniRaggiX()
    private var misuraDa: CFTimeInterval = 0
    private var misureFatte = 0
    private var camN = 0, camPersi = 0, camBuco: TimeInterval = 0, camUltimo: TimeInterval = 0
    private var lavN = 0, lavLenti = 0, lavMax: CFTimeInterval = 0
    private var nomN = 0, nomLenti = 0, nomMax: CFTimeInterval = 0
    private var boccaAperta = false                      // «MANDIBOLA APERTA» da 0,12 rad, via sotto 0,08: la riga non lampeggia
    private var visoVisto: TimeInterval = 0
    private var corpoVisto: TimeInterval = 0
    private var giunture: [String: SIMD3<Float>] = [:]
    // 15.0 (27): Vision in due code: le mani da sole (non aspettano più il corpo), le persone a parte
    private var maniOccupate = false
    private var personeOccupate = false
    // 15.0 (27): la proiezione coi numeri della fotocamera (vedi ProiezioneX), sicura quando la taratura con SceneKit torna
    private var proiezione: ProiezioneX?
    // 15.0 (30): le due proiezioni prima (SceneKit può disegnare ancora un'immagine indietro), se la taratura è già tornata almeno una
    // volta in questa sessione e quante volte di fila non è tornata
    private var proiezioniPrima: [ProiezioneX] = []
    private var tarataUnaVolta = false
    private var taratureFallite = 0
    private var proiezioneSicura = false
    private var taratura = 0
    // 15.0 (27): i valori mandati ai materiali (si rimandano solo se cambiano) e quelli della testa (l'ovale serve solo a loro)
    private var valori: [ObjectIdentifier: [String: SIMD4<Float>]] = [:]
    private var conOvale = Set<ObjectIdentifier>()
    // 15.0 (27): la misura delle mani (quante analisi di Vision arrivano, con che ritardo dalla fotocamera)
    private var manN = 0, manLente = 0, manMax: TimeInterval = 0
    // il corpo intero col SELFIE (Vision): i punti nel mondo dell'ultima analisi, quelli seguiti a ogni immagine, quando l'ha visto
    private var giuntureSelfie: [String: SIMD3<Float>] = [:]   // 15.0 (30): quelle da disegnare in questa immagine (da `tracciaSelfie`)
    private var tracciaSelfie = TracciaX()
    private var corpoSelfieVisto: TimeInterval = 0
    private var corpoInteroSelfie = false
    private var scambiaSelfie = false                     // i lati di Vision scambiati (si cambia solo con le spalle ben separate)
    private var ultimaFaccia: SIMD3<Float>?
    // 16 dic: il busto del SELFIE da vicino (le braccia, il lato della mano), i lati di Vision da vicino, le mani viste in questa
    // immagine, quelle del CORPO rispetto al polso di ARKit (Vision le vede 15 volte al secondo, il polso si muove 60)
    private var bustoSelfie: simd_float4x4?
    private var scambiaParziale = false
    private var maniViste = Set<Bool>()
    private var maniRelative: [Bool: [String: SIMD3<Float>]] = [:]
    // 16 dic: le altre persone (fino a 3), col modello leggero letto la prima volta che ne compare una
    private var altre: [AltraPersonaX] = []
    private var leggeriInArrivo = false
    private var altreViste = 0
    private var conta = 0
    private var vistaImmagine = CGAffineTransform.identity   // dall'immagine grezza (normalizzata) allo schermo (normalizzato)
    // 15.0 (28): la foto mandata a Vision si porta dietro la fotocamera (la proiezione, se tarata) e quello che ARKit vedeva in quel
    // momento: i punti di Vision tornano nel mondo con la fotocamera e il corpo di quando la foto è stata scattata, non di adesso.
    // `giro`: la sessione (sale a ogni SELFIE ↔ CORPO e a ogni pausa): un risultato di un giro vecchio non vale più.
    private struct ScattoX {
        let giro: Int
        let proiezione: ProiezioneX?
        let giunture: [String: SIMD3<Float>]               // CORPO: lo scheletro di ARKit così com'è
        let corrette: [String: SIMD3<Float>]               // 15.0 (29): e corretto coi punti di Vision (quello disegnato)
        let faccia: SIMD3<Float>?
        let fermo: Bool                                    // 15.0 (33): il telefono era fermo (vedi telefonoFermo)
    }
    private var giro = 0
    private var scattoMani: ScattoX?
    private var scattoPersone: ScattoX?
    // 15.0 (28): l'anatomia costruita (le scelte si possono vestire) e le altre persone già caricate sulla scheda grafica
    private var costruito = false
    private var altrePronte = false
    // 15.0 (29) · CORPO (il signore, 16 dic: «la ripresa corpo è pessima»). ARKit da vicino o con la persona seduta sbaglia: la mette in
    // piedi, la testa bassa. 15.0 (31): le giunture le mette il suo 2D dove le vede; `giuntureCorrette` quelle disegnate.
    // `giuntureViste`: le giunture che Vision (o il 2D di ARKit) vede (15.0 (32): gli arti non visti si nascondono, il busto senza le
    // anche si taglia). Quando ARKit perde la persona e Vision la vede, la persona resta con Vision (`principaleVision`, come le altre
    // persone ma col modello intero).
    private var giuntureCorrette: [String: SIMD3<Float>] = [:]
    private var sollevateCorpo: [String: SIMD3<Float>] = [:]   // 15.0 (30): le giunture disegnate dell'immagine prima (SollevaX)
    private var controCorpo: [String: Int] = [:]               // 15.0 (30): da quante immagini ARKit indica l'altra posizione
    // 15.0 (31): lo scheletro 2D di ARKit (vedi Scheletro2DX): i filtri sullo schermo, l'ultima similitudine dal 3D al 2D e quando,
    // e quando ha dato l'ultima volta la persona principale senza il 3D (allora è lui a guidarla, non Vision)
    private var filtri2D: [String: (x: SIMD2<Float>, dx: SIMD2<Float>)] = [:]
    private var filtro2DA: TimeInterval = 0
    private var simile2D: (cDa: SIMD2<Float>, cA: SIMD2<Float>, k: SIMD2<Float>)?
    private var simile2DA: TimeInterval = 0
    private var simile2DPiatta = false
    private var principaleDa2D: TimeInterval = 0
    private var sollevateSelfie: [String: SIMD3<Float>] = [:]  // 15.0 (30): lo stesso, col SELFIE (la persona intera)
    // 15.0 (30): quando Vision (15.0 (31): o il 2D di ARKit) ha visto per l'ultima volta ogni giuntura (15.0 (32): tutte, non solo
    // quelle delle gambe: braccia e busto si mostrano solo se si vedono)
    private var giuntureViste: [String: TimeInterval] = [:]
    // 15.0 (32): l'ultima foto mandata a Vision per le persone (15 al secondo a qualunque velocità della fotocamera)
    private var ultimePersone: TimeInterval = 0
    // 15.0 (32): la misura del viso del SELFIE (-viso: le immagini col viso agganciato, quelle col viso fermo identico all'immagine
    // prima, il tratto fermo più lungo) e del ritardo (-ritardo: le immagini lavorate, quelle arrivate oltre 50 ms dopo la foto, il
    // ritardo più lungo). Per la testa che il 17 dic (104 s del video) è rimasta un secondo di lato al viso vero
    private var visN = 0, visFermi = 0, visBuco: TimeInterval = 0, visFermoDa: TimeInterval = 0
    private var visoPrima: simd_float4x4?
    private var ritN = 0, ritLenti = 0, ritMax: CFTimeInterval = 0
    private lazy var principaleVision = AltraPersonaX(principale)
    private var principaleDaVision = false
    // 15.0 (29): la misura di Vision e dell'aggancio. -persone: le analisi delle persone, quelle senza nessuno, il ritardo più lungo;
    // -aggancio: le immagini con la persona da ARKit, quelle senza nessuna persona principale, il tratto più lungo senza
    private var perN = 0, perVuote = 0, perMax: TimeInterval = 0
    private var agArkit = 0, agNessuno = 0, agBuco: TimeInterval = 0, agDa: TimeInterval = 0
    private let codaMani = DispatchQueue(label: "it.discosizer.jarvis.raggix.mani", qos: .userInitiated)
    private let codaPersone = DispatchQueue(label: "it.discosizer.jarvis.raggix.persone", qos: .userInitiated)
    private var lente: CGPoint?                           // spostata col dito (in punti); nil: segue la persona
    // 15.0 (33) · la profondità del selfie (vedi ProfonditaX): la taratura e l'esame (su una coda a parte, una mappa alla volta),
    // le ultime tre mappe col viso di quel momento (per la mano), l'ultimo esame, da quando la testa è nascosta e la misura:
    // -profondita (le mappe, quelle col viso fuori posto, la testa nascosta più a lungo, la lettura scelta) e -scartate (le mani
    // controllate sul viso, quelle scartate)
    private var taraturaProfondita = TaraturaProfonditaX()
    private var profonditaOccupata = false
    private var ultimeMappe: [(mappa: ProfonditaX, viso: [PuntoVisoX], lettura: LetturaProfonditaX, scarto: Float, quando: TimeInterval)] = []
    private var verdettoA: TimeInterval = 0
    private var nascostaDa: TimeInterval = 0
    private var visoPrimaA: TimeInterval = 0
    private var proN = 0, proFuori = 0, proBuco: TimeInterval = 0
    private var scaN = 0, scaVia = 0
    private let codaProfondita = DispatchQueue(label: "it.discosizer.jarvis.raggix.profondita", qos: .userInitiated)
    // 15.0 (33) · l'ultima immagine lavorata (si lavora sempre l'ultima arrivata), il telefono fermo (le persone che spariscono),
    // Vision che rallenta col selfie quando non trova niente, il calore del telefono (e la sua misura, -calore)
    private var ultimaLavorata: TimeInterval = 0
    private var camPrima: (t: TimeInterval, M: simd_float4x4)?
    private var fermoDa: TimeInterval = 0
    private var personeVuote = 0, maniVuote = 0
    private var ultimeMani: TimeInterval = 0
    private var calore = ProcessInfo.ThermalState.nominal
    private var caloreLetto: TimeInterval = 0
    private var calN = 0, calAlto = 0, calMax = 0

    init(stato: StatoRaggiX) { self.stato = stato; super.init() }

    // MARK: Avvio, modo, pausa

    func avvia() {
        scena.rootNode.addChildNode(radice)
        radice.isHidden = true
        stato.mostra([("xr", "RAGGI X · CARICO L'ANATOMIA")])
        Task { @MainActor [weak self] in
            let m = await ArchivioRaggiX.modelli()
            guard let self, !self.fermato else { return }
            guard let m else { self.stato.mostra([("xr", "RAGGI X NON DISPONIBILI")]); self.stato.guasto = true; return }
            self.testaM = m.testa; self.corpoM = m.corpo
            self.costruisci()
            self.creaVelo()
            self.costruito = true
            self.applicaScelte()
            self.precaricaAnatomia()
        }
    }

    /// 15.0 (28): l'anatomia sulla scheda grafica prima di mostrarla (SCNSceneRenderer.prepare, su un filo a parte). Prima SceneKit
    /// caricava i vertici e preparava i materiali al primo disegno: nella 26 il primo disegno si è fermato 204 ms (jarvis_fotogrammi
    /// 563, «-disegno», buco). Nel frattempo resta «CARICO L'ANATOMIA» e la fotocamera scorre. Se SceneKit non risponde entro 3 s si
    /// parte lo stesso, come prima.
    private func precaricaAnatomia() {
        guard let v = vista, v.scene === scena else { anatomiaPronta(); return }   // la vista ha già la nostra scena
        v.prepare([radice], completionHandler: { @Sendable _ in Task { @MainActor in self.anatomiaPronta() } })
        Task { @MainActor [weak self] in
            try? await Task.sleep(for: .seconds(3))
            self?.anatomiaPronta()
        }
    }

    private func anatomiaPronta() {
        guard !pronto, !fermato else { return }
        pronto = true
    }

    /// Il velo sul viso vero (VOLTO), nascosto finché il SELFIE non vede il viso. 15.0 (28): si crea col resto, così si prepara insieme.
    private func creaVelo() {
        guard velo == nil, let dev = vista?.device, let g = ARSCNFaceGeometry(device: dev) else { return }
        g.firstMaterial = MaterialiRaggiX.nuovo("velo", conMandibola: false)
        veloMateriale = g.firstMaterial
        let n = SCNNode(geometry: g)
        n.renderingOrder = 10
        n.isHidden = true
        radice.addChildNode(n); velo = n
    }

    func cambiaModo(_ m: ModoRaggiX) {
        guard m != modo, let v = vista, !fermato else { return }
        modo = m
        if !inPausa, vistaMisurata { avviaSessione(v, m) }
    }

    /// La vista ha la sua misura e la sua scena: parte la sessione del modo scelto (se gli Occhi sono davanti).
    func vistaPronta() {
        vistaMisurata = true
        guard let v = vista, let m = modo, !inPausa, !fermato else { return }
        avviaSessione(v, m)
    }

    private func avviaSessione(_ v: ARSCNView, _ m: ModoRaggiX) {
        giro += 1                                             // 15.0 (28): quello che Vision stava guardando prima non vale più
        visoVisto = 0; corpoVisto = 0; giunture = [:]; lente = nil
        misuraDa = 0; misureFatte = 0
        giuntureSelfie = [:]; tracciaSelfie.azzera(); corpoSelfieVisto = 0; corpoInteroSelfie = false; scambiaSelfie = false; ultimaFaccia = nil
        bustoSelfie = nil; scambiaParziale = false; maniViste = []; maniRelative = [:]; altreViste = 0
        taratura = 0; proiezioneSicura = false; proiezioniPrima = []; tarataUnaVolta = false; taratureFallite = 0
        giuntureCorrette = [:]; giuntureViste = [:]; principaleDaVision = false
        ultimePersone = 0; visoPrima = nil; visFermoDa = 0; principale.taglio = SIMD4<Float>(repeating: 0)   // 15.0 (32)
        taraturaProfondita = TaraturaProfonditaX(); profonditaOccupata = false; ultimeMappe = []; verdettoA = 0; nascostaDa = 0   // 15.0 (33)
        ultimaLavorata = 0; camPrima = nil; fermoDa = 0; personeVuote = 0; maniVuote = 0; ultimeMani = 0
        sollevateCorpo = [:]; sollevateSelfie = [:]; controCorpo = [:]
        filtri2D = [:]; filtro2DA = 0; simile2D = nil; simile2DA = 0; simile2DPiatta = false; principaleDa2D = 0
        principaleVision.vista = 0; principaleVision.bersagli = [:]; principaleVision.giunture = [:]
        principaleVision.persa = false; principaleVision.mancate = 0
        principale.nascondi([])
        for mano in principale.mani { mano.vista = 0; mano.punti = [:]; mano.velocita = [:]; mano.ripartiDisegno() }
        for a in altre { a.vista = 0; a.bersagli = [:]; a.giunture = [:]; a.persa = false; a.mancate = 0; a.persona.mostra(false) }
        principale.mostra(false)
        principale.veloTesta?.isHidden = m == .selfie         // 15.0 (31): col SELFIE il viso ha il suo velo
        switch m {
        case .selfie:
            guard SupportoRaggiX.selfie else { stato.mostra([("xr", "RAGGI X · SERVE LA FOTOCAMERA DAVANTI")]); return }
            let c = ARFaceTrackingConfiguration()
            c.isLightEstimationEnabled = false
            c.maximumNumberOfTrackedFaces = 1
            v.session.run(c, options: [.resetTracking, .removeExistingAnchors])
        case .corpo:
            guard SupportoRaggiX.corpo else { stato.mostra([("xr", "RAGGI X · SERVE LA FOTOCAMERA DIETRO")]); return }
            let c = ARBodyTrackingConfiguration()
            c.automaticSkeletonScaleEstimationEnabled = true
            v.session.run(c, options: [.resetTracking, .removeExistingAnchors])
        }
    }

    func pausa(_ dietro: Bool) {
        inPausa = dietro
        guard let v = vista, !fermato else { return }
        v.vuoleGirare = !dietro
        misuraDa = 0                                          // una finestra a metà non conta
        giro += 1                                             // 15.0 (28): le analisi di prima della pausa non valgono più
        if dietro { v.session.pause(); return }
        guard vistaMisurata, let m = modo else { return }
        // davanti di nuovo: la stessa sessione se il modo è quello; se nel frattempo è cambiato (a voce), quella del modo nuovo
        if let c = v.session.configuration, (m == .selfie ? c is ARFaceTrackingConfiguration : c is ARBodyTrackingConfiguration) {
            v.session.run(c, options: [])
        } else {
            avviaSessione(v, m)
        }
    }

    func ferma() {
        fermato = true
        vista?.session.pause()
        vista?.session.delegate = nil
    }

    @objc func trascina(_ g: UIPanGestureRecognizer) {
        guard scelte.parte == .lente, let v = vista else { return }
        lente = g.location(in: v)
    }

    // MARK: La scena

    private func materiale(_ tipo: String, _ s: StratoRaggiX, testa suTesta: Bool, persona slot: Int) -> SCNMaterial {
        let k = "\(tipo).\(s.rawValue).\(suTesta ? "t" : "c").\(slot)"
        if let m = materiali[k] { return m }
        let m = MaterialiRaggiX.nuovo(tipo, conMandibola: suTesta)
        materiali[k] = m
        materialiPersona[slot, default: []].append(m)
        if suTesta { conOvale.insert(ObjectIdentifier(m)) }
        if suTesta && slot == 0 { materialiTesta.append(m) }
        return m
    }

    private func vec(_ a: [Float]?) -> SIMD3<Float> { guard let a, a.count == 3 else { return .zero }; return SIMD3(a[0], a[1], a[2]) }

    /// Le giunture a riposo del corpo. 16 dic: il polso è il centro del polso della mano (tra radio e ulna), dove lo vedono ARKit e
    /// Vision, così la mano si attacca giusta all'avambraccio.
    private func riposoGiuntura(_ k: String, _ G: [String: [Float]]) -> SIMD3<Float> {
        if k == "polso_dx" || k == "polso_sx", let m = principale.mano(destra: k == "polso_dx"), let w = m.riposo["wrist"] { return w }
        return vec(G[k])
    }

    private func costruisci() {
        guard let t = testaM, let c = corpoM else { return }
        principale.costruisci(testa: t, corpo: c)
    }

    /// Tutte le persone: la principale e le altre.
    private var persone: [PersonaRaggiX] { [principale] + altre.map(\.persona) }

    // MARK: Le scelte del pannello

    func aggiornaScelte(_ s: ScelteRaggiX) {
        guard s != scelte else { return }
        scelte = s
        if s.parte != .lente { lente = nil }
        applicaScelte()
    }

    private func applicaScelte() {
        guard costruito else { return }
        let tipo = scelte.solido ? "solido" : "raggi"
        func veste(_ n: SCNNode, _ s: StratoRaggiX, testa suTesta: Bool, persona slot: Int) {
            n.isHidden = !scelte.accesi.contains(s) || (s == .contorno && scelte.solido)
            n.geometry?.materials = [materiale(s == .contorno ? "raggi" : tipo, s, testa: suTesta, persona: slot)]
        }
        for p in persone {
            for (s, n) in p.nodiTesta { veste(n, s, testa: true, persona: p.slot) }
            for (s, nodi) in p.nodiCorpo { for n in nodi { veste(n, s, testa: false, persona: p.slot) } }
            for m in p.mani { for (s, n) in m.nodi { veste(n, s, testa: false, persona: p.slot) } }   // 16 dic: la mano, strato per strato
            // 15.0 (31): il velo sotto la persona (corpo, testa, mani), col cursore Volto come il viso del SELFIE (e come il mockup).
            // Col SELFIE la testa della persona principale ha già il velo del viso vero (la sua forma esatta): quello del modello no
            // 15.0 (32): da un lato solo (`veloPersona`); il velo del viso vero del SELFIE resta com'era
            let velo = materiale("veloPersona", .contorno, testa: false, persona: p.slot)
            for n in p.nodiVelo { n.geometry?.materials = [velo] }
            for m in p.mani { m.velo?.geometry?.materials = [velo] }
            p.veloTesta?.geometry?.materials = [materiale("veloPersona", .contorno, testa: true, persona: p.slot)]
            p.veloTesta?.isHidden = p.slot == 0 && modo == .selfie
        }
        // i colori e le forme dei raggi (base, bordo, potenza) e i colori del solido: i numeri del mockup; la luce
        let luce = Float(0.25 + scelte.luce / 100 * 1.5), luceSolido = Float(0.55 + scelte.luce / 100 * 0.9)
        func forma(_ s: StratoRaggiX, testa suTesta: Bool) -> SIMD3<Float> {
            switch s {
            case .cranio: return SIMD3(0.011, 0.38, 2.6)
            case .cervello: return SIMD3(0.008, 0.19, 2.4)
            case .muscoli: return suTesta ? SIMD3(0.011, 0.27, 2.4) : SIMD3(0.008, 0.2, 2.4)
            case .occhi: return SIMD3(0.02, 0.45, 2.2)
            case .contorno: return suTesta ? SIMD3(0, 0.9, 4) : SIMD3(0, 0.8, 4)
            case .mano: return SIMD3(0.02, 0.55, 2.4)
            case .scheletro: return SIMD3(0.01, 0.36, 2.6)
            case .organi: return SIMD3(0.012, 0.3, 2.2)
            case .vasi: return SIMD3(0.02, 0.5, 2)
            }
        }
        func coloreSolido(_ s: StratoRaggiX) -> UInt32 {
            switch s {
            case .cranio, .scheletro: return 0xe9e2d6
            case .cervello: return 0xe39aa6
            case .muscoli: return 0xb8433f
            case .occhi: return 0xf2ead8
            case .mano: return 0xede6da
            case .organi: return 0xd98a5a
            case .vasi: return 0xb0405a
            case .contorno: return 0x5aa8ff
            }
        }
        for (k, m) in materiali {
            let parti = k.split(separator: ".")
            guard parti.count == 4, let s = StratoRaggiX(rawValue: String(parti[1])) else { continue }
            // l'ovale della testa vale solo per gli strati della testa (non per la mano né per il corpo)
            let ovale: Float = parti[2] == "t" ? 1 : 0
            if parti[0] == "veloPersona" {                    // 15.0 (31): il velo delle persone, come quello del viso
                MaterialiRaggiX.imposta(m, "xrColore", SIMD4(0, 0, 0, Float(1 - scelte.volto / 100)))
                MaterialiRaggiX.imposta(m, "xrForma", SIMD4(0, 0, 1, ovale))
            } else if parti[0] == "raggi" {
                let c = MaterialiRaggiX.rgb(s.colore), f = forma(s, testa: parti[2] == "t")
                MaterialiRaggiX.imposta(m, "xrColore", SIMD4(c.x, c.y, c.z, luce))
                MaterialiRaggiX.imposta(m, "xrForma", SIMD4(f.x, f.y, f.z, ovale))
            } else {
                let c = MaterialiRaggiX.rgb(coloreSolido(s))
                MaterialiRaggiX.imposta(m, "xrColore", SIMD4(c.x, c.y, c.z, luceSolido))
                MaterialiRaggiX.imposta(m, "xrForma", SIMD4(0, 0, 1, ovale))
            }
        }
        if let v = veloMateriale {
            MaterialiRaggiX.imposta(v, "xrColore", SIMD4(0, 0, 0, Float(1 - scelte.volto / 100)))
            MaterialiRaggiX.imposta(v, "xrForma", SIMD4(0, 0, 1, 1))
        }
        let g = Float(scelte.misure.grandezza / 100)
        let grandezze = SIMD3<Float>(g * Float(scelte.misure.larghezza / 100), g * Float(scelte.misure.altezza / 100), g * Float(scelte.misure.profondita / 100))
        let posto = SIMD3<Float>(Float(scelte.misure.x / 100), Float(scelte.misure.y / 100), Float(scelte.misure.z / 100))
        misure.simdScale = grandezze
        misure.simdPosition = posto
        principale.mMisure = traslazione(posto) * simd_float4x4(diagonal: SIMD4<Float>(grandezze, 1))
    }

    /// Qualche strato della mano acceso (le ossa, i muscoli, i vasi o il contorno): se no le mani non si cercano.
    private var manoAccesa: Bool {
        !scelte.accesi.isDisjoint(with: [.mano, .muscoli, .vasi]) || (scelte.accesi.contains(.contorno) && !scelte.solido)
    }

    // MARK: ARSessionDelegate (ARKit consegna sul main: niente delegateQueue)

    nonisolated func session(_ session: ARSession, didUpdate frame: ARFrame) {
        MainActor.assumeIsolated { self.arriva(frame) }
    }
    nonisolated func session(_ session: ARSession, didFailWithError error: Error) {
        let testo = motivoScansione(error)
        MainActor.assumeIsolated { if !self.fermato { self.stato.mostra([("xr", "RAGGI X · \(testo)")]) } }
    }

    /// 15.0 (33): ARKit consegna ogni immagine sul main. Se il main è rimasto indietro le immagini si accodano (e ARKit ne trattiene
    /// le foto): si lavora subito l'ultima arrivata (`currentFrame`) e quelle più vecchie si saltano. La grafica sta sulla foto che lo
    /// schermo mostra, non su una di prima. La misura -camera conta lo stesso tutte le immagini arrivate.
    private func arriva(_ frame: ARFrame) {
        contaCamera(frame.timestamp)
        var f = frame
        if let ultima = vista?.session.currentFrame, ultima.timestamp > f.timestamp { f = ultima }
        guard f.timestamp > ultimaLavorata else { return }
        ultimaLavorata = f.timestamp
        fotogramma(f)
    }

    private func fotogramma(_ f: ARFrame) {
        guard pronto, !fermato, let v = vista, let m = modo else { return }
        let inizio = CACurrentMediaTime()
        let t = f.timestamp
        let ritardo = inizio - t                              // 15.0 (32): dalla foto a qui (stesso orologio di Vision, vedi -mani)
        aggiornaFermo(f)                                      // 15.0 (33)
        if t - caloreLetto >= 1 { calore = ProcessInfo.processInfo.thermalState; caloreLetto = t }
        aggiornaProiezione(f, v)
        let visibile: Bool
        maniViste = []
        switch m {
        case .selfie:
            visibile = selfie(f, v, t)
            if visibile { agArkit += 1 }
        case .corpo:
            let daARKit = corpo(f, v, t)
            if !daARKit { principaleDal2D(f, v, t) }          // 15.0 (31): senza il 3D, col 2D di ARKit (a ogni immagine)
            principaleDaVision = !daARKit && seguiPrincipaleVision(t, v)
            visibile = daARKit || principaleDaVision
            if daARKit { agArkit += 1 }
        }
        principale.mostra(visibile)
        contaAggancio(t, visibile)
        seguiAltre(t, v)                                      // 16 dic: le altre persone
        let n0 = CACurrentMediaTime()
        maschere(v, visibile: visibile)
        let n1 = CACurrentMediaTime()
        scriviRighe(t)
        mandaAVision(f, v, m, visibile: visibile)
        misura(t, m, lavoro: CACurrentMediaTime() - inizio, nomi: n1 - n0, ritardo: ritardo)
    }

    /// 15.0 (27): la proiezione di questa immagine (coi numeri di ARKit). Ogni 60 immagini la taratura: un punto mezzo metro davanti
    /// alla fotocamera, un po' di lato e in alto: se SceneKit lo mette dove lo mettono i conti va bene; se lo mette allo specchio, è lo
    /// specchio del selfie; se no (anche solo perché il telefono si muoveva tra un'immagine e l'altra) si chiede a SceneKit come prima
    /// e si riprova all'immagine dopo, finché torna.
    private func aggiornaProiezione(_ f: ARFrame, _ v: ARSCNView) {
        let quadro = v.bounds.size
        guard quadro.width > 1, quadro.height > 1 else { proiezione = nil; proiezioneSicura = false; return }
        var p = ProiezioneX(P: f.camera.projectionMatrix(for: .portrait, viewportSize: quadro, zNear: 0.001, zFar: 1000),
                            V: f.camera.viewMatrix(for: .portrait), W: Float(quadro.width), H: Float(quadro.height))
        p.specchio = proiezione?.specchio ?? false
        taratura -= 1
        if taratura <= 0 {
            taratura = 60
            let destra = SIMD3<Float>(p.Vinv.columns.0.x, p.Vinv.columns.0.y, p.Vinv.columns.0.z)
            let su = SIMD3<Float>(p.Vinv.columns.1.x, p.Vinv.columns.1.y, p.Vinv.columns.1.z)
            let prova = p.camera + p.avanti * 0.5 + destra * 0.12 + su * 0.07
            let k = v.projectPoint(SCNVector3(prova.x, prova.y, prova.z))
            let scena = SIMD2<Float>(k.x, k.y)
            // 15.0 (30): coi conti di questa immagine e delle due prima. Col telefono che si muove SceneKit può avere ancora la
            // fotocamera di un'immagine fa: prima la taratura non tornava e si passava alle domande a SceneKit (lente) proprio
            // mentre ci si muoveva (le punte di 52–145 ms della 28)
            var specchio: Bool?
            for q in [p] + proiezioniPrima {
                var dritta = q
                dritta.specchio = false
                let a = dritta.schermo(prova)
                if simd_distance(SIMD2<Float>(a.x, a.y), scena) < 3 { specchio = false; break }
                if simd_distance(SIMD2<Float>(q.W - a.x, a.y), scena) < 3 { specchio = true; break }
            }
            if let sp = specchio {
                p.specchio = sp
                proiezioneSicura = true
                tarataUnaVolta = true
                taratureFallite = 0
            } else if tarataUnaVolta {
                // 15.0 (33): già tornata in questa sessione, i conti restano: sono quelli di ARKit per questa immagine e lo specchio non
                // cambia; una taratura storta è solo SceneKit che ha ancora un'altra immagine (il telefono che si muove). Prima, oltre 8
                // storte di fila, ogni nome e ogni maschera chiedeva a SceneKit (che aspetta il disegno): le punte di «-nomi» (50 ms
                // nella 31) proprio mentre ci si muoveva. Si riprova alla taratura dopo.
                taratureFallite += 1
            } else {
                taratura = 1                                  // si riprova all'immagine dopo
                taratureFallite += 1
                proiezioneSicura = false
            }
        }
        proiezioniPrima = Array(([p] + proiezioniPrima).prefix(2))
        proiezione = p
    }

    /// Un punto del mondo sullo schermo: coi conti se la proiezione è sicura, se no chiedendo a SceneKit.
    private func aSchermo(_ p: SIMD3<Float>, _ v: ARSCNView) -> SIMD3<Float> {
        if proiezioneSicura, let pr = proiezione { return pr.schermo(p) }
        let q = v.projectPoint(SCNVector3(p.x, p.y, p.z))
        return SIMD3<Float>(q.x, q.y, q.z)
    }

    /// La fotocamera nel mondo e dove guarda.
    private func occhio(_ v: ARSCNView) -> (posto: SIMD3<Float>, avanti: SIMD3<Float>)? {
        if proiezioneSicura, let pr = proiezione { return (posto: pr.camera, avanti: pr.avanti) }
        guard let pov = v.pointOfView else { return nil }
        return (posto: pov.simdWorldPosition, avanti: pov.simdWorldFront)
    }

    /// Un valore a un materiale, solo se è cambiato (ogni valore mandato a SceneKit aspetta il suo disegno).
    private func uniforme(_ m: SCNMaterial, _ k: String, _ v: SIMD4<Float>, soglia: Float = 0.0002) {
        let id = ObjectIdentifier(m)
        if let vecchio = valori[id]?[k], simd_distance(vecchio, v) < soglia { return }
        valori[id, default: [:]][k] = v
        MaterialiRaggiX.imposta(m, k, v)
    }

    /// -camera: le immagini che ARKit consegna (15.0 (33): anche quelle saltate perché ne era già arrivata una più nuova).
    private func contaCamera(_ t: TimeInterval) {
        guard misuraDa > 0 else { return }
        if camUltimo > 0 {
            let dt = t - camUltimo
            let mancati = Int((dt * 60).rounded()) - 1
            if mancati > 0 { camPersi += mancati }
            camBuco = max(camBuco, dt)
        }
        camUltimo = t
        camN += 1
    }

    private func misura(_ t: TimeInterval, _ m: ModoRaggiX, lavoro: CFTimeInterval, nomi: CFTimeInterval, ritardo: CFTimeInterval) {
        guard misureFatte < 6, !inPausa else { return }
        let ora = CACurrentMediaTime()
        if misuraDa == 0 {                                    // una finestra nuova, tutto da zero
            misuraDa = ora
            camN = 1; camPersi = 0; camBuco = 0; camUltimo = t        // 15.0 (33): questa immagine è la prima (contaCamera)
            lavN = 0; lavLenti = 0; lavMax = 0; nomN = 0; nomLenti = 0; nomMax = 0
            manN = 0; manLente = 0; manMax = 0
            perN = 0; perVuote = 0; perMax = 0
            agArkit = 0; agNessuno = 0; agBuco = 0; agDa = 0
            visN = 0; visFermi = 0; visBuco = 0; visFermoDa = 0; ritN = 0; ritLenti = 0; ritMax = 0   // 15.0 (32)
            proN = 0; proFuori = 0; proBuco = 0; scaN = 0; scaVia = 0; calN = 0; calAlto = 0; calMax = 0   // 15.0 (33)
            _ = disegni.leggi(daCapo: true)
        }
        ritN += 1
        if ritardo > 0.05 { ritLenti += 1 }
        ritMax = max(ritMax, ritardo)
        calN += 1                                             // 15.0 (33): il calore (0 normale, 1 tiepido, 2 caldo, 3 critico)
        let livello = calore == .critical ? 3 : calore == .serious ? 2 : calore == .fair ? 1 : 0
        if livello >= 2 { calAlto += 1 }
        calMax = max(calMax, livello)
        lavN += 1
        if lavoro > 0.008 { lavLenti += 1 }
        lavMax = max(lavMax, lavoro)
        nomN += 1
        if nomi > 0.004 { nomLenti += 1 }
        nomMax = max(nomMax, nomi)
        let durata = ora - misuraDa
        guard durata >= 10 else { return }
        // 16.0 (1) (24 dic): una finestra che si chiude tardi ha dentro una pausa (l'app fuori, un foglio di iOS davanti): non sono
        // immagini perse. Si butta e se ne apre un'altra
        guard durata < 12 else { misuraDa = 0; return }
        let d = disegni.leggi()
        let nome = m == .selfie ? "xray-selfie" : "xray-corpo"
        let f = Fotogrammi.condiviso
        f.riga(nome + "-disegno", durata: durata, fotogrammi: d.quante, persi: max(0, Int((durata * 60).rounded()) - d.quante), buco: d.buco, hz: 60)
        f.riga(nome + "-camera", durata: durata, fotogrammi: camN, persi: camPersi, buco: camBuco, hz: 60)
        f.riga(nome + "-lavoro", durata: durata, fotogrammi: lavN, persi: lavLenti, buco: lavMax, hz: 60)
        f.riga(nome + "-nomi", durata: durata, fotogrammi: nomN, persi: nomLenti, buco: nomMax, hz: 60)
        // 15.0 (27): -mani: le analisi delle mani arrivate (fotogrammi), quelle arrivate più di 50 ms dopo la foto (persi), il ritardo
        // più lungo (buco). Esempio: 10 s con la mano alzata, 450 analisi = 45 al secondo
        if manN > 0 { f.riga(nome + "-mani", durata: durata, fotogrammi: manN, persi: manLente, buco: manMax, hz: 60) }
        // 15.0 (29): -persone (le analisi di Vision delle persone: quante, quante senza nessuno, il ritardo più lungo) e -aggancio
        // (le immagini con la persona da ARKit, quelle senza persona principale, il tratto più lungo senza). Esempio CORPO: 600
        // immagini, 400 da ARKit, 50 senza nessuno: le altre 150 tenute con Vision
        if perN > 0 { f.riga(nome + "-persone", durata: durata, fotogrammi: perN, persi: perVuote, buco: perMax, hz: 60) }
        if agDa > 0 { agBuco = max(agBuco, t - agDa) }
        f.riga(nome + "-aggancio", durata: durata, fotogrammi: agArkit, persi: agNessuno, buco: agBuco, hz: 60)
        // 15.0 (32): -ritardo (le immagini lavorate, quelle arrivate oltre 50 ms dopo la foto, il ritardo più lungo: la grafica sta
        // sopra la foto che lo schermo mostra solo se arriva in tempo) e, col SELFIE, -viso (le immagini col viso agganciato, quelle
        // col viso identico all'immagine prima, il tratto fermo più lungo). Esempio: 600 agganciate, 0 ferme: ARKit lo segue sempre
        f.riga(nome + "-ritardo", durata: durata, fotogrammi: ritN, persi: ritLenti, buco: ritMax, hz: 60)
        if m == .selfie { f.riga(nome + "-viso", durata: durata, fotogrammi: visN, persi: visFermi, buco: visBuco, hz: 60) }
        // 15.0 (33): -profondita (le mappe del sensore arrivate, quelle col viso di ARKit fuori posto, la testa nascosta più a lungo;
        // sezioni = la lettura scelta, 0 finché non è tarata: vedi LetturaProfonditaX.numero), -scartate (le mani del selfie
        // controllate sul viso, quelle scartate perché lì il sensore vede il viso e non una mano) e -calore (le immagini, quelle col
        // telefono caldo o critico; sezioni = il calore più alto: 0 normale, 1 tiepido, 2 caldo, 3 critico)
        if m == .selfie, proN > 0 {
            f.riga(nome + "-profondita", durata: durata, fotogrammi: proN, persi: proFuori, buco: proBuco, hz: 15,
                   sezioni: taraturaProfondita.lettura?.numero ?? 0)
        }
        if m == .selfie, scaN > 0 { f.riga(nome + "-scartate", durata: durata, fotogrammi: scaN, persi: scaVia, buco: 0, hz: 60) }
        f.riga(nome + "-calore", durata: durata, fotogrammi: calN, persi: calAlto, buco: 0, hz: 60, sezioni: calMax)
        misureFatte += 1
        misuraDa = 0
    }

    /// 15.0 (33): il telefono fermo, dalla fotocamera di ARKit tra un'immagine e l'altra: gira meno di 0,35 radianti al secondo (20°)
    /// e si sposta meno di 15 cm al secondo, da almeno 0,15 s. Col selfie ARKit dà solo come gira (lo spostamento resta zero).
    private func aggiornaFermo(_ f: ARFrame) {
        let M = f.camera.transform, t = f.timestamp
        defer { camPrima = (t: t, M: M) }
        guard let p = camPrima, t > p.t, t - p.t < 0.2 else { fermoDa = 0; return }
        let dt = Float(t - p.t)
        let dq = simd_quatf(M) * simd_quatf(p.M).inverse
        let angolo = 2 * acos(min(1, abs(dq.real)))
        let spostamento = simd_distance(SIMD3<Float>(M.columns.3.x, M.columns.3.y, M.columns.3.z),
                                        SIMD3<Float>(p.M.columns.3.x, p.M.columns.3.y, p.M.columns.3.z))
        if angolo / dt < 0.35, spostamento / dt < 0.15 {
            if fermoDa == 0 { fermoDa = t }
        } else {
            fermoDa = 0
        }
    }

    private func telefonoFermo(_ t: TimeInterval) -> Bool { fermoDa > 0 && t - fermoDa >= 0.15 }

    /// 15.0 (29): il conto dell'aggancio per la misura (le immagini senza persona principale e il tratto più lungo senza).
    private func contaAggancio(_ t: TimeInterval, _ visibile: Bool) {
        guard misuraDa > 0 else { return }
        if visibile {
            if agDa > 0 { agBuco = max(agBuco, t - agDa); agDa = 0 }
        } else {
            agNessuno += 1
            if agDa == 0 { agDa = t }
        }
    }

    // MARK: SELFIE: il viso, la mandibola, il busto, le braccia, le mani

    private func selfie(_ f: ARFrame, _ v: ARSCNView, _ t: TimeInterval) -> Bool {
        guard let viso = f.anchors.lazy.compactMap({ $0 as? ARFaceAnchor }).first, viso.isTracked, let tm = testaM else {
            return visoVisto > 0 && t - visoVisto < 0.4
        }
        // 15.0 (32): la misura del viso (-viso): ARKit lo dà agganciato ma fermo, identico all'immagine prima? (il 17 dic, 104 s del
        // video, la testa è rimasta un secondo di lato al viso vero con la scritta TESTA AGGANCIATA)
        if misuraDa > 0 {
            visN += 1
            if let prima = visoPrima, simd_equal(prima, viso.transform) {
                visFermi += 1
                if visFermoDa == 0 { visFermoDa = visoPrimaA }
                visBuco = max(visBuco, t - visFermoDa)
            } else {
                visFermoDa = 0
            }
        }
        visoPrima = viso.transform
        visoPrimaA = t
        // 15.0 (33) (104 s del video del 17 dic: la testa di lato al viso con TESTA AGGANCIATA): il sensore TrueDepth dice dov'è
        // davvero il viso. Se ARKit lo mette fuori posto, la testa si nasconde e la riga torna a CERCO IL VISO finché ARKit non torna
        // sul viso (si vede dalla mappa dopo)
        mandaProfondita(f, v, viso, t)
        if testaFuoriPosto(t) {
            visoVisto = 0
            ultimaFaccia = nil
            return false
        }
        visoVisto = t
        principale.mostraSoloTesta(false)                     // 15.0 (31): col SELFIE la persona principale ha sempre il busto
        ultimaFaccia = SIMD3<Float>(viso.transform.columns.3.x, viso.transform.columns.3.y, viso.transform.columns.3.z)
        // il modello sugli occhi veri: la loro distanza dà la misura della persona, il loro centro la posizione (nel viso)
        let oS = vec(tm.intest.occhi?["sx"]), oD = vec(tm.intest.occhi?["dx"])
        let vS = SIMD3<Float>(viso.leftEyeTransform.columns.3.x, viso.leftEyeTransform.columns.3.y, viso.leftEyeTransform.columns.3.z)
        let vD = SIMD3<Float>(viso.rightEyeTransform.columns.3.x, viso.rightEyeTransform.columns.3.y, viso.rightEyeTransform.columns.3.z)
        let dM = simd_distance(oS, oD), dV = simd_distance(vS, vD)
        if dM > 0, dV > 0 { scala += (min(1.25, max(0.8, dV / dM)) - scala) * 0.1 }
        let H = viso.transform * traslazione((vS + vD) / 2) * scalatura(scala) * traslazione(-(oS + oD) / 2)
        principale.poniTesta(H)
        // la bocca: aperta del tutto = 0,45 radianti di mandibola
        let aperta = viso.blendShapes[.jawOpen]?.floatValue ?? 0
        bocca += (min(1, max(0, aperta)) * 0.45 - bocca) * 0.5
        let perno = vec(tm.intest.perno)
        for m in materialiTesta { uniforme(m, "xrMandibola", SIMD4(perno.x, perno.y, perno.z, bocca)) }
        // il velo sul viso vero (VOLTO): di solito già creato col resto (15.0 (28)); se no qui, come prima
        if velo == nil {
            creaVelo()
            if velo != nil { applicaScelte() }
        }
        if let n = velo, let g = n.geometry as? ARSCNFaceGeometry {
            g.update(from: viso.geometry)
            n.simdTransform = viso.transform
            if !veloAcceso { n.isHidden = false; veloAcceso = true }
        }
        // il busto: davanti alla fotocamera e diritto, girato di un quarto con la testa (il collo gira, le spalle quasi no)
        let collo = vec(tm.intest.collo)
        let pc = H * SIMD4<Float>(collo.x, collo.y, collo.z, 1)
        let Pc = SIMD3<Float>(pc.x, pc.y, pc.z)
        let cam4 = f.camera.transform.columns.3
        var avanti = SIMD3<Float>(cam4.x, cam4.y, cam4.z) - Pc
        avanti.y = 0
        let z = simd_length(avanti) > 0.01 ? simd_normalize(avanti) : SIMD3<Float>(0, 0, 1)
        let x = simd_normalize(simd_cross(SIMD3<Float>(0, 1, 0), z))
        let dritto = simd_quatf(simd_float3x3(columns: (x, SIMD3<Float>(0, 1, 0), z)))
        let q = simd_slerp(dritto, simd_quatf(viso.transform), 0.25)
        let B = traslazione(Pc) * simd_float4x4(q) * scalatura(scala) * traslazione(-collo)
        bustoSelfie = B
        // 15.0 (30): i punti di Vision del corpo da disegnare in questa immagine, continui (TracciaX); senza Vision recente si riparte
        if corpoSelfieVisto > 0, t - corpoSelfieVisto < 0.5 {
            giuntureSelfie = tracciaSelfie.giunture(t)
        } else {
            giuntureSelfie = [:]
            tracciaSelfie.riparti()
        }
        // 15 dic: la persona intera (lontana, telefono appoggiato): busto, braccia e gambe sui punti di Vision; da vicino come prima
        if corpoSelfieVisto > 0, t - corpoSelfieVisto < 0.5, posaCorpoSelfie(collo: Pc, camera: SIMD3<Float>(cam4.x, cam4.y, cam4.z)) {
            corpoInteroSelfie = true
        } else {
            corpoInteroSelfie = false
            sollevateSelfie = [:]
            principale.poniTutti(B)
            bracciaSelfie(B, t)                               // 16 dic: le braccia seguono la mano (o il braccio visto da Vision)
        }
        // 16 dic: le mani. Quella vista da Vision (solo da vicino) piegata dita per dita; le altre sull'avambraccio
        if !corpoInteroSelfie {
            for mano in principale.mani where mano.vista > 0 && t - mano.vista < 0.35 && !mano.punti.isEmpty {
                let a = principale.matrice(mano.destra ? "avambraccio_dx" : "avambraccio_sx")
                if mano.posa(mano.disegno(t), avambraccio: a) { maniViste.insert(mano.destra) }
            }
        }
        principale.maniSuiPolsi(tranne: maniViste)
        return true
    }

    /// 16 dic (il signore: «la mano… il braccio non si capisce, vorrei che seguisse»): da vicino col SELFIE ogni braccio va dalla spalla
    /// del busto alla mano vista da Vision, col gomito dove sta di solito (in giù e in fuori) o dove Vision vede il gomito; senza la mano,
    /// al polso del corpo visto da Vision (anche senza le anche); se no resta giù, come prima.
    private func bracciaSelfie(_ B: simd_float4x4, _ t: TimeInterval) {
        guard let cm = corpoM, let G = cm.intest.giunture else { return }
        func r(_ k: String) -> SIMD3<Float> { riposoGiuntura(k, G) }
        let bx = PoseRaggiX.asse(B, 0), by = PoseRaggiX.asse(B, 1), bz = PoseRaggiX.asse(B, 2)
        let parziale = corpoSelfieVisto > 0 && t - corpoSelfieVisto < 0.5
        if parziale, let sS = giuntureSelfie["spalla_sx"], let sD = giuntureSelfie["spalla_dx"] {
            let lati = simd_dot(sS - sD, bx)                  // +x del busto = la sinistra della persona
            if abs(lati) > 0.04 { scambiaParziale = lati < 0 }
        }
        let scambia = scambiaParziale
        let punti = giuntureSelfie                            // 15.0 (30): continue (TracciaX); prima i punti grezzi, 15 al secondo
        func visto(_ k: String) -> SIMD3<Float>? {
            guard parziale else { return nil }
            guard scambia else { return punti[k] }
            if k.hasSuffix("_sx") { return punti[String(k.dropLast(3)) + "_dx"] }
            if k.hasSuffix("_dx") { return punti[String(k.dropLast(3)) + "_sx"] }
            return punti[k]
        }
        let avantiR = SIMD3<Float>(0, 0, 1)                   // il modello guarda verso +z
        for lato in ["dx", "sx"] {
            guard let iB = indiceSegmento["braccio_\(lato)"], let iA = indiceSegmento["avambraccio_\(lato)"] else { continue }
            let rS = r("spalla_\(lato)"), rE = r("gomito_\(lato)"), rW = r("polso_\(lato)")
            let S = PoseRaggiX.punto(B, rS), Er = PoseRaggiX.punto(B, rE), Wr = PoseRaggiX.punto(B, rW)
            var bersaglio: SIMD3<Float>?
            if let m = principale.mano(destra: lato == "dx"), m.vista > 0, t - m.vista < 0.35, let w = m.disegno(t)["wrist"] {
                bersaglio = w
            } else {
                bersaglio = visto("polso_\(lato)")
            }
            guard let W = bersaglio else { continue }
            let fuori: Float = lato == "sx" ? 1 : -1
            let polo = visto("gomito_\(lato)").map { $0 - S } ?? (bx * (0.6 * fuori) - by - bz * 0.3)
            let E = PoseRaggiX.gomito(spalla: S, polso: W, lu: simd_distance(S, Er), lf: simd_distance(Er, Wr), polo: polo)
            if let cr = cornice(rS, rE, laterale: nil, avanti: avantiR), let cv = cornice(S, E, laterale: nil, avanti: bz) {
                let s = min(1.4, max(0.6, simd_distance(S, E) / max(0.001, simd_distance(rS, rE))))
                principale.poni(iB, cv.matrice(scala: s) * cr.matrice(scala: 1).inverse)
            }
            if let cr = cornice(rE, rW, laterale: nil, avanti: avantiR), let cv = cornice(E, W, laterale: nil, avanti: bz) {
                let s = min(1.4, max(0.6, simd_distance(E, W) / max(0.001, simd_distance(rE, rW))))
                principale.poni(iA, cv.matrice(scala: s) * cr.matrice(scala: 1).inverse)
            }
        }
    }

    // MARK: 15.0 (33) · SELFIE: la profondità vera (TrueDepth)

    /// A ogni mappa del sensore (circa 15 al secondo, insieme alla foto) il viso di ARKit in 111 punti (uno ogni 11 vertici: dove cade
    /// sull'immagine grezza, come i punti di Vision, e a che distanza) e la mappa vanno alla coda della profondità: copia piccola,
    /// taratura, esame (circa 1 ms, fuori dal main). Una mappa alla volta; il risultato torna in `riceviProfondita`.
    private func mandaProfondita(_ f: ARFrame, _ v: ARSCNView, _ viso: ARFaceAnchor, _ t: TimeInterval) {
        guard !profonditaOccupata, proiezioneSicura, let pr = proiezione, let dati = f.capturedDepthData,
              abs(f.capturedDepthDataTimestamp - t) < 0.034 else { return }
        let quadro = v.bounds.size
        guard quadro.width > 1, quadro.height > 1 else { return }
        let inversa = f.displayTransform(for: .portrait, viewportSize: quadro).inverted()   // dallo schermo all'immagine grezza
        let vertici = viso.geometry.vertices
        let M = viso.transform
        let C = pr.camera, avanti = pr.avanti
        var punti: [PuntoVisoX] = []
        punti.reserveCapacity(vertici.count / 11 + 1)
        for i in stride(from: 0, to: vertici.count, by: 11) {
            let w4 = M * SIMD4<Float>(vertici[i], 1)
            let w = SIMD3<Float>(w4.x, w4.y, w4.z)
            let z = simd_dot(w - C, avanti)
            guard z > 0.05 else { continue }
            let s = pr.schermo(w)
            let n = CGPoint(x: CGFloat(s.x / pr.W), y: CGFloat(s.y / pr.H)).applying(inversa)
            punti.append(PuntoVisoX(q: SIMD2<Float>(Float(n.x), Float(n.y)), z: z, r: simd_distance(w, C)))
        }
        guard punti.count >= 15 else { return }
        let faccia = punti
        // nonisolated(unsafe): la mappa passa alla coda della profondità e qui non si tocca più (come la foto per Vision)
        nonisolated(unsafe) let mappa = dati.depthDataMap
        let lato = SIMD2<Float>(Float(f.camera.imageResolution.width), Float(f.camera.imageResolution.height))
        let prima = taraturaProfondita
        let g = giro
        profonditaOccupata = true
        codaProfondita.async {
            var tar = prima
            let piccola = ProfonditaX(mappa)
            if let piccola { _ = tar.esamina(faccia, mappa: piccola, immagine: lato) }
            let esito = tar
            Task { @MainActor in self.riceviProfondita(esito, mappa: piccola, viso: faccia, quando: t, giro: g) }
        }
    }

    private func riceviProfondita(_ tar: TaraturaProfonditaX, mappa: ProfonditaX?, viso: [PuntoVisoX], quando: TimeInterval, giro g: Int) {
        profonditaOccupata = false
        guard g == giro, !fermato, modo == .selfie else { return }
        taraturaProfondita = tar
        if misuraDa > 0 { proN += 1 }
        guard let mappa, let l = tar.lettura, let e = tar.ultimo else { return }
        verdettoA = quando
        if misuraDa > 0, e.fuori { proFuori += 1 }
        ultimeMappe.append((mappa: mappa, viso: viso, lettura: l, scarto: e.scarto, quando: quando))
        if ultimeMappe.count > 3 { ultimeMappe.removeFirst(ultimeMappe.count - 3) }
    }

    /// La testa va nascosta: l'ultimo esame (di al massimo 0,25 s fa) dice che il viso di ARKit non è sul viso vero.
    private func testaFuoriPosto(_ t: TimeInterval) -> Bool {
        let fuori = taraturaProfondita.storto && verdettoA > 0 && t - verdettoA < 0.25
        if fuori {
            if nascostaDa == 0 { nascostaDa = t }
            if misuraDa > 0 { proBuco = max(proBuco, t - nascostaDa) }
        } else {
            nascostaDa = 0
        }
        return fuori
    }

    /// La mappa (col viso di quel momento) più vicina alla foto delle mani, entro 0,1 s.
    private func mappaVicina(_ quando: TimeInterval) -> (mappa: ProfonditaX, viso: [PuntoVisoX], lettura: LetturaProfonditaX, scarto: Float, quando: TimeInterval)? {
        guard let m = ultimeMappe.min(by: { abs($0.quando - quando) < abs($1.quando - quando) }), abs(m.quando - quando) <= 0.1 else { return nil }
        return m
    }

    /// Vision (15.0 (27): due code, così le mani non aspettano il corpo). Le mani: col SELFIE a ogni immagine (appena l'analisi di
    /// prima è finita), fino a due; nel CORPO un'immagine sì e una no, quelle della persona che segue ARKit. Le persone: 15 volte al
    /// secondo in tutti e due i modi (la persona intera e le braccia col SELFIE, le altre persone, anche quelle in un video). Con la
    /// persona intera col SELFIE le mani non si cercano.
    /// 15.0 (33): col SELFIE Vision rallenta quando non trova niente: dopo 10 analisi senza mani, 10 al secondo (prima a ogni immagine,
    /// circa 40 al secondo anche a vuoto: la 31 ne faceva 38 al secondo, quasi tutte oltre 50 ms); dopo 8 analisi senza persone, 5 al
    /// secondo (nella finestra delle 104 s 121 su 121 erano vuote). Appena trova qualcosa torna come prima. Col telefono caldo
    /// (ProcessInfo: serio o critico) meno analisi: mani 15 al secondo (CORPO una immagine su 4), persone 5 (CORPO 8). Vision e il
    /// viso di ARKit lavorano sullo stesso processore neurale: meno analisi a vuoto, più spazio al viso.
    private func mandaAVision(_ f: ARFrame, _ v: ARSCNView, _ m: ModoRaggiX, visibile: Bool) {
        conta += 1
        let davanti = m == .selfie
        let caldo = calore == .serious || calore == .critical
        let quanteMani: Int
        if davanti {
            let passo: TimeInterval = caldo ? 1.0 / 15 : (maniVuote >= 10 ? 1.0 / 10 : 0)
            quanteMani = visibile && manoAccesa && !corpoInteroSelfie && f.timestamp - ultimeMani >= passo - 0.004 ? 2 : 0
        } else {
            quanteMani = conta % (caldo ? 4 : 2) == 0 && manoAccesa && corpoVisto > 0 && f.timestamp - corpoVisto < 0.4 ? 2 : 0
        }
        let cercaMani = quanteMani > 0 && !maniOccupate
        // 15.0 (31): le persone 15 volte al secondo in tutti e due i modi. 15.0 (32): contate col tempo della foto, non con le immagini:
        // il CORPO va a 60 o a 30 immagini al secondo (il 17 dic alle 16:25 a 60: con «una sì e una no» erano 30 analisi al secondo)
        let passoPersone: TimeInterval = davanti ? (caldo || personeVuote >= 8 ? 1.0 / 5 : 1.0 / 15) : (caldo ? 1.0 / 8 : 1.0 / 15)
        let cercaPersone = f.timestamp - ultimePersone >= passoPersone - 0.004 && !personeOccupate
        guard cercaMani || cercaPersone else { return }
        vistaImmagine = f.displayTransform(for: .portrait, viewportSize: v.bounds.size)      // l'app è solo in verticale
        // nonisolated(unsafe): l'immagine passa alle code di Vision e qui non si tocca più (come LiDAR)
        nonisolated(unsafe) let immagine = f.capturedImage
        let quando = f.timestamp
        let fx = f.camera.intrinsics[0][0]
        let lato = SIMD2<Float>(Float(f.camera.imageResolution.width), Float(f.camera.imageResolution.height))
        let scatto = ScattoX(giro: giro, proiezione: proiezioneSicura ? proiezione : nil, giunture: giunture,
                             corrette: giuntureCorrette.isEmpty ? giunture : giuntureCorrette, faccia: ultimaFaccia,
                             fermo: telefonoFermo(f.timestamp))
        if cercaMani {
            maniOccupate = true
            ultimeMani = quando
            scattoMani = scatto
            codaMani.async {
                let e = VisioneRaggiX.mani(immagine, davanti: davanti, quante: quanteMani)
                Task { @MainActor in self.riceviMani(e, quando: quando, fx: fx, lato: lato) }
            }
        }
        if cercaPersone {
            personeOccupate = true
            ultimePersone = quando
            scattoPersone = scatto
            codaPersone.async {
                let e = VisioneRaggiX.persone(immagine, davanti: davanti)
                Task { @MainActor in self.ricevePersone(e, quando: quando, fx: fx, lato: lato) }
            }
        }
    }

    /// Un punto dello schermo alla distanza `d` davanti alla fotocamera (sul piano perpendicolare a dove guarda): coi conti se la
    /// proiezione è sicura, se no chiedendo a SceneKit.
    private func nelMondo(_ p: CGPoint, distanza d: Float, _ v: ARSCNView) -> SIMD3<Float>? {
        if proiezioneSicura, let pr = proiezione { return pr.nelMondo(p, distanza: d) }
        guard let pov = v.pointOfView else { return nil }
        let rif = pov.simdWorldPosition + pov.simdWorldFront * d
        let z = v.projectPoint(SCNVector3(rif.x, rif.y, rif.z)).z
        let u = v.unprojectPoint(SCNVector3(Float(p.x), Float(p.y), z))
        return SIMD3<Float>(u.x, u.y, u.z)
    }

    /// 15.0 (28): con la fotocamera della foto (`allora`, se tarata); se no come prima, con quella di adesso.
    private func nelMondo(_ p: CGPoint, distanza d: Float, _ v: ARSCNView, _ allora: ProiezioneX?) -> SIMD3<Float>? {
        if let pr = allora { return pr.nelMondo(p, distanza: d) }
        return nelMondo(p, distanza: d, v)
    }
    private func aSchermo(_ p: SIMD3<Float>, _ v: ARSCNView, _ allora: ProiezioneX?) -> SIMD3<Float> {
        if let pr = allora { return pr.schermo(p) }
        return aSchermo(p, v)
    }
    private func occhio(_ v: ARSCNView, _ allora: ProiezioneX?) -> (posto: SIMD3<Float>, avanti: SIMD3<Float>)? {
        if let pr = allora { return (posto: pr.camera, avanti: pr.avanti) }
        return occhio(v)
    }

    /// Dall'immagine grezza della fotocamera (normalizzata) allo schermo (in punti).
    private func convertitore(_ v: ARSCNView) -> (SIMD2<Float>) -> CGPoint {
        let quadro = v.bounds.size
        let trasforma = vistaImmagine
        return { q in
            let n = CGPoint(x: CGFloat(q.x), y: CGFloat(q.y)).applying(trasforma)
            return CGPoint(x: n.x * quadro.width, y: n.y * quadro.height)
        }
    }

    /// Le persone viste da Vision: la principale (col SELFIE quella col viso agganciato, nel CORPO quella che segue ARKit) e le altre.
    private func ricevePersone(_ trovate: [[String: SIMD2<Float>]], quando: TimeInterval, fx: Float, lato: SIMD2<Float>) {
        personeOccupate = false
        let preso = scattoPersone
        scattoPersone = nil
        if misuraDa > 0 {                                     // 15.0 (29): la misura di Vision (-persone)
            perN += 1
            if trovate.isEmpty { perVuote += 1 }
            perMax = max(perMax, CACurrentMediaTime() - quando)
        }
        guard let scatto = preso, scatto.giro == giro, !fermato, let m = modo, let v = vista else { return }
        if m == .selfie { personeVuote = trovate.isEmpty ? personeVuote + 1 : 0 }   // 15.0 (33): Vision rallenta a vuoto
        let allora = scatto.proiezione
        let quadro = v.bounds.size
        let schermo = convertitore(v)
        var rif: CGPoint?
        // 15.0 (31): la persona principale la dà lo scheletro 2D di ARKit (a ogni immagine): Vision non la cambia, la riconosce e
        // basta (così non diventa anche un'«altra» persona disegnata due volte)
        let da2D = m == .corpo && principaleDa2D > 0 && quando - principaleDa2D < 0.3
        if m == .selfie, let faccia = scatto.faccia, visoVisto > 0, quando - visoVisto < 0.5 {
            let p = aSchermo(faccia, v, allora); rif = CGPoint(x: CGFloat(p.x), y: CGFloat(p.y))
        } else if m == .corpo, corpoVisto > 0, quando - corpoVisto < 0.5,
                  let c = SollevaX.centro(scatto.corrette, "spalla_sx", "spalla_dx") ?? scatto.corrette["collo"] {
            // 15.0 (30): il centro delle spalle (il «collo» di Vision è lì; quello di ARKit qualche centimetro più su)
            let p = aSchermo(c, v, allora); rif = CGPoint(x: CGFloat(p.x), y: CGFloat(p.y))
        } else if da2D {
            rif = principaleVision.schermo
        }
        var principaleI: Int?
        if let rif {
            var migliore = CGFloat.greatestFiniteMagnitude
            for (i, pp) in trovate.enumerated() {
                guard let q = m == .selfie ? (pp["naso"] ?? pp["collo"]) : (pp["collo"] ?? pp["naso"]) else { continue }
                let s = schermo(q)
                let d = hypot(s.x - rif.x, s.y - rif.y)
                if d < migliore { migliore = d; principaleI = i }
            }
            if migliore > quadro.width * (m == .selfie ? 0.3 : 0.18) { principaleI = nil }
        }
        if m == .selfie, let i = principaleI, let faccia = scatto.faccia {
            riceviCorpoSelfie(trovate[i], quando: quando, schermo: schermo, faccia: faccia, allora: allora)
        }
        // 15.0 (29) · CORPO: con ARKit, Vision lo corregge (e tiene pronta la persona da Vision); senza ARKit, la persona principale è
        // quella che Vision seguiva già (il collo vicino, entro un quinto dello schermo) o, se no, la più grande
        if m == .corpo {
            if let i = principaleI {
                visteDaVision(trovate[i], scatto: scatto, quando: quando, schermo: schermo, v: v)
                if !da2D, let c = candidato(trovate[i], fx: fx, lato: lato, schermo: schermo) {
                    assegna(c, a: principaleVision, quando: quando, schermo: schermo, v: v, allora: allora)
                }
            } else if rif == nil {
                let tutti = trovate.indices.compactMap { i in candidato(trovate[i], fx: fx, lato: lato, schermo: schermo).map { (i: i, c: $0) } }
                let pv = principaleVision
                var scelto: (i: Int, c: CandidatoX)?
                if pv.vista > 0, quando - pv.vista < 0.6,
                   let s = tutti.min(by: { hypot($0.c.collo.x - pv.schermo.x, $0.c.collo.y - pv.schermo.y) < hypot($1.c.collo.x - pv.schermo.x, $1.c.collo.y - pv.schermo.y) }),
                   hypot(s.c.collo.x - pv.schermo.x, s.c.collo.y - pv.schermo.y) < quadro.width * 0.2 {
                    scelto = s
                }
                if scelto == nil, let piuGrande = tutti.max(by: { $0.c.grandezza < $1.c.grandezza }) {
                    scelto = piuGrande
                    pv.vista = 0                              // 15.0 (30): un'altra persona: si riparte da lei, senza scivolare da quella di prima
                }                                             // 15.0 (30): nessuna persona in questa analisi → resta quella di prima (0,6 s)
                if let s = scelto {
                    principaleI = s.i
                    assegna(s.c, a: pv, quando: quando, schermo: schermo, v: v, allora: allora)
                } else if pv.vista > 0, quando - pv.vista < 0.6 {
                    manca(pv, fermo: scatto.fermo)            // 15.0 (33): col telefono fermo sparisce dopo due analisi senza
                }
            }
        }
        let altrePunti = trovate.enumerated().filter { $0.offset != principaleI }.map { $0.element }
        riceviAltre(altrePunti, quando: quando, fx: fx, lato: lato, schermo: schermo, allora: allora, fermo: scatto.fermo)
    }

    /// 15.0 (33) (il signore, 18 dic: «altre persone che restano fino a 0,6 secondi dopo che la pagina scorre»): una persona che
    /// un'analisi non trova. Col telefono fermo Vision vede bene: due analisi di fila senza (circa 0,13 s) e sparisce (resta pronta:
    /// se torna vicino entro 0,6 s riparte da dov'era, senza salti). Col telefono che si muove le analisi senza non si contano (la
    /// foto mossa: lì restano 0,6 s, niente lampeggi).
    private func manca(_ a: AltraPersonaX, fermo: Bool) {
        guard fermo else { a.mancate = 0; return }
        a.mancate += 1
        if a.mancate >= 2 { a.persa = true }
    }

    /// Il corpo col SELFIE (15 dic, il signore: «agganci la persona e la mostri tutta, con entrambe le fotocamere»): con la frontale ARKit
    /// non segue il corpo (limite di Apple), Vision sì, sull'immagine. I punti tornano nella scena alla distanza del viso (la persona in
    /// piedi davanti al telefono). Servono le spalle; 16 dic: senza le anche (da vicino) servono alle braccia.
    private func riceviCorpoSelfie(_ punti: [String: SIMD2<Float>], quando: TimeInterval, schermo: (SIMD2<Float>) -> CGPoint,
                                   faccia: SIMD3<Float>, allora: ProiezioneX?) {
        guard !fermato, modo == .selfie, let v = vista, let o = occhio(v, allora),
              punti["spalla_sx"] != nil, punti["spalla_dx"] != nil else { return }
        let d = max(0.1, simd_dot(faccia - o.posto, o.avanti))
        var nuovi: [String: SIMD3<Float>] = [:]
        for (k, q) in punti { if let w = nelMondo(schermo(q), distanza: d, v, allora) { nuovi[k] = w } }
        tracciaSelfie.aggiorna(nuovi, quando: quando)
        corpoSelfieVisto = quando
    }

    /// I segmenti sulla persona intera vista da Vision: il busto dal bacino al collo (quello della testa, così sono attaccati) e
    /// rivolto alla fotocamera; braccia e gambe sui loro punti, come nel CORPO. I lati si decidono dal busto (Vision guarda l'immagine
    /// a specchio: la sua «sinistra» può essere la destra della persona). Ogni immagine si va verso gli ultimi punti (15 al secondo).
    private func posaCorpoSelfie(collo Pc: SIMD3<Float>, camera: SIMD3<Float>) -> Bool {
        guard let cm = corpoM, let G = cm.intest.giunture, let iBusto = indiceSegmento["busto"] else { return false }
        let seguiti = giuntureSelfie                          // 15.0 (30): continue (TracciaX); prima il 35% verso l'ultimo punto
        func r(_ k: String) -> SIMD3<Float> { riposoGiuntura(k, G) }
        guard let aS = seguiti["anca_sx"], let aD = seguiti["anca_dx"], let sS = seguiti["spalla_sx"], let sD = seguiti["spalla_dx"] else { return false }
        let bac = (aS + aD) / 2
        let rLat = (r("anca_sx") - r("anca_dx")) + (r("spalla_sx") - r("spalla_dx"))
        guard let rB = cornice(r("bacino"), r("collo"), laterale: rLat, verso: 1),
              let vB = cornice(bac, Pc, laterale: nil, avanti: camera - bac, verso: 1) else { return false }
        // di profilo le spalle quasi si sovrappongono: lì il segno balla e braccia e gambe salterebbero di lato; si decide solo
        // quando sono separate almeno 4 cm (di fronte sono circa 35)
        let lati = simd_dot(sS - sD, vB.x)
        if abs(lati) > 0.04 { scambiaSelfie = lati < 0 }
        let scambia = scambiaSelfie
        let sB = min(1.3, max(0.75, simd_distance(bac, Pc) / max(0.001, simd_distance(r("bacino"), r("collo")))))
        // 15.0 (30): braccia e gambe lunghe come il modello, ognuna esattamente dov'è sullo schermo (SollevaX); prima stavano tutte
        // alla distanza del viso e, puntate verso il telefono, uscivano oltre la mano vera
        var nessuno: [String: Int] = [:]                      // senza ARKit non si conta niente (si resta dalla parte di prima)
        let sollevate = SollevaX.solleva(seguiti, camera: camera, lunghezza: { simd_distance(r($0), r($1)) * sB }, vicino: [:],
                                         prima: sollevateSelfie, davanti: true, contro: &nessuno)
        sollevateSelfie = sollevate
        func g(_ k: String) -> SIMD3<Float>? {
            guard scambia else { return sollevate[k] }
            if k.hasSuffix("_sx") { return sollevate[String(k.dropLast(3)) + "_dx"] }
            if k.hasSuffix("_dx") { return sollevate[String(k.dropLast(3)) + "_sx"] }
            return sollevate[k]
        }
        let busto = vB.matrice(scala: sB) * rB.matrice(scala: 1).inverse
        principale.poni(iBusto, busto)
        for (nome, a, z) in Self.arti {
            guard let i = indiceSegmento[nome] else { continue }
            guard let va = g(a), let vz = g(z), let cr = cornice(r(a), r(z), laterale: nil, avanti: rB.z),
                  let cv = cornice(va, vz, laterale: nil, avanti: vB.z) else {
                // 16 dic: l'avambraccio (o la gamba) che non si vede segue il braccio (o la coscia), non il busto
                principale.poni(i, Self.padri[nome].flatMap { principale.matrice($0) } ?? busto)
                continue
            }
            let s = min(1.3, max(0.75, simd_distance(va, vz) / max(0.001, simd_distance(r(a), r(z)))))
            principale.poni(i, cv.matrice(scala: s) * cr.matrice(scala: 1).inverse)
        }
        return true
    }

    /// 16 dic: le mani viste da Vision → le giunture nel mondo. SELFIE: alla distanza data dalla misura del palmo (avvicinata se il braccio
    /// non ci arriva), destra o sinistra dal lato del busto. CORPO: alla distanza del polso di ARKit più vicino sullo schermo.
    private func riceviMani(_ mani: [[String: SIMD2<Float>]], quando: TimeInterval, fx: Float, lato: SIMD2<Float>) {
        maniOccupate = false
        let preso = scattoMani
        scattoMani = nil
        // la misura: quante analisi arrivano e con che ritardo dalla foto (la fotocamera e Vision contano dallo stesso orologio)
        if misuraDa > 0 {
            let ritardo = CACurrentMediaTime() - quando
            manN += 1
            if ritardo > 0.05 { manLente += 1 }
            manMax = max(manMax, ritardo)
        }
        guard let scatto = preso, scatto.giro == giro, !fermato, let m = modo, let v = vista else { return }
        if m == .selfie { maniVuote = mani.isEmpty ? maniVuote + 1 : 0 }   // 15.0 (33): Vision rallenta a vuoto
        let allora = scatto.proiezione
        guard let o = occhio(v, allora), let cm = corpoM, let G = cm.intest.giunture,
              let mano0 = principale.mani.first, let rW = mano0.riposo["wrist"], let rM = mano0.riposo["middleMCP"] else { return }
        let C = o.posto, avanti = o.avanti
        let schermo = convertitore(v)
        func r(_ k: String) -> SIMD3<Float> { riposoGiuntura(k, G) }
        var prese = Set<Bool>()
        let profonda = m == .selfie ? mappaVicina(quando) : nil   // 15.0 (33): la mappa del sensore della stessa foto (o la più vicina)
        for punti in mani {
            guard let w2 = punti["wrist"], let m2 = punti["middleMCP"] else { continue }
            let pw = schermo(w2)
            let destra: Bool
            var d: Float
            let k: Float
            var polsoAllora: SIMD3<Float>?                     // CORPO: il polso di ARKit nella stessa foto
            if m == .selfie {
                guard let B = bustoSelfie, let tm = testaM else { continue }
                let pixel = simd_length((w2 - m2) * lato)
                guard pixel > 4 else { continue }
                d = min(1.0, max(0.15, fx * simd_distance(rW, rM) * scala / pixel))
                guard let Pw = nelMondo(pw, distanza: d, v, allora), let P1 = nelMondo(pw, distanza: 1, v, allora) else { continue }
                // il lato: rispetto al collo, sull'asse x del busto (+x = la sinistra della persona)
                destra = simd_dot(Pw - PoseRaggiX.punto(B, vec(tm.intest.collo)), PoseRaggiX.asse(B, 0)) < 0
                // il braccio ci deve arrivare: se la mano è più lontana dalla spalla di quanto è lungo il braccio, si avvicina sul suo raggio
                let ls = destra ? "dx" : "sx"
                let S = PoseRaggiX.punto(B, r("spalla_\(ls)")), E = PoseRaggiX.punto(B, r("gomito_\(ls)")), Wr = PoseRaggiX.punto(B, r("polso_\(ls)"))
                let braccio = (simd_distance(S, E) + simd_distance(E, Wr)) * 0.97
                if simd_distance(Pw, S) > braccio, simd_length(P1 - C) > 0.000001 {
                    let u = simd_normalize(P1 - C)
                    let vicino = PoseRaggiX.sulRaggio(C, u, da: S, lungo: braccio, vicino: true)
                    let lontano = PoseRaggiX.sulRaggio(C, u, da: S, lungo: braccio, vicino: false)
                    let nuovo = simd_distance(vicino, Pw) < simd_distance(lontano, Pw) ? vicino : lontano
                    d = min(1.2, max(0.12, simd_dot(nuovo - C, avanti)))
                }
                k = scala
            } else {
                // CORPO: il polso di ARKit più vicino sullo schermo
                var migliore: (destra: Bool, distanza: CGFloat, polso: SIMD3<Float>)?
                for dx in [true, false] {
                    guard let g = scatto.corrette[dx ? "polso_dx" : "polso_sx"] else { continue }   // 15.0 (29): quelli disegnati
                    let p = aSchermo(g, v, allora)
                    let dd = hypot(CGFloat(p.x) - pw.x, CGFloat(p.y) - pw.y)
                    if dd < (migliore?.distanza ?? CGFloat.greatestFiniteMagnitude) { migliore = (destra: dx, distanza: dd, polso: g) }
                }
                guard let mg = migliore, mg.distanza < v.bounds.width * 0.12 else { continue }
                destra = mg.destra
                d = max(0.1, simd_dot(mg.polso - C, avanti))
                k = scalaCorpo
                polsoAllora = mg.polso
            }
            // 15.0 (33) (il signore, 18 dic: la mano disegnata sul viso quando la mano non c'è, 102,6–103 s; la mano dietro la testa
            // disegnata sul viso, aperto dalla 31): il palmo sopra il viso, dove il sensore vede il viso (o più lontano) e non una mano
            // davanti → la mano non c'è o sta dietro la testa: non si disegna (e se c'era, sparisce subito invece di restare 0,35 s)
            if let p = profonda {
                let palmo = ["wrist", "thumbCMC", "indexMCP", "middleMCP", "ringMCP", "littleMCP"].compactMap { punti[$0] }
                let c = TaraturaProfonditaX.manoSulViso(palmo, viso: p.viso, mappa: p.mappa, lettura: p.lettura, scarto: p.scarto, lato: lato)
                if c.misurati > 0, misuraDa > 0 { scaN += 1 }
                if c.dietro >= 3, Float(c.dietro) >= 0.6 * Float(c.misurati) {
                    if misuraDa > 0 { scaVia += 1 }
                    // la mano di quel lato vista lì vicino (entro un quarto dello schermo) è andata dietro la testa: via subito
                    if !prese.contains(destra), let mano = principale.mano(destra: destra), mano.vista > 0, let w = mano.punti["wrist"] {
                        let q = aSchermo(w, v, allora)
                        if hypot(CGFloat(q.x) - pw.x, CGFloat(q.y) - pw.y) < v.bounds.width * 0.25 { mano.vista = 0 }
                    }
                    continue
                }
            }
            guard !prese.contains(destra), let mano = principale.mano(destra: destra),
                  let L = giuntureMano(punti, mano: mano, distanza: d, scala: k, v, schermo: schermo, allora: allora) else { continue }
            prese.insert(destra)
            if let w = polsoAllora {
                // 15.0 (28): nel CORPO la mano rispetto al polso della stessa foto (prima: rispetto al polso di adesso, e la mano
                // restava indietro quanto la persona si era mossa nel frattempo); il filtro lavora sulle dita, il corpo lo segue ARKit
                var rel: [String: SIMD3<Float>] = [:]
                for (q, p) in L { rel[q] = p - w }
                mano.filtra(rel, quando: quando)
                maniRelative[destra] = mano.punti
            } else {
                mano.filtra(L, quando: quando)                // 15.0 (27): One Euro (prima: sempre il 55% verso il nuovo)
            }
        }
    }

    /// Le 21 giunture della mano nel mondo (16 dic): il palmo piatto alla distanza `distanza`, poi ogni dito osso per osso sul raggio
    /// del suo punto, lungo quanto l'osso a riposo (×`scala`): se sullo schermo è più corto, il dito si piega verso il palmo (verso la
    /// fotocamera se il palmo la guarda). Così le dita restano sui punti di Vision e hanno la loro lunghezza vera.
    private func giuntureMano(_ punti: [String: SIMD2<Float>], mano: ManoRaggiX, distanza d: Float, scala k: Float, _ v: ARSCNView,
                              schermo: (SIMD2<Float>) -> CGPoint, allora: ProiezioneX?) -> [String: SIMD3<Float>]? {
        guard let o = occhio(v, allora) else { return nil }
        let C = o.posto
        var piano: [String: SIMD3<Float>] = [:], raggio: [String: SIMD3<Float>] = [:]
        for (q, p) in punti {
            let s = schermo(p)
            guard let a = nelMondo(s, distanza: d, v, allora), let b = nelMondo(s, distanza: 1, v, allora), simd_length(b - C) > 0.000001 else { continue }
            piano[q] = a
            raggio[q] = simd_normalize(b - C)
        }
        guard let W = piano["wrist"], let MM = piano["middleMCP"], let MI = piano["indexMCP"], let ML = piano["littleMCP"] else { return nil }
        var L: [String: SIMD3<Float>] = [:]
        for q in ["wrist", "thumbCMC", "indexMCP", "middleMCP", "ringMCP", "littleMCP"] { if let p = piano[q] { L[q] = p } }
        // la normale del palmo: per la destra (lato dell'indice) × (verso le dita); per la sinistra al contrario
        var np = simd_cross(MI - ML, MM - W)
        if !mano.destra { np = -np }
        let versoCamera = simd_dot(np, C - W) > 0
        let catene: [[String]] = [["thumbCMC", "thumbMP", "thumbIP", "thumbTip"], ["indexMCP", "indexPIP", "indexDIP", "indexTip"],
                                  ["middleMCP", "middlePIP", "middleDIP", "middleTip"], ["ringMCP", "ringPIP", "ringDIP", "ringTip"],
                                  ["littleMCP", "littlePIP", "littleDIP", "littleTip"]]
        for catena in catene {
            for i in 1..<catena.count {
                guard let prima = L[catena[i - 1]], let u = raggio[catena[i]], let ra = mano.riposo[catena[i - 1]], let rb = mano.riposo[catena[i]] else { break }
                L[catena[i]] = PoseRaggiX.sulRaggio(C, u, da: prima, lungo: simd_distance(ra, rb) * k, vicino: versoCamera)
            }
        }
        return L
    }

    // MARK: Le altre persone (16 dic)

    /// 16 dic (il signore: «anche le persone di un video, anche le altre persone… voglio che faccia tutto»): le persone che Vision vede
    /// oltre a quella principale, fino a 3 (le più grandi). Ognuna alla sua distanza, dalla misura del busto o delle spalle (in un video
    /// la persona sembra lontana quanto dice la sua grandezza, e sullo schermo cade giusta), piatta e rivolta alla fotocamera.
    private func riceviAltre(_ trovate: [[String: SIMD2<Float>]], quando: TimeInterval, fx: Float, lato: SIMD2<Float>, schermo: (SIMD2<Float>) -> CGPoint,
                             allora: ProiezioneX?, fermo: Bool) {
        guard let v = vista else { return }
        var candidate = trovate.compactMap { candidato($0, fx: fx, lato: lato, schermo: schermo) }
        var libere = Array(altre.indices)
        if !candidate.isEmpty { preparaAltre() }
        if !candidate.isEmpty, altrePronte {
            candidate.sort { $0.grandezza > $1.grandezza }
            let vicino = v.bounds.width * 0.2
            for c in candidate.prefix(3) {
                guard !libere.isEmpty else { break }
                // la stessa persona di prima (il collo più vicino, entro un quinto dello schermo), se no il posto libero da più tempo
                // (15.0 (33): anche quello di una persona sparita, ma da capo: niente scia da dov'era)
                let seguita = libere.filter { altre[$0].vista > 0 && quando - altre[$0].vista < 0.6 }
                    .min { hypot(altre[$0].schermo.x - c.collo.x, altre[$0].schermo.y - c.collo.y) < hypot(altre[$1].schermo.x - c.collo.x, altre[$1].schermo.y - c.collo.y) }
                let i: Int
                var nuova = false
                if let s = seguita, hypot(altre[s].schermo.x - c.collo.x, altre[s].schermo.y - c.collo.y) < vicino {
                    i = s
                } else if let s = libere.filter({ altre[$0].vista == 0 || quando - altre[$0].vista >= 0.6 || altre[$0].persa })
                            .min(by: { altre[$0].vista < altre[$1].vista }) {
                    i = s
                    nuova = true
                } else {
                    continue
                }
                libere.removeAll { $0 == i }
                assegna(c, a: altre[i], quando: quando, schermo: schermo, v: v, allora: allora, nuova: nuova)
            }
        }
        // 15.0 (33): quelle che questa analisi non ha trovato (anche quando non ha trovato nessuno)
        for i in libere where altre[i].vista > 0 && quando - altre[i].vista < 0.6 && !altre[i].persa { manca(altre[i], fermo: fermo) }
    }

    /// Una persona di Vision: i suoi punti, la distanza (dalla grandezza delle spalle e del busto), il collo sullo schermo, la grandezza
    /// (in pixel). Servono le spalle; 15.0 (31) o, per la sola testa (un primo piano, una foto tessera), i due occhi: la distanza dalla
    /// loro, il «collo» sullo schermo in mezzo agli occhi.
    private typealias CandidatoX = (punti: [String: SIMD2<Float>], distanza: Float, collo: CGPoint, grandezza: Float)
    private func candidato(_ p: [String: SIMD2<Float>], fx: Float, lato: SIMD2<Float>, schermo: (SIMD2<Float>) -> CGPoint) -> CandidatoX? {
        guard let cm = corpoM, let G = cm.intest.giunture else { return nil }
        guard let sS = p["spalla_sx"], let sD = p["spalla_dx"] else {
            guard let tm = testaM, let eS = p["occhio_sx"], let eD = p["occhio_dx"] else { return nil }
            let occhi = simd_distance(vec(tm.intest.occhi?["sx"]), vec(tm.intest.occhi?["dx"]))
            let px = simd_length((eS - eD) * lato)
            guard px > 4, occhi > 0.01 else { return nil }
            return (punti: p, distanza: min(40, max(0.3, fx * occhi / px)), collo: schermo((eS + eD) / 2), grandezza: px * 3)
        }
        func r(_ k: String) -> SIMD3<Float> { riposoGiuntura(k, G) }
        // 15.0 (30): il collo e il bacino di Vision sono il centro delle spalle e quello delle anche: il busto del modello si misura
        // tra gli stessi punti (prima dal suo collo, 6,5 cm più su: la distanza veniva il 13% più lunga)
        let busto = simd_distance((r("spalla_sx") + r("spalla_dx")) / 2, (r("anca_sx") + r("anca_dx")) / 2)
        let spalle = simd_distance(r("spalla_sx"), r("spalla_dx"))
        let collo2 = p["collo"] ?? (sS + sD) / 2
        let pxS = simd_length((sS - sD) * lato)
        var d = pxS > 6 ? fx * spalle / pxS : Float.greatestFiniteMagnitude
        var grandezza = pxS
        if let b = p["bacino"] {
            let pxB = simd_length((collo2 - b) * lato)
            if pxB > 6 { d = min(d, fx * busto / pxB); grandezza = max(grandezza, pxB) }
        }
        guard d < 1000 else { return nil }
        return (punti: p, distanza: min(40, max(0.3, d)), collo: schermo(collo2), grandezza: grandezza)
    }

    /// I punti di una persona di Vision nel mondo (alla sua distanza, piatta e rivolta alla fotocamera), per la persona `a`.
    private func assegna(_ c: CandidatoX, a: AltraPersonaX, quando: TimeInterval, schermo: (SIMD2<Float>) -> CGPoint, v: ARSCNView, allora: ProiezioneX?,
                         nuova: Bool = false) {
        var punti3: [String: SIMD3<Float>] = [:]
        for (k, q) in c.punti { if let w = nelMondo(schermo(q), distanza: c.distanza, v, allora) { punti3[k] = w } }
        if punti3["collo"] == nil, let s1 = punti3["spalla_sx"], let s2 = punti3["spalla_dx"] { punti3["collo"] = (s1 + s2) / 2 }
        if nuova || a.vista == 0 || quando - a.vista >= 0.6 { a.giunture = [:]; a.scambia = false; a.dietro = false; a.traccia.azzera(); a.sollevate = [:] }   // nuova: niente scie
        a.persa = false; a.mancate = 0                        // 15.0 (33): ritrovata
        a.traccia.aggiorna(punti3, quando: quando)
        a.bersagli = punti3
        a.vista = quando
        a.schermo = c.collo
    }

    /// 15.0 (29) · CORPO: le giunture che Vision vede nell'immagine della persona di ARKit. Destra e sinistra: il verso che mette i
    /// punti di Vision più vicini a quelli di ARKit della stessa foto (Vision a volte le scambia). 15.0 (32): Vision dice solo quali
    /// giunture si vedono (`giuntureViste`: gli arti non visti si nascondono, il busto senza le anche si taglia); dove stanno lo dice
    /// il 2D di ARKit (prima le correzioni di Vision spostavano il 3D, che senza il 2D restava anche a persona sparita).
    private static let correggibili: Set<String> = ["occhio_sx", "occhio_dx", "spalla_sx", "spalla_dx", "gomito_sx", "gomito_dx",
                                                    "polso_sx", "polso_dx", "anca_sx", "anca_dx", "ginocchio_sx", "ginocchio_dx",
                                                    "caviglia_sx", "caviglia_dx"]
    private func visteDaVision(_ punti: [String: SIMD2<Float>], scatto: ScattoX, quando: TimeInterval, schermo: (SIMD2<Float>) -> CGPoint, v: ARSCNView) {
        let allora = scatto.proiezione
        let A = scatto.giunture
        func sulloSchermo(_ p: SIMD3<Float>) -> CGPoint { let q = aSchermo(p, v, allora); return CGPoint(x: CGFloat(q.x), y: CGFloat(q.y)) }
        func distanza(_ a: CGPoint, _ b: CGPoint) -> CGFloat { hypot(a.x - b.x, a.y - b.y) }
        var diretto: CGFloat = 0, scambiato: CGFloat = 0
        for base in ["spalla", "gomito", "polso", "anca", "ginocchio", "caviglia", "occhio"] {
            guard let vs = punti[base + "_sx"], let vd = punti[base + "_dx"], let aS = A[base + "_sx"], let aD = A[base + "_dx"] else { continue }
            let ps = schermo(vs), pd = schermo(vd), qs = sulloSchermo(aS), qd = sulloSchermo(aD)
            diretto += distanza(ps, qs) + distanza(pd, qd)
            scambiato += distanza(ps, qd) + distanza(pd, qs)
        }
        let scambia = scambiato < diretto * 0.7
        for k in punti.keys {
            let ka = Self.lato(k, scambia)
            if Self.correggibili.contains(ka) { giuntureViste[ka] = quando }
        }
    }

    /// 15.0 (29) · CORPO: ARKit ha perso la persona, Vision la vede: la persona principale (il modello intero) in posa coi punti di
    /// Vision, come le altre persone. La bocca chiusa, come col corpo di ARKit.
    private func seguiPrincipaleVision(_ t: TimeInterval, _ v: ARSCNView) -> Bool {
        let a = principaleVision
        guard a.vista > 0, t - a.vista < 0.6, !a.persa, !a.bersagli.isEmpty, let camera = occhio(v)?.posto else { return false }
        if !principaleDaVision {                              // appena passata da ARKit a Vision: si parte dai punti nuovi, niente scie
            a.traccia.riparti()
            a.sollevate = corpoVisto > 0 && t - corpoVisto < 1 ? sollevateCorpo : [:]   // 15.0 (30): dalla stessa parte di com'erano con ARKit
        }
        a.giunture = a.traccia.giunture(t)
        guard posaAltra(a, camera: camera) else { return false }
        let c0 = principale.mTesta.columns.0
        scala = simd_length(SIMD3<Float>(c0.x, c0.y, c0.z))
        bocca = 0
        if let tm = testaM {
            let perno = vec(tm.intest.perno)
            for m in materialiTesta { uniforme(m, "xrMandibola", SIMD4(perno.x, perno.y, perno.z, 0)) }
        }
        return true
    }

    /// Le altre persone si costruiscono una volta sola, col modello leggero (letto la prima volta che ne compare una).
    private func preparaAltre() {
        guard altre.isEmpty, !leggeriInArrivo else { return }
        leggeriInArrivo = true
        Task { @MainActor [weak self] in
            let m = await ArchivioRaggiX.leggeri()
            guard let self, !self.fermato, let m else { return }
            for slot in 1...3 {
                let p = PersonaRaggiX(slot: slot)
                p.costruisci(testa: m.testa, corpo: m.corpo)
                p.radice.isHidden = true
                self.scena.rootNode.addChildNode(p.radice)
                self.altre.append(AltraPersonaX(p))
            }
            self.applicaScelte()
            // 15.0 (28): sulla scheda grafica prima di mostrarle (come l'anatomia): la prima persona in più non ferma il disegno
            guard let v = self.vista else { self.altrePronte = true; return }
            v.prepare(self.altre.map(\.persona.radice), completionHandler: { @Sendable _ in Task { @MainActor in self.altrePronte = true } })
            try? await Task.sleep(for: .seconds(3))
            self.altrePronte = true
        }
    }

    /// Ogni immagine le altre persone vanno verso i loro ultimi punti (Vision li dà 15 volte al secondo) e si mettono in posa.
    private func seguiAltre(_ t: TimeInterval, _ v: ARSCNView) {
        var quante = 0
        let camera = occhio(v)?.posto
        for a in altre {
            guard let camera, a.vista > 0, t - a.vista < 0.6, !a.persa, !a.bersagli.isEmpty else { a.persona.mostra(false); continue }
            a.giunture = a.traccia.giunture(t)                // 15.0 (30): continua a ogni immagine (prima: il 35% verso l'ultimo punto)
            let ok = posaAltra(a, camera: camera)
            a.persona.mostra(ok)
            if ok { quante += 1 }
        }
        altreViste = quante
    }

    /// Un'altra persona in posa: il busto dal bacino al collo (il bacino, se non si vede, sotto il collo quanto è lungo il busto: le
    /// persone dalla vita in su, come in un video), braccia e gambe sui loro punti, la testa dagli occhi (o dalle orecchie), le mani
    /// sugli avambracci. Rivolta alla fotocamera; nel CORPO di spalle se i lati di Vision lo dicono (col SELFIE l'immagine è a
    /// specchio: lì i lati si scambiano, come per la persona principale).
    private func posaAltra(_ a: AltraPersonaX, camera: SIMD3<Float>) -> Bool {
        guard let cm = corpoM, let tm = testaM, let G = cm.intest.giunture, let iBusto = a.persona.indiceSegmento["busto"] else { return false }
        func r(_ k: String) -> SIMD3<Float> { riposoGiuntura(k, G) }
        let P0 = a.giunture
        guard let sS0 = P0["spalla_sx"], let sD0 = P0["spalla_dx"] else { return posaSoloTesta(a, camera: camera) }
        a.persona.mostraSoloTesta(false)
        // 15.0 (30): il busto dal centro delle anche al centro delle spalle (gli stessi punti per il modello e per Vision; prima dal
        // bacino al «collo»: quello di Vision sta sulle spalle, quello del modello 6,5 cm più su, e le spalle del modello cadevano
        // sotto quelle vere)
        let col = (sS0 + sD0) / 2
        let rAnche = (r("anca_sx") + r("anca_dx")) / 2, rSpalle = (r("spalla_sx") + r("spalla_dx")) / 2
        let rLat = (r("anca_sx") - r("anca_dx")) + (r("spalla_sx") - r("spalla_dx"))
        let scalaSpalle = simd_distance(sS0, sD0) / max(0.001, simd_distance(r("spalla_sx"), r("spalla_dx")))
        let bac: SIMD3<Float>
        let bacinoVisto: Bool
        if let aS = P0["anca_sx"], let aD = P0["anca_dx"] {
            bac = (aS + aD) / 2; bacinoVisto = true
        } else if let b = P0["bacino"] {
            bac = b; bacinoVisto = true
        } else {
            let f = col - camera
            var giu = simd_cross(sS0 - sD0, f)
            if simd_length(giu) < 0.00001 { giu = SIMD3<Float>(0, -1, 0) }
            giu = simd_normalize(giu)
            if giu.y > 0 { giu = -giu }
            bac = col + giu * simd_distance(rSpalle, rAnche) * min(1.3, max(0.75, scalaSpalle))
            bacinoVisto = false
        }
        guard let rB = cornice(rAnche, rSpalle, laterale: rLat, verso: 1),
              var vB = cornice(bac, col, laterale: nil, avanti: camera - bac, verso: 1) else { return false }
        let lati = simd_dot(sS0 - sD0, vB.x)
        if modo == .selfie {
            if abs(lati) > 0.04 { a.scambia = lati < 0 }
            a.dietro = false
        } else {
            a.scambia = false
            if abs(lati) > 0.04 { a.dietro = lati < 0 }
        }
        if a.dietro, let d = cornice(bac, col, laterale: nil, avanti: bac - camera, verso: 1) { vB = d }
        let scambia = a.scambia
        let sB = bacinoVisto ? min(1.3, max(0.75, simd_distance(bac, col) / max(0.001, simd_distance(rAnche, rSpalle))))
            : min(1.3, max(0.75, scalaSpalle))
        let busto = vB.matrice(scala: sB) * rB.matrice(scala: 1).inverse
        // 15.0 (30): braccia, gambe e occhi lunghi come il modello, ognuno esattamente dov'è sullo schermo (SollevaX): delle due
        // posizioni quella dell'immagine prima, se no verso la fotocamera (lontano se la persona è di spalle). La testa si attacca
        // al collo del busto disegnato
        let colloBusto = PoseRaggiX.punto(busto, r("collo"))
        let occhiR = (vec(tm.intest.occhi?["sx"]) + vec(tm.intest.occhi?["dx"])) / 2
        var nessuno: [String: Int] = [:]                      // senza ARKit non si conta niente (si resta dalla parte di prima)
        var P = SollevaX.solleva(P0, camera: camera, lunghezza: { simd_distance(r($0), r($1)) * sB }, vicino: [:], prima: a.sollevate,
                                 davanti: !a.dietro, contro: &nessuno)
        SollevaX.occhi(&P, camera: camera, da: colloBusto, L: simd_distance(vec(tm.intest.collo), occhiR) * sB,
                       vicino: nil, prima: SollevaX.centro(a.sollevate, "occhio_sx", "occhio_dx"), davanti: !a.dietro, contro: &nessuno)
        a.sollevate = P
        func g(_ k: String) -> SIMD3<Float>? {
            guard scambia else { return P[k] }
            if k.hasSuffix("_sx") { return P[String(k.dropLast(3)) + "_dx"] }
            if k.hasSuffix("_dx") { return P[String(k.dropLast(3)) + "_sx"] }
            return P[k]
        }
        let persona = a.persona
        persona.poni(iBusto, busto)
        // 15.0 (32) (il signore: «solo testa o mezzo busto o in piedi»): un arto di cui Vision non vede i punti non si mostra (prima
        // a riposo, appeso al busto: nel video del 17 dic le braccia uscivano dalle foto e scendevano sulle foto sotto e sul dock)
        var nascosti = Set<String>()
        for (nome, x, z) in Self.arti {
            guard let i = persona.indiceSegmento[nome] else { continue }
            guard let va = g(x), let vz = g(z), let cr = cornice(r(x), r(z), laterale: nil, avanti: rB.z),
                  let cv = cornice(va, vz, laterale: nil, avanti: vB.z) else {
                persona.poni(i, Self.padri[nome].flatMap { persona.matrice($0) } ?? busto)
                nascosti.insert(nome)
                continue
            }
            let s = min(1.3, max(0.75, simd_distance(va, vz) / max(0.001, simd_distance(r(x), r(z)))))
            persona.poni(i, cv.matrice(scala: s) * cr.matrice(scala: 1).inverse)
        }
        // la testa: dal collo del busto al centro degli occhi, il fianco dagli occhi; ferma sugli occhi (`testaSugliOcchi`).
        // Senza gli occhi, dalle orecchie (15.0 (30): anche qui dal collo del busto); se no sul busto
        let oS = vec(tm.intest.occhi?["sx"]), oD = vec(tm.intest.occhi?["dx"]), colloR = vec(tm.intest.collo)
        if let eS = g("occhio_sx"), let eD = g("occhio_dx"), let tst = testaSugliOcchi(collo: colloBusto, sx: eS, dx: eD) {
            persona.poniTesta(tst.matrice)
        } else if let eS = g("orecchio_sx"), let eD = g("orecchio_dx"), let rT = cornice(colloR, (oS + oD) / 2, laterale: oS - oD, verso: 1),
                  let vT = cornice(colloBusto, (eS + eD) / 2, laterale: eS - eD, verso: 1) {
            let sT = min(1.3, max(0.75, simd_distance(colloBusto, (eS + eD) / 2) / max(0.001, simd_distance(colloR, (oS + oD) / 2))))
            persona.poniTesta(vT.matrice(scala: sT) * rT.matrice(scala: 1).inverse)
        } else {
            persona.poniTesta(busto)
        }
        a.persona.maniSuiPolsi()
        // 15.0 (29) (il signore: «nascoste»): le gambe che Vision non vede non si mostrano; 15.0 (32): neanche le braccia (e la mano
        // dell'avambraccio che non si vede), con tutte e due le fotocamere. Senza le anche il busto finisce poco sotto la giuntura vista
        // più in basso (`taglioBusto`): prima scendeva fino alle anche stimate, sotto la foto
        a.persona.nascondi(nascosti)
        a.persona.taglio = bacinoVisto ? SIMD4<Float>(repeating: 0)
            : Self.taglioBusto(spalle: col, su: vB.y, viste: P, busto: simd_distance(rSpalle, rAnche) * sB)
        return true
    }

    /// 15.0 (31) (il signore: «deve poter analizzare ogni tipo di persona a seconda se sia solo testa o mezzo busto o in piedi»): la
    /// sola testa, quando le spalle non si vedono (un primo piano, una foto tessera, un volto in TV). Gli occhi del modello sugli occhi
    /// veri, grande quanto la loro distanza; l'alto dal naso agli occhi (senza il naso, quello della fotocamera); la faccia verso la
    /// fotocamera (se i lati di Vision la girerebbero dall'altra parte, si scambiano). Il corpo e le mani non si mostrano.
    private func posaSoloTesta(_ a: AltraPersonaX, camera: SIMD3<Float>) -> Bool {
        guard let tm = testaM, let eS = a.giunture["occhio_sx"], let eD = a.giunture["occhio_dx"] else { return false }
        let oS = vec(tm.intest.occhi?["sx"]), oD = vec(tm.intest.occhi?["dx"])
        let m = (eS + eD) / 2
        var verso = camera - m
        guard simd_length(verso) > 0.01 else { return false }
        verso = simd_normalize(verso)
        var su: SIMD3<Float>
        if let n = a.giunture["naso"], simd_distance(n, m) > 0.002 {
            su = m - n
        } else if let pr = proiezione {
            su = SIMD3<Float>(pr.Vinv.columns.1.x, pr.Vinv.columns.1.y, pr.Vinv.columns.1.z)
        } else {
            su = SIMD3<Float>(0, 1, 0)
        }
        su -= verso * simd_dot(su, verso)
        guard simd_length(su) > 0.0001 else { return false }
        su = simd_normalize(su)
        var lat = eS - eD
        guard simd_length(lat) > 0.001 else { return false }
        if simd_dot(simd_cross(lat, su), verso) < 0 { lat = -lat }
        // gli occhi comandano: l'alto si raddrizza sulla loro linea (con la testa girata il naso va di lato; provato: occhi esatti)
        let latN = simd_normalize(lat)
        su -= latN * simd_dot(su, latN)
        guard simd_length(su) > 0.0001 else { return false }
        su = simd_normalize(su)
        let occhiR = (oS + oD) / 2
        guard let rT = cornice(occhiR, occhiR + SIMD3<Float>(0, 0.1, 0), laterale: oS - oD, verso: 1),
              let vT = cornice(m, m + su * 0.1, laterale: lat, verso: 1) else { return false }
        let sT = min(1.3, max(0.75, simd_distance(eS, eD) / max(0.001, simd_distance(oS, oD))))
        a.persona.poniTesta(vT.matrice(scala: sT) * rT.matrice(scala: 1).inverse)
        a.persona.mostraSoloTesta(true)
        a.persona.taglio = SIMD4<Float>(repeating: 0)         // 15.0 (32): il taglio è del busto (qui nascosto), non della testa
        return true
    }

    /// Il nome dall'altro lato se `scambia` (sx ↔ dx), se no lo stesso.
    nonisolated static func lato(_ k: String, _ scambia: Bool) -> String {
        guard scambia else { return k }
        if k.hasSuffix("_sx") { return String(k.dropLast(3)) + "_dx" }
        if k.hasSuffix("_dx") { return String(k.dropLast(3)) + "_sx" }
        return k
    }

    // MARK: CORPO: lo scheletro di ARKit muove i segmenti, la testa e le mani

    private static let nomiARKit: [String: String] = [
        "bacino": "hips_joint", "collo": "neck_1_joint", "occhio_sx": "left_eye_joint", "occhio_dx": "right_eye_joint",
        "spalla_sx": "left_arm_joint", "gomito_sx": "left_forearm_joint", "polso_sx": "left_hand_joint",
        "spalla_dx": "right_arm_joint", "gomito_dx": "right_forearm_joint", "polso_dx": "right_hand_joint",
        "anca_sx": "left_upLeg_joint", "ginocchio_sx": "left_leg_joint", "caviglia_sx": "left_foot_joint",
        "anca_dx": "right_upLeg_joint", "ginocchio_dx": "right_leg_joint", "caviglia_dx": "right_foot_joint"]
    private static let indiciARKit: [String: Int] = {
        let nomi = ARSkeletonDefinition.defaultBody3D.jointNames
        var out: [String: Int] = [:]
        for (k, n) in nomiARKit { if let i = nomi.firstIndex(of: n) { out[k] = i } }
        return out
    }()
    /// 15.0 (31): le giunture nello scheletro 2D di ARKit (vedi Scheletro2DX).
    private static let indici2D: [String: Int] = {
        let nomi = ARSkeletonDefinition.defaultBody2D.jointNames
        var out: [String: Int] = [:]
        for (k, n) in Scheletro2DX.nomi { if let i = nomi.firstIndex(of: n) { out[k] = i } }
        return out
    }()

    /// 15.0 (31): i punti dello scheletro 2D di ARKit in questa immagine (normalizzati sull'immagine grezza, origine in alto a sinistra,
    /// come quelli di Vision): solo le giunture che ARKit segue davvero e dentro l'immagine.
    private func punti2D(_ f: ARFrame) -> [String: SIMD2<Float>] {
        guard let sk = f.detectedBody?.skeleton else { return [:] }
        let L = sk.jointLandmarks
        var out: [String: SIMD2<Float>] = [:]
        for (k, i) in Self.indici2D where i < L.count && sk.isJointTracked(i) {
            let q = L[i]
            guard q.x.isFinite, q.y.isFinite, q.x >= 0, q.x <= 1, q.y >= 0, q.y <= 1 else { continue }
            out[k] = q
        }
        return out
    }

    /// 15.0 (31): dall'immagine grezza allo schermo con la trasformazione di questa immagine.
    private func schermoDi(_ f: ARFrame, _ v: ARSCNView) -> (SIMD2<Float>) -> CGPoint {
        let quadro = v.bounds.size
        let tr = f.displayTransform(for: .portrait, viewportSize: quadro)
        return { q in
            let n = CGPoint(x: CGFloat(q.x), y: CGFloat(q.y)).applying(tr)
            return CGPoint(x: n.x * quadro.width, y: n.y * quadro.height)
        }
    }

    /// 15.0 (31) · CORPO: le giunture del 3D di ARKit portate esattamente dove le vede il suo 2D (vedi Scheletro2DX), alla distanza
    /// del 3D; quelle che il 2D non vede seguono il 3D portato sull'immagine. Sullo schermo filtrate (One Euro). Le giunture viste dal
    /// 2D contano come viste (15.0 (32): tutte; quelle fuori dall'inquadratura si nascondono, a ogni immagine). Senza il 2D da più di
    /// 0,3 s (15.0 (32), prima mezzo secondo): nil, e la persona di ARKit non si disegna.
    private func suiPunti2D(_ f: ARFrame, _ v: ARSCNView, _ t: TimeInterval, continuo: Bool) -> [String: SIMD3<Float>]? {
        guard let o = occhio(v), let rad = giunture["bacino"] else { return nil }
        let schermo = schermoDi(f, v)
        var visti: [String: SIMD2<Float>] = [:]
        for (k, q) in punti2D(f) { let s2 = schermo(q); visti[k] = SIMD2<Float>(Float(s2.x), Float(s2.y)) }
        // il 3D sullo schermo: in prospettiva, o «piatto» intorno al bacino alla sua distanza. Il 3D che non combacia (una persona in
        // foto: la misura sbagliata di 10 volte) in prospettiva si deforma (un adulto a mezzo metro): lì si usa piatto (provato: i
        // piedi fuori inquadratura entro 2 punti)
        let zRad = max(0.1, simd_dot(rad - o.posto, o.avanti))
        func proiettati(piatti: Bool) -> [String: SIMD2<Float>] {
            var out: [String: SIMD2<Float>] = [:]
            if piatti, let pr = proiezione {
                let q0 = aSchermo(rad, v)
                let destra = SIMD3<Float>(pr.Vinv.columns.0.x, pr.Vinv.columns.0.y, pr.Vinv.columns.0.z)
                let su = SIMD3<Float>(pr.Vinv.columns.1.x, pr.Vinv.columns.1.y, pr.Vinv.columns.1.z)
                let fuoco = pr.P.columns.1.y * pr.H / 2       // la focale in punti di schermo
                for (k, p) in giunture {
                    let d = p - rad
                    out[k] = SIMD2<Float>(q0.x + fuoco * simd_dot(d, destra) / zRad, q0.y - fuoco * simd_dot(d, su) / zRad)
                }
            } else {
                for (k, p) in giunture { let q = aSchermo(p, v); out[k] = SIMD2<Float>(q.x, q.y) }
            }
            return out
        }
        func similitudine(_ pr: [String: SIMD2<Float>]) -> (cDa: SIMD2<Float>, cA: SIMD2<Float>, k: SIMD2<Float>)? {
            var da: [SIMD2<Float>] = [], a: [SIMD2<Float>] = []
            for (k, s2) in visti { if let q = pr[k] { da.append(q); a.append(s2) } }
            return Scheletro2DX.simile(da, a)
        }
        if visti.count >= 4, let s0 = similitudine(proiettati(piatti: false)) {
            let n = simd_length(s0.k)
            if n < 0.8 || n > 1.25, proiezione != nil, let s1 = similitudine(proiettati(piatti: true)) {
                simile2D = s1; simile2DPiatta = true
            } else {
                simile2D = s0; simile2DPiatta = false
            }
            simile2DA = t
        }
        // 15.0 (32): senza il 2D da 0,3 s la persona non c'è più (prima 0,5 s, poi il 3D da solo: il 17 dic, 44 e 48 s del video,
        // ARKit teneva una persona sparita, disegnata sulla tastiera e sopra il testo di una pagina)
        guard let sim = simile2D, t - simile2DA < 0.3 else { simile2D = nil; return nil }
        for k in visti.keys { giuntureViste[k] = t }          // 15.0 (32): tutte (prima solo le gambe)
        if !continuo { filtri2D = [:] }
        let dt = Float(max(0.004, min(0.1, t - filtro2DA)))
        filtro2DA = t
        let suSchermo = proiettati(piatti: simile2DPiatta)
        // la profondità: quella del 3D, con le differenze fra le giunture in scala con la misura vera (la persona in foto è un decimo
        // di quello che ARKit crede: anche le sue sporgenze avanti e indietro), poi `normalizza` la porta grande come un adulto
        let scala = simd_length(sim.k)
        var out: [String: SIMD3<Float>] = [:]
        for (k, p) in giunture {
            guard let s2 = visti[k] ?? suSchermo[k].map({ Scheletro2DX.applica(sim, $0) }) else { continue }
            let fl = Scheletro2DX.filtra(filtri2D[k], s2, dt: dt)
            filtri2D[k] = fl
            let z = max(0.1, zRad + (simd_dot(p - o.posto, o.avanti) - zRad) * scala)
            if let w = nelMondo(CGPoint(x: CGFloat(fl.x.x), y: CGFloat(fl.x.y)), distanza: z, v) { out[k] = w }
        }
        return out.count >= 8 ? out : nil
    }

    /// 15.0 (31) · CORPO senza il 3D di ARKit (mezzo busto, seduti, la sola testa: il 3D vuole la persona intera) ma col suo 2D: la
    /// persona principale la dà il 2D, a ogni immagine (prima solo Vision, 7 volte e mezza al secondo), come una persona di Vision.
    private func principaleDal2D(_ f: ARFrame, _ v: ARSCNView, _ t: TimeInterval) {
        let punti = punti2D(f)
        guard !punti.isEmpty else { return }
        let schermo = schermoDi(f, v)
        let fx = f.camera.intrinsics[0][0]
        let lato = SIMD2<Float>(Float(f.camera.imageResolution.width), Float(f.camera.imageResolution.height))
        guard let c = candidato(punti, fx: fx, lato: lato, schermo: schermo) else { return }
        let pv = principaleVision
        if principaleDa2D == 0 || t - principaleDa2D > 0.3 { pv.vista = 0 }   // il 2D riprende: si parte dai suoi punti, niente scie
        assegna(c, a: pv, quando: t, schermo: schermo, v: v, allora: nil)
        principaleDa2D = t
    }
    /// Gli arti: il segmento, la giuntura di partenza e quella d'arrivo.
    private static let arti: [(String, String, String)] = [
        ("braccio_dx", "spalla_dx", "gomito_dx"), ("avambraccio_dx", "gomito_dx", "polso_dx"),
        ("braccio_sx", "spalla_sx", "gomito_sx"), ("avambraccio_sx", "gomito_sx", "polso_sx"),
        ("coscia_dx", "anca_dx", "ginocchio_dx"), ("gamba_dx", "ginocchio_dx", "caviglia_dx"),
        ("coscia_sx", "anca_sx", "ginocchio_sx"), ("gamba_sx", "ginocchio_sx", "caviglia_sx")]
    /// 16 dic: il segmento che un arto segue quando i suoi punti non si vedono (l'avambraccio il braccio, la gamba la coscia).
    private static let padri: [String: String] = ["avambraccio_dx": "braccio_dx", "avambraccio_sx": "braccio_sx",
                                                   "gamba_dx": "coscia_dx", "gamba_sx": "coscia_sx"]

    private func corpo(_ f: ARFrame, _ v: ARSCNView, _ t: TimeInterval) -> Bool {
        if veloAcceso { velo?.isHidden = true; veloAcceso = false }
        guard let b = f.anchors.lazy.compactMap({ $0 as? ARBodyAnchor }).first, b.isTracked, let cm = corpoM, let tm = testaM,
              let G = cm.intest.giunture, let iBusto = indiceSegmento["busto"] else { return corpoVisto > 0 && t - corpoVisto < 0.4 }
        let mt = b.skeleton.jointModelTransforms
        let continuo = corpoVisto > 0 && t - corpoVisto < 0.4
        for (k, i) in Self.indiciARKit where i < mt.count {
            let p4 = b.transform * mt[i].columns.3
            let p = SIMD3<Float>(p4.x, p4.y, p4.z)
            if let vecchio = giunture[k], continuo { giunture[k] = vecchio + (p - vecchio) * 0.6 } else { giunture[k] = p }
        }
        func r(_ k: String) -> SIMD3<Float> { riposoGiuntura(k, G) }
        let rAnche = (r("anca_sx") + r("anca_dx")) / 2, rSpalle = (r("spalla_sx") + r("spalla_dx")) / 2
        let c4 = f.camera.transform.columns.3, camera = SIMD3<Float>(c4.x, c4.y, c4.z)
        // 15.0 (31): le giunture esattamente dove le vede lo scheletro 2D di ARKit (vedi Scheletro2DX). Poi la persona alla distanza in
        // cui è grande come un adulto. 15.0 (32): senza il 2D la persona di ARKit non si disegna (prima il suo 3D da solo, corretto
        // coi punti di Vision: il 3D resta anche quando la persona è sparita, il 17 dic sulla tastiera e sopra il testo); se Vision la
        // vede ancora, la tiene Vision (`seguiPrincipaleVision`)
        guard let sul2D = suiPunti2D(f, v, t, continuo: continuo) else { return false }
        let P = Scheletro2DX.normalizza(sul2D, camera: camera, busto: simd_distance(rAnche, rSpalle))
        giuntureCorrette = P
        guard let aS = P["anca_sx"], let aD = P["anca_dx"], let sS = P["spalla_sx"], let sD = P["spalla_dx"] else { return false }
        // il busto: 15.0 (30) dal centro delle anche al centro delle spalle (gli stessi punti per il modello, Vision e ARKit; prima
        // dal bacino al «collo», che ognuno mette in un posto suo: il busto si accorciava e le spalle cadevano sotto quelle vere),
        // il fianco da anche e spalle
        let anche = (aS + aD) / 2, spalle = (sS + sD) / 2
        let rLat = (r("anca_sx") - r("anca_dx")) + (r("spalla_sx") - r("spalla_dx")), vLat = (aS - aD) + (sS - sD)
        guard let rB = cornice(rAnche, rSpalle, laterale: rLat, verso: 1), let vB = cornice(anche, spalle, laterale: vLat, verso: 1) else { return false }
        corpoVisto = t
        let sB = min(1.3, max(0.75, simd_distance(anche, spalle) / max(0.001, simd_distance(rAnche, rSpalle))))
        scalaCorpo = sB
        let busto = vB.matrice(scala: sB) * rB.matrice(scala: 1).inverse
        principale.poni(iBusto, busto)
        // 15.0 (30): braccia, gambe e occhi lunghi come il modello, ognuno esattamente dov'è sullo schermo (SollevaX); delle due
        // posizioni possibili quella più vicina alla distanza di ARKit (se sono quasi pari, quella dell'immagine prima)
        principale.mostraSoloTesta(false)
        let prima = continuo ? sollevateCorpo : [:]
        if !continuo { controCorpo = [:] }
        var Q = SollevaX.solleva(P, camera: camera, lunghezza: { simd_distance(r($0), r($1)) * sB }, vicino: P, prima: prima, davanti: true,
                                 contro: &controCorpo)
        let colloBusto = PoseRaggiX.punto(busto, r("collo"))  // la testa si attacca qui (vedi `testaSugliOcchi`)
        let occhiR = (vec(tm.intest.occhi?["sx"]) + vec(tm.intest.occhi?["dx"])) / 2
        SollevaX.occhi(&Q, camera: camera, da: colloBusto, L: simd_distance(vec(tm.intest.collo), occhiR) * sB,
                       vicino: SollevaX.centro(P, "occhio_sx", "occhio_dx"), prima: SollevaX.centro(prima, "occhio_sx", "occhio_dx"), davanti: true,
                       contro: &controCorpo)
        sollevateCorpo = Q
        giuntureCorrette = Q                                  // quelle disegnate (le mani si attaccano a questi polsi)
        for (nome, a, z) in Self.arti {
            guard let i = indiceSegmento[nome] else { continue }
            guard let va = Q[a], let vz = Q[z], let cr = cornice(r(a), r(z), laterale: nil, avanti: rB.z),
                  let cv = cornice(va, vz, laterale: nil, avanti: vB.z) else { principale.poni(i, busto); continue }
            let s = min(1.3, max(0.75, simd_distance(va, vz) / max(0.001, simd_distance(r(a), r(z)))))
            principale.poni(i, cv.matrice(scala: s) * cr.matrice(scala: 1).inverse)
        }
        // la testa: dal collo del busto al centro degli occhi, il fianco dagli occhi; ferma sugli occhi (vedi `testaSugliOcchi`)
        if let eS = Q["occhio_sx"], let eD = Q["occhio_dx"], let tst = testaSugliOcchi(collo: colloBusto, sx: eS, dx: eD) {
            principale.poniTesta(tst.matrice)
            scala = tst.scala
        } else {
            principale.poniTesta(busto)
        }
        bocca = 0
        let perno = vec(tm.intest.perno)
        for m in materialiTesta { uniforme(m, "xrMandibola", SIMD4(perno.x, perno.y, perno.z, 0)) }
        // 16 dic: le mani. Quella vista da Vision (le dita), spostata col polso di ARKit; le altre sull'avambraccio
        for mano in principale.mani where mano.vista > 0 && t - mano.vista < 0.35 {
            guard let rel = maniRelative[mano.destra], let w = Q[mano.destra ? "polso_dx" : "polso_sx"] else { continue }
            var L: [String: SIMD3<Float>] = [:]
            for (k, p) in mano.liscia(rel, t, w: 40) { L[k] = p + w }   // 15.0 (30): le dita continue (le analisi sono 15–30 al secondo)
            let a = principale.matrice(mano.destra ? "avambraccio_dx" : "avambraccio_sx")
            if mano.posa(L, avambraccio: a) { maniViste.insert(mano.destra) }
        }
        principale.maniSuiPolsi(tranne: maniViste)
        // 15.0 (29) (il signore: «nascoste»): le gambe che non si vedono (seduto, sotto il tavolo, fuori dall'inquadratura) non si
        // mostrano. 15.0 (30): una giuntura vista negli ultimi 0,5 s conta come vista (un'analisi che la perde non fa lampeggiare la
        // gamba). 15.0 (32) (il signore: «solo testa o mezzo busto o in piedi»): anche le braccia (prima a riposo, appese fuori dalla
        // foto) e, senza le anche viste, il busto finisce poco sotto la giuntura vista più in basso (`taglioBusto`)
        let viste = Set(giuntureViste.filter { t - $0.value < 0.5 }.keys)
        principale.nascondi(Self.artiNascosti(viste), maniViste: maniViste)
        principale.taglio = Self.taglioBusto(spalle: spalle, su: vB.y, viste: Q.filter { viste.contains($0.key) },
                                             busto: simd_distance(rAnche, rSpalle) * sB)
        return true
    }

    /// 15.0 (29): le gambe da nascondere, dalle giunture viste: la coscia si vede col ginocchio (o la caviglia), la gamba con la
    /// caviglia. 15.0 (32): e le braccia allo stesso modo: il braccio col gomito (o il polso), l'avambraccio col polso.
    nonisolated static func artiNascosti(_ viste: Set<String>) -> Set<String> {
        let coppie: [(sopra: String, sotto: String, medio: String, fondo: String)] = [("coscia_", "gamba_", "ginocchio_", "caviglia_"),
                                                                                       ("braccio_", "avambraccio_", "gomito_", "polso_")]
        var via = Set<String>()
        for l in ["sx", "dx"] {
            for (sopra, sotto, medio, fondo) in coppie {
                let m = viste.contains(medio + l), f = viste.contains(fondo + l)
                if !m && !f { via.insert(sopra + l) }
                if !f { via.insert(sotto + l) }
            }
        }
        return via
    }

    /// 15.0 (32) (il signore, 17 dic: «basta errori e risultati come questo»; nel video le persone delle foto dalla vita in su avevano
    /// il busto intero, fino alle anche stimate, sopra le foto sotto e sul dock): il taglio del busto quando le anche non si vedono
    /// (vedi PersonaRaggiX.taglio). Lungo il busto (`su`, dal centro delle spalle) la giuntura vista più in basso (il polso con la
    /// mano: un quinto del busto più giù); il busto resta pieno fino a 8 cm sopra un terzo del busto (35%) più giù, poi è buio.
    /// Esempio: un primo piano con le spalle, busto 48 cm: pieno fino a 9 cm sotto le spalle, buio da 17. Niente taglio con le anche
    /// (o il bacino) viste, o con una giuntura vista all'altezza delle anche o più giù (le ginocchia: la persona c'è tutta).
    nonisolated static func taglioBusto(spalle: SIMD3<Float>, su: SIMD3<Float>, viste: [String: SIMD3<Float>], busto L: Float) -> SIMD4<Float> {
        let niente = SIMD4<Float>(repeating: 0)
        guard L > 0.01, abs(simd_length(su) - 1) < 0.01 else { return niente }
        if viste["anca_sx"] != nil || viste["anca_dx"] != nil || viste["bacino"] != nil { return niente }
        var giu: Float = 0
        for (k, p) in viste { giu = max(giu, simd_dot(spalle - p, su) + (k.hasPrefix("polso") ? 0.2 * L : 0)) }
        guard giu < L else { return niente }
        let o = spalle - su * (giu + 0.35 * L)
        return SIMD4<Float>(su.x, su.y, su.z, -simd_dot(su, o))
    }

    /// 15.0 (29): la testa dal collo agli occhi, ferma con gli occhi del modello sugli occhi della persona. Prima si fermava sul collo:
    /// se la grandezza toccava il limite (0,75–1,3) gli occhi restavano più in basso (nel video del 16 dic le orbite sulla bocca).
    /// 15.0 (30): il collo è quello del busto disegnato (non quello di ARKit o di Vision, che ognuno mette in un posto suo: Vision
    /// sulle spalle, 6,5 cm sotto quello del modello): la testa attaccata al collo del busto, senza vuoti, e grande quanto il corpo.
    private func testaSugliOcchi(collo col: SIMD3<Float>, sx eS: SIMD3<Float>, dx eD: SIMD3<Float>) -> (matrice: simd_float4x4, scala: Float)? {
        guard let tm = testaM else { return nil }
        let oS = vec(tm.intest.occhi?["sx"]), oD = vec(tm.intest.occhi?["dx"]), colloR = vec(tm.intest.collo)
        let occhiR = (oS + oD) / 2, occhiP = (eS + eD) / 2
        guard let rT = cornice(colloR, occhiR, laterale: oS - oD, verso: 1), let vT = cornice(col, occhiP, laterale: eS - eD, verso: 1) else { return nil }
        let sT = min(1.3, max(0.75, simd_distance(col, occhiP) / max(0.001, simd_distance(colloR, occhiR))))
        let r = CorniceX(o: occhiR, x: rT.x, y: rT.y, z: rT.z), v = CorniceX(o: occhiP, x: vT.x, y: vT.y, z: vT.z)
        return (matrice: v.matrice(scala: sT) * r.matrice(scala: 1).inverse, scala: sT)
    }

    // MARK: Le cornici (origine e tre assi) per portare il modello sulla persona

    private func cornice(_ a: SIMD3<Float>, _ b: SIMD3<Float>, laterale: SIMD3<Float>?, avanti: SIMD3<Float>? = nil, verso: Float = -1) -> Cornice? {
        PoseRaggiX.cornice(a, b, laterale: laterale, avanti: avanti, verso: verso)
    }

    private func traslazione(_ v: SIMD3<Float>) -> simd_float4x4 { PoseRaggiX.traslazione(v) }
    private func scalatura(_ s: Float) -> simd_float4x4 { simd_float4x4(diagonal: SIMD4(s, s, s, 1)) }

    // MARK: Le maschere (ovale, lente, metà) e i nomi

    /// 15.0 (27): tutto coi conti (ProiezioneX e le matrici delle persone), niente domande a SceneKit; ai materiali solo i valori
    /// cambiati, e l'ovale solo a quelli della testa (agli altri non serve).
    private func maschere(_ v: ARSCNView, visibile: Bool) {
        let W = Float(v.bounds.width), H = Float(v.bounds.height)
        guard W > 1, H > 1, let o = occhio(v) else { return }
        let nelCorpo = modo == .corpo
        func schermo(_ p: SIMD3<Float>) -> SIMD3<Float> { aSchermo(p, v) }
        func ndc(_ x: Float, _ y: Float) -> SIMD2<Float> { SIMD2(x / W * 2 - 1, 1 - y / H * 2) }
        let bacino = vec(corpoM?.intest.giunture?["bacino"])
        // la lente (una sola, per tutti): segue la persona principale, o il dito
        let cPrincipale = PoseRaggiX.punto(principale.mTesta * principale.mMisure, SIMD3<Float>(0, -0.02, 0.01))
        let scPrincipale = schermo(cPrincipale)
        var lenteV = SIMD4<Float>(0, 0, 0, 1)
        var anello: (centro: CGPoint, raggio: CGFloat)?
        if scelte.parte == .lente {
            let centro: CGPoint
            if let l = lente {
                centro = l
            } else if nelCorpo, let b = principale.matrice("busto") {
                let p = schermo(PoseRaggiX.punto(b, bacino + SIMD3<Float>(0, 0.236, 0.05))); centro = CGPoint(x: CGFloat(p.x), y: CGFloat(p.y))
            } else {
                centro = CGPoint(x: CGFloat(scPrincipale.x), y: CGFloat(scPrincipale.y))
            }
            let r = min(W, H) * 0.3
            let q = ndc(Float(centro.x), Float(centro.y))
            lenteV = SIMD4(q.x, q.y, r / W * 2, r / H * 2)
            anello = (centro: centro, raggio: CGFloat(r))
        }
        let sfuma = Float(max(0.02, scelte.sfuma / 100 * 0.8))
        // ogni persona: il suo ovale (dalla sua testa) e la sua metà (il piano della persona: la testa del SELFIE, il busto nel CORPO
        // e delle altre persone), nel mondo; resta la metà scelta sullo schermo
        var pianoPrincipale: SIMD4<Float>?
        for p in persone where p.slot == 0 || p.visibile {
            let c = p.slot == 0 ? cPrincipale : PoseRaggiX.punto(p.mTesta * p.mMisure, SIMD3<Float>(0, -0.02, 0.01))
            let sc = p.slot == 0 ? scPrincipale : schermo(c)
            var lato = simd_cross(simd_normalize(c - o.posto), SIMD3<Float>(0, 1, 0))
            if simd_length(lato) < 0.1 { lato = SIMD3<Float>(1, 0, 0) }
            let s1 = schermo(c + simd_normalize(lato) * 0.1)
            let perMetro = max(1, simd_length(SIMD2(s1.x - sc.x, s1.y - sc.y)) / 0.1)
            let cc = ndc(sc.x, sc.y)
            let st = p.slot == 0 ? scala : simd_length(SIMD3<Float>(p.mTesta.columns.0.x, p.mTesta.columns.0.y, p.mTesta.columns.0.z))
            let ovale = SIMD4<Float>(cc.x, cc.y, max(0.02, 0.118 * st * perMetro / W * 2), max(0.02, 0.158 * st * perMetro / H * 2))
            var piano = SIMD4<Float>(1, 0, 0, 0), meta: Float = 0
            if scelte.parte == .sinistra || scelte.parte == .destra {
                let busto = p.matrice("busto")
                let usaBusto = (nelCorpo || p.slot != 0) && busto != nil
                let rif = usaBusto ? (busto ?? p.mTesta) : p.mTesta
                let P = usaBusto ? PoseRaggiX.punto(rif, bacino + SIMD3<Float>(0, 0.136, 0)) : c
                let asse = rif * SIMD4<Float>(1, 0, 0, 0)
                var n = SIMD3<Float>(asse.x, asse.y, asse.z)
                if simd_length(n) > 0.0001 {
                    n = simd_normalize(n)
                    let segno: Float = schermo(P + n * 0.05).x >= schermo(P).x ? 1 : -1       // n verso destra o sinistra sullo schermo
                    n *= scelte.parte == .sinistra ? -segno : segno                          // si tiene la metà verso cui punta n
                    piano = SIMD4(n.x, n.y, n.z, -simd_dot(n, P))
                    meta = 1
                }
            }
            if p.slot == 0, meta > 0 { pianoPrincipale = piano }
            var tutti = materialiPersona[p.slot] ?? []
            if p.slot == 0, let vm = veloMateriale { tutti.append(vm) }
            let op = SIMD4<Float>(meta, sfuma, 0, 0)
            for m in tutti {
                if conOvale.contains(ObjectIdentifier(m)) || m === veloMateriale { uniforme(m, "xrOvale", ovale) }
                uniforme(m, "xrLente", lenteV)
                uniforme(m, "xrPiano", piano)
                uniforme(m, "xrOpzioni", op)
                // 15.0 (32): il busto tagliato, solo ai materiali del corpo (la testa sta sopra il taglio), e solo quando il piano si
                // sposta di qualche millimetro (la sfumatura è di 8 cm): meno valori da mandare a SceneKit a ogni immagine
                if m !== veloMateriale, !conOvale.contains(ObjectIdentifier(m)) { uniforme(m, "xrTaglio", p.taglio, soglia: 0.003) }
            }
        }
        nomi(v, schermo: schermo, piano: pianoPrincipale, lente: anello, visibile: visibile)
    }

    private func nomi(_ v: ARSCNView, schermo: (SIMD3<Float>) -> SIMD3<Float>, piano: SIMD4<Float>?, lente: (centro: CGPoint, raggio: CGFloat)?, visibile: Bool) {
        guard let tela else { return }
        var voci: [TelaRaggiX.Voce] = []
        if visibile && scelte.etichette, let tm = testaM, let cm = corpoM {
            let W = v.bounds.width
            func aggiungi(_ strato: String, _ testo: String, _ w: SIMD3<Float>, taglio: Bool) {
                guard voci.count < 18, let s = StratoRaggiX(rawValue: strato), scelte.accesi.contains(s) else { return }
                let q = schermo(w)
                guard q.z <= 1, CGFloat(q.y) >= tela.cima + 6, CGFloat(q.y) <= tela.fondo - 6, q.x >= 0, CGFloat(q.x) <= W else { return }
                if let l = lente, hypot(CGFloat(q.x) - l.centro.x, CGFloat(q.y) - l.centro.y) > l.raggio { return }
                if taglio, let pl = piano, simd_dot(SIMD3(pl.x, pl.y, pl.z), w) + pl.w < 0 { return }     // la metà spenta: niente nomi
                voci.append(TelaRaggiX.Voce(testo: testo, colore: s.colore, punto: CGPoint(x: CGFloat(q.x), y: CGFloat(q.y))))
            }
            // 16 dic: i nomi della mano vista da Vision (la prima), sull'osso giusto
            if let info = cm.intest.mano, let m = principale.mani.first(where: { maniViste.contains($0.destra) }) {
                for e in info.etichette where e.o >= 0 && e.o < m.matrici.count {
                    aggiungi(e.s, e.t, PoseRaggiX.punto(m.matrici[e.o], vec(e.p)), taglio: false)
                }
            }
            // SELFIE da vicino: i nomi della testa e del busto; intera: del corpo. 15.0 (31): la sola testa (anche nel CORPO): della testa
            if (modo == .selfie && !corpoInteroSelfie) || principale.soloTesta {
                let perno = vec(tm.intest.perno)
                let mt = principale.mTesta * principale.mMisure
                for e in tm.intest.etichette where e.s != "mano" {
                    var p = vec(e.p)
                    if e.j == 1 {
                        let d = p - perno, cb = cos(bocca), sb = sin(bocca)
                        p = perno + SIMD3(d.x, d.y * cb - d.z * sb, d.y * sb + d.z * cb)
                    }
                    aggiungi(e.s, e.t, PoseRaggiX.punto(mt, p), taglio: true)
                }
            }
            let seg = principale.mSegmenti
            for e in cm.intest.etichette {
                guard !principale.soloTesta, let g = e.g, g >= 0, g < seg.count, !principale.nascosti.contains(g) else { continue }
                let w = PoseRaggiX.punto(seg[g], vec(e.p))
                if principale.tagliato(w) { continue }        // 15.0 (32): sotto il taglio del busto niente nomi (il fegato, il bacino…)
                aggiungi(e.s, e.t, w, taglio: true)
            }
        }
        tela.mostra(voci, lente: visibile ? lente : nil)
    }

    // MARK: Le righe sotto OCCHI · RAGGI X

    private func scriviRighe(_ t: TimeInterval) {
        let rigaMani: [(chiave: String, testo: String)] = maniViste.isEmpty ? [] : [("m", maniViste.count == 2 ? "MANI AGGANCIATE" : "MANO AGGANCIATA")]
        let rigaAltre: [(chiave: String, testo: String)] = altreViste == 0 ? [] : [("p", altreViste == 1 ? "UN'ALTRA PERSONA" : "ALTRE \(altreViste) PERSONE")]
        switch modo {
        case .selfie?:
            guard visoVisto > 0, t - visoVisto < 0.4 else {
                let cerca: [(chiave: String, testo: String)] = [("xr", "RAGGI X · CERCO IL VISO")]
                stato.mostra(cerca + rigaAltre)
                return
            }
            var r: [(chiave: String, testo: String)] = [("xr", "RAGGI X · TESTA AGGANCIATA")]
            if corpoInteroSelfie { r.append(("c", "CORPO AGGANCIATO")) }
            if bocca > 0.12 { boccaAperta = true } else if bocca < 0.08 { boccaAperta = false }
            if boccaAperta { r.append(("b", "MANDIBOLA APERTA")) }
            stato.mostra(r + rigaMani + rigaAltre)
        case .corpo?:
            // 16 dic: le persone agganciate, anche quelle che ARKit non segue (le altre, quelle in un video)
            let principaleVisto = (corpoVisto > 0 && t - corpoVisto < 0.4) || principaleDaVision   // 15.0 (29): anche con Vision
            let n = (principaleVisto ? 1 : 0) + altreViste
            guard n > 0 else { stato.mostra([("xr", "RAGGI X · CERCO IL CORPO"), ("c", "INQUADRI LA PERSONA DALLA TESTA AI PIEDI")]); return }
            let uno = principaleVisto && principale.soloTesta ? "RAGGI X · TESTA AGGANCIATA" : "RAGGI X · CORPO AGGANCIATO"   // 15.0 (31)
            let r: [(chiave: String, testo: String)] = [("xr", n == 1 ? uno : "RAGGI X · \(n) PERSONE AGGANCIATE")]
            stato.mostra(r + (principaleVisto ? rigaMani : []))
        case nil:
            break
        }
    }
}

// MARK: - Il pannello (come il mockup: SELFIE/CORPO, STRATI, ASPETTO, REALTÀ, MISURE)

struct PannelloRaggiX: View {
    @ObservedObject var stato: StatoRaggiX
    @ObservedObject var dati: DatiPannelloRaggiX
    let cambiaModo: (ModoRaggiX) -> Void

    private let colonne = Array(repeating: GridItem(.flexible(minimum: 0), spacing: 5), count: 3)
    private let chiaro = Color(red: 0.87, green: 0.97, blue: 1)

    var body: some View { let _ = RegistaTocco.conta("PannelloRaggiX");
        VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: 6) {
                Button { Suoni.tocco(); cambiaModo(stato.modo == .corpo ? .selfie : .corpo) } label: {
                    HStack(spacing: 4) {
                        Image(systemName: "arrow.triangle.2.circlepath.camera").font(.system(size: 11, weight: .semibold))
                        Text(stato.modo == .corpo ? "CORPO" : "SELFIE").font(.system(size: 8.5, weight: .bold, design: .monospaced)).tracking(0.5)
                    }
                    .foregroundStyle(Color.ciano)
                    .padding(.leading, 7).padding(.trailing, 9).frame(height: 30)
                    .background(Capsule().fill(Color.ciano.opacity(0.1)))
                    .overlay(Capsule().stroke(Color.ciano.opacity(0.55), lineWidth: 1))
                }
                .buttonStyle(StileStark())
                .accessibilityLabel(stato.modo == .corpo ? "Passa al selfie: la fotocamera davanti" : "Passa alla fotocamera posteriore: il corpo intero")
                HStack(spacing: 4) {
                    ForEach(SchedaRaggiX.allCases, id: \.self) { k in
                        Button {
                            Suoni.tocco()
                            dati.scheda = k
                            if !dati.aperto { withAnimation(.easeOut(duration: 0.22)) { dati.aperto = true } }   // come ▴
                        } label: {
                            Text(titolo(k)).font(.system(size: 8.5, weight: .bold, design: .monospaced)).tracking(0.8)
                                .lineLimit(1).minimumScaleFactor(0.8)
                                .foregroundStyle(dati.scheda == k ? Color.fondo : Color.ciano.opacity(0.75))
                                .frame(maxWidth: .infinity, minHeight: 30)
                                .background(Capsule().fill(dati.scheda == k ? Color.ciano : Color.clear))
                                .overlay(Capsule().stroke(Color.ciano.opacity(dati.scheda == k ? 1 : 0.28), lineWidth: 1))
                                .contentShape(Capsule())
                        }
                        .buttonStyle(StileStark())
                        .accessibilityAddTraits(dati.scheda == k ? .isSelected : [])
                    }
                }
                Button { Suoni.tocco(); withAnimation(.easeOut(duration: 0.22)) { dati.aperto.toggle() } } label: {
                    Text(dati.aperto ? "▾" : "▴").font(.system(size: 12))
                        .foregroundStyle(Color.ciano).frame(width: 30, height: 30)
                        .overlay(Circle().stroke(Color.ciano.opacity(0.4), lineWidth: 1))
                        .contentShape(Circle())
                }
                .buttonStyle(StileStark())
                .accessibilityLabel(dati.aperto ? "Chiudi il pannello" : "Apri il pannello")
            }
            if dati.aperto {
                // come il mockup: alto quanto serve, al massimo 196 punti; oltre, scorre
                ViewThatFits(in: .vertical) {
                    contenuto
                    ScrollView(.vertical, showsIndicators: false) { contenuto }
                }
                .frame(maxHeight: 196)
                .transition(.opacity)
            }
        }
        .padding(.horizontal, 9).padding(.top, 8).padding(.bottom, 9)
        .frame(maxWidth: 520)
        .background(RoundedRectangle(cornerRadius: 18).fill(Color(red: 3 / 255, green: 9 / 255, blue: 11 / 255).opacity(0.84)))
        .overlay(RoundedRectangle(cornerRadius: 18).stroke(Color.ciano.opacity(0.32), lineWidth: 1))
        .shadow(color: Color.ciano.opacity(0.1), radius: 9)
    }

    private var contenuto: some View {
        VStack(alignment: .leading, spacing: 7) {
            switch dati.scheda {
            case .strati: strati
            case .aspetto: aspetto
            case .realta: realta
            case .misure: misure
            }
            Text("Un modello 3D vero di un adulto, agganciato alla persona: dove stanno le strutture di solito, non una lastra né uno strumento medico. Tutto resta sul telefono. SELFIE, la fotocamera davanti: da vicino testa e spalle, col braccio che segue la mano, da lontano (telefono appoggiato, fino a 3 metri) la persona intera. CORPO, quella dietro: la persona intera, seguita in 3D. Le mani con ossa, muscoli, vasi e pelle, le dita come le vede la fotocamera. Anche fino a 3 altre persone, pure quelle in un video. Anatomia: BodyParts3D, © DBCLS (CC BY 4.0 e CC BY-SA 2.1 JP).")
                .font(.system(size: 8, weight: .medium, design: .monospaced)).lineSpacing(2)
                .foregroundStyle(Color.white.opacity(0.4))
                .fixedSize(horizontal: false, vertical: true)
                .padding(.top, 2)
        }
        .padding(.top, 9)
    }

    private func titolo(_ k: SchedaRaggiX) -> String {
        switch k {
        case .strati: return "STRATI"
        case .aspetto: return "ASPETTO"
        case .realta: return "REALTÀ"
        case .misure: return "MISURE"
        }
    }

    /// Una riga di tasti uguali (scorciatoie, aspetto, viste): quello scelto è acceso.
    private func riga(_ voci: [(id: String, testo: String, acceso: Bool)], _ azione: @escaping (String) -> Void) -> some View {
        HStack(spacing: 5) {
            ForEach(voci, id: \.id) { v in
                Button { Suoni.tocco(); azione(v.id) } label: {
                    Text(v.testo.uppercased()).font(.system(size: 9, weight: .bold, design: .monospaced)).tracking(0.5)
                        .lineLimit(1).minimumScaleFactor(0.75)
                        .foregroundStyle(v.acceso ? Color.ciano : chiaro)
                        .frame(maxWidth: .infinity, minHeight: 32)
                        .background(RoundedRectangle(cornerRadius: 10).fill(Color.ciano.opacity(v.acceso ? 0.18 : 0.04)))
                        .overlay(RoundedRectangle(cornerRadius: 10).stroke(v.acceso ? Color.ciano : Color.ciano.opacity(0.26), lineWidth: 1))
                        .contentShape(RoundedRectangle(cornerRadius: 10))
                }
                .buttonStyle(StileStark())
                .accessibilityAddTraits(v.acceso ? .isSelected : [])
            }
        }
    }

    private var strati: some View {
        VStack(alignment: .leading, spacing: 7) {
            riga(ScelteRaggiX.scorciatoie.map { (id: $0.id, testo: $0.titolo, acceso: dati.scelte.accesi == $0.strati) }) { id in
                if let s = ScelteRaggiX.scorciatoie.first(where: { $0.id == id }) { dati.scelte.accesi = s.strati }
            }
            LazyVGrid(columns: colonne, spacing: 5) {
                ForEach(StratoRaggiX.allCases, id: \.self) { s in
                    interruttore(s.titolo, colore: s.colore, acceso: dati.scelte.accesi.contains(s)) {
                        if dati.scelte.accesi.contains(s) { dati.scelte.accesi.remove(s) } else { dati.scelte.accesi.insert(s) }
                    }
                }
                interruttore("Etichette", colore: 0x48e2e8, acceso: dati.scelte.etichette) { dati.scelte.etichette.toggle() }
            }
        }
    }

    private func interruttore(_ t: String, colore: UInt32, acceso: Bool, _ azione: @escaping () -> Void) -> some View {
        let c = Color(red: Double((colore >> 16) & 255) / 255, green: Double((colore >> 8) & 255) / 255, blue: Double(colore & 255) / 255)
        return Button { Suoni.tocco(); azione() } label: {
            HStack(spacing: 7) {
                Circle().fill(c).frame(width: 8, height: 8).opacity(acceso ? 1 : 0.3).shadow(color: acceso ? c : .clear, radius: 4)
                Text(t).font(.system(size: 11, weight: .semibold)).lineLimit(1).minimumScaleFactor(0.8)
                    .foregroundStyle(acceso ? Color.white : Color.white.opacity(0.5))
                Spacer(minLength: 0)
            }
            .padding(.horizontal, 8).frame(minHeight: 32)
            .overlay(RoundedRectangle(cornerRadius: 10).stroke(acceso ? Color.ciano.opacity(0.32) : Color.white.opacity(0.1), lineWidth: 1))
            .contentShape(RoundedRectangle(cornerRadius: 10))
        }
        .buttonStyle(StileStark())
        .accessibilityAddTraits(acceso ? .isSelected : [])
    }

    private var aspetto: some View {
        VStack(alignment: .leading, spacing: 7) {
            riga([(id: "xray", testo: "X-RAY", acceso: !dati.scelte.solido), (id: "solido", testo: "Solido", acceso: dati.scelte.solido)]) { id in
                dati.scelte.solido = id == "solido"
            }
            cursore("Luce", valore: $dati.scelte.luce, 0...100, passo: 1, unita: "%")
        }
    }

    private var realta: some View {
        VStack(alignment: .leading, spacing: 7) {
            cursore("Volto", valore: $dati.scelte.volto, 0...100, passo: 1, unita: "%")
            cursore("Sfumatura", valore: $dati.scelte.sfuma, 0...60, passo: 1, unita: "%")
            riga(ParteRaggiX.allCases.map { (id: $0.rawValue, testo: $0.rawValue, acceso: dati.scelte.parte == $0) }) { id in
                if let p = ParteRaggiX(rawValue: id) { dati.scelte.parte = p }
            }
        }
    }

    private var misure: some View {
        VStack(alignment: .leading, spacing: 7) {
            cursore("Grandezza", valore: $dati.scelte.misure.grandezza, 60...140, passo: 1, unita: "%")
            cursore("Larghezza", valore: $dati.scelte.misure.larghezza, 80...120, passo: 1, unita: "%")
            cursore("Altezza", valore: $dati.scelte.misure.altezza, 80...120, passo: 1, unita: "%")
            cursore("Profondità", valore: $dati.scelte.misure.profondita, 80...120, passo: 1, unita: "%")
            cursore("Orizzontale", valore: $dati.scelte.misure.x, -3...3, passo: 0.1, unita: " cm")
            cursore("Verticale", valore: $dati.scelte.misure.y, -3...3, passo: 0.1, unita: " cm")
            cursore("Avanti", valore: $dati.scelte.misure.z, -3...3, passo: 0.1, unita: " cm")
            HStack(spacing: 10) {
                Button { Suoni.tocco(); dati.scelte.misure = MisureRaggiX() } label: {
                    Text("AZZERA").font(.system(size: 9, weight: .bold, design: .monospaced)).tracking(0.5)
                        .foregroundStyle(chiaro)
                        .frame(width: 88, height: 32)
                        .background(RoundedRectangle(cornerRadius: 10).fill(Color.ciano.opacity(0.04)))
                        .overlay(RoundedRectangle(cornerRadius: 10).stroke(Color.ciano.opacity(0.26), lineWidth: 1))
                        .contentShape(RoundedRectangle(cornerRadius: 10))
                }
                .buttonStyle(StileStark())
                Text("Aspetto SOLIDO e Volto a metà: allinei il cranio al viso.")
                    .font(.system(size: 8.5, weight: .semibold, design: .monospaced)).lineSpacing(2)
                    .foregroundStyle(Color.white.opacity(0.5))
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }

    private func cursore(_ t: String, valore: Binding<Double>, _ r: ClosedRange<Double>, passo: Double, unita: String) -> some View {
        HStack(spacing: 6) {
            Text(t).font(.system(size: 11, weight: .semibold)).foregroundStyle(Color(red: 0.84, green: 0.96, blue: 1))
                .lineLimit(1).minimumScaleFactor(0.8).frame(width: 78, alignment: .leading)
            Slider(value: valore, in: r, step: passo).tint(Color.ciano)
            Text((passo < 1 ? String(format: "%.1f", valore.wrappedValue) : String(Int(valore.wrappedValue.rounded()))) + unita)
                .font(.system(size: 9.5, weight: .bold, design: .monospaced)).foregroundStyle(Color.ciano)
                .monospacedDigit().frame(width: 50, alignment: .trailing)
        }
        .frame(minHeight: 28)
    }
}
#endif
