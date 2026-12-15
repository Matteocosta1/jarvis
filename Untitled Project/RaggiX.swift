#if os(iOS)
import Foundation
import SwiftUI
import UIKit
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
// quelli del pannello del mockup. Anatomia: BodyParts3D, © The Database Center for Life Science (4.0 CC BY 4.0; muscoli del viso,
// mano, polmoni, fegato, intestino tenue, retto dell'addome e gran dorsale 3.0 CC BY-SA 2.1 JP), in xray-testa.bin e
// xray-corpo.bin (tools/xray/app.py). Tutto sul telefono: niente cervello, 0 $.

// MARK: Le scelte del pannello (restano salvate, come il mockup chiedeva per l'app)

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

    static let chiave = "raggiX.scelte"
    static func caricate() -> ScelteRaggiX {
        guard let d = UserDefaults.standard.data(forKey: chiave), let s = try? JSONDecoder().decode(ScelteRaggiX.self, from: d) else { return ScelteRaggiX() }
        return s
    }
    func salva() { if let d = try? JSONEncoder().encode(self) { UserDefaults.standard.set(d, forKey: Self.chiave) } }

    /// Le scorciatoie del mockup: Ossa, Cervello, Muscoli, Organi, Tutto.
    static var scorciatoie: [(id: String, titolo: String, strati: Set<StratoRaggiX>)] {
        let ossa: Set<StratoRaggiX> = [.cranio, .scheletro, .mano, .contorno], cervello: Set<StratoRaggiX> = [.cranio, .cervello, .contorno]
        let muscoli: Set<StratoRaggiX> = [.muscoli, .occhi, .contorno], organi: Set<StratoRaggiX> = [.organi, .vasi, .scheletro, .contorno]
        return [(id: "ossa", titolo: "Ossa", strati: ossa), (id: "cervello", titolo: "Cervello", strati: cervello),
                (id: "muscoli", titolo: "Muscoli", strati: muscoli), (id: "organi", titolo: "Organi", strati: organi),
                (id: "tutto", titolo: "Tutto", strati: Set(StratoRaggiX.allCases))]
    }
}

/// Lo stato che gli Occhi vedono: il modo (SELFIE o CORPO), le righe sotto OCCHI · RAGGI X, il guasto.
final class StatoRaggiX: ObservableObject {
    @Published var modo: ModoRaggiX = .selfie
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

/// Le scelte del pannello (salvate) e la scheda aperta.
final class DatiPannelloRaggiX: ObservableObject {
    @Published var scelte = ScelteRaggiX.caricate() { didSet { if scelte != oldValue { scelte.salva() } } }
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

nonisolated struct PezzoManoX: Decodable, Sendable {
    let n: String
    let v0: Int, nv: Int, t0: Int, nt: Int
    let base: [Float], punta: [Float]
    let catena: [String]?
}
nonisolated struct StratoIntestX: Decodable, Sendable {
    let nome: String
    let v: Int, t: Int, p: Int, j: Int, i: Int
    let i32: Bool
    let pezzi: [PezzoManoX]?
    let polso: [Float]?
    let mcp: [String: [Float]]?
    let segmenti: [[Int]]?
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
}

/// Un pezzo di strato pronto per SceneKit (uno strato intero, un segmento del corpo o un osso della mano): solo i suoi vertici,
/// posizioni e normali (Float32 ×3), il peso della mandibola nel colore del vertice (rosso; SceneKit passa sempre i colori dei
/// vertici allo shader, le coordinate di texture solo se il materiale ha una trama), gli indici rinumerati.
nonisolated struct ParteX: Sendable {
    let nv: Int
    let posizioni: Data, normali: Data, pesi: Data
    let indici: [UInt16]
}

/// Uno strato letto dal file: le normali morbide su tutto lo strato, poi diviso nei suoi pezzi (segmenti o ossa), ognuno coi
/// suoi vertici soli (così la memoria della scheda grafica non si moltiplica per nove).
nonisolated final class StratoProntoX: @unchecked Sendable {
    let info: StratoIntestX
    /// Nell'ordine di `info.segmenti` (corpo), di `info.pezzi` (mano), se no uno solo (lo strato intero).
    let parti: [ParteX]

    init?(_ s: StratoIntestX, _ dati: Data, base: Int, lo: [Float], hi: [Float]) {
        let nv = s.v, nt = s.t
        guard !s.i32, nv > 0, nv <= 65536, nt > 0, lo.count == 3, hi.count == 3, base + s.p + nv * 6 <= dati.count,
              base + s.j + nv <= dati.count, base + s.i + nt * 6 <= dati.count else { return nil }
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
        } else if let m = s.pezzi {
            tagli = m.map { ($0.t0, $0.nt) }
        } else {
            tagli = [(0, nt)]
        }
        var parti: [ParteX] = []
        var mappa = [Int32](repeating: -1, count: nv)
        for (t0, n) in tagli {
            guard t0 >= 0, n >= 0, t0 + n <= nt else { return nil }
            var fp: [Float] = [], fn: [Float] = [], fw: [Float] = [], fi: [UInt16] = []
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
                }
                fi.append(UInt16(mappa[v]))
            }
            for v in usati { mappa[v] = -1 }
            parti.append(ParteX(nv: usati.count, posizioni: fp.withUnsafeBytes { Data($0) }, normali: fn.withUnsafeBytes { Data($0) },
                                pesi: fw.withUnsafeBytes { Data($0) }, indici: fi))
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

/// I due modelli, letti la prima volta che si accendono i raggi X e poi tenuti (3,4 MB compressi).
enum ArchivioRaggiX {
    private static var pronti: (testa: ModelloRaggiX, corpo: ModelloRaggiX)?
    private static var inCorso: Task<(testa: ModelloRaggiX, corpo: ModelloRaggiX)?, Never>?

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
    """
    /// L'ovale della testa sfumato ai bordi (xrForma.w = 1, solo la testa) e la lente, sullo schermo (coordinate normalizzate);
    /// la metà spenta col piano, nel mondo (xrOpzioni.x = 1).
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
        anello.strokeColor = UIColor(red: 0.31, green: 0.89, blue: 1, alpha: 0.75).cgColor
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

/// La mano vista da Vision (21 punti) nell'immagine grezza della fotocamera, normalizzata (0…1, origine in alto a sinistra).
nonisolated struct EsitoManoX: Sendable {
    var punti: [String: SIMD2<Float>] = [:]
    /// 15 dic: il corpo intero col SELFIE (i 14 punti che servono ai segmenti), stesse coordinate della mano.
    var corpo: [String: SIMD2<Float>] = [:]
}

nonisolated enum VisioneRaggiX {
    static var nomi: [(VNHumanHandPoseObservation.JointName, String)] {
        [(.wrist, "wrist"), (.thumbCMC, "thumbCMC"), (.thumbMP, "thumbMP"), (.thumbIP, "thumbIP"), (.thumbTip, "thumbTip"),
         (.indexMCP, "indexMCP"), (.indexPIP, "indexPIP"), (.indexDIP, "indexDIP"), (.indexTip, "indexTip"),
         (.middleMCP, "middleMCP"), (.middlePIP, "middlePIP"), (.middleDIP, "middleDIP"), (.middleTip, "middleTip"),
         (.ringMCP, "ringMCP"), (.ringPIP, "ringPIP"), (.ringDIP, "ringDIP"), (.ringTip, "ringTip"),
         (.littleMCP, "littleMCP"), (.littlePIP, "littlePIP"), (.littleDIP, "littleDIP"), (.littleTip, "littleTip")]
    }

    /// I punti del corpo che muovono i segmenti (gli stessi nomi delle giunture del CORPO).
    static var nomiCorpo: [(VNHumanBodyPoseObservation.JointName, String)] {
        [(.root, "bacino"), (.neck, "collo"), (.leftShoulder, "spalla_sx"), (.rightShoulder, "spalla_dx"),
         (.leftElbow, "gomito_sx"), (.rightElbow, "gomito_dx"), (.leftWrist, "polso_sx"), (.rightWrist, "polso_dx"),
         (.leftHip, "anca_sx"), (.rightHip, "anca_dx"), (.leftKnee, "ginocchio_sx"), (.rightKnee, "ginocchio_dx"),
         (.leftAnkle, "caviglia_sx"), (.rightAnkle, "caviglia_dx")]
    }

    /// Vision guarda l'immagine raddrizzata con `.leftMirrored` (EXIF 5, la trasposta: la riga 0 diventa la colonna 0), la sua
    /// origine è in basso a sinistra. Si torna all'immagine grezza esatta: x = 1 − y, y = x. La mano e il corpo (15 dic) nella
    /// stessa immagine, solo quelli chiesti.
    static func analizza(_ immagine: CVPixelBuffer, mano conMano: Bool, corpo conCorpo: Bool) -> EsitoManoX {
        let mano = VNDetectHumanHandPoseRequest()
        mano.maximumHandCount = 1
        let corpo = VNDetectHumanBodyPoseRequest()
        var richieste: [VNRequest] = []
        if conMano { richieste.append(mano) }
        if conCorpo { richieste.append(corpo) }
        var esito = EsitoManoX()
        guard !richieste.isEmpty else { return esito }
        let h = VNImageRequestHandler(cvPixelBuffer: immagine, orientation: .leftMirrored, options: [:])
        do { try h.perform(richieste) } catch { return esito }
        if conMano, let o = mano.results?.first, let pp = try? o.recognizedPoints(.all) {
            for (k, n) in nomi {
                if let q = pp[k], q.confidence > 0.3 { esito.punti[n] = SIMD2(Float(1 - q.location.y), Float(q.location.x)) }
            }
        }
        if conCorpo, let o = corpo.results?.first, let pp = try? o.recognizedPoints(.all) {
            for (k, n) in nomiCorpo {
                if let q = pp[k], q.confidence > 0.3 { esito.corpo[n] = SIMD2(Float(1 - q.location.y), Float(q.location.x)) }
            }
        }
        return esito
    }
}

/// Il regista degli X-RAY: la sessione AR (viso o corpo), la scena, le maschere, la mano, i nomi.
final class RegistaRaggiX: NSObject, ARSessionDelegate {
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

    // la scena: radice → testa (modello → persona) → misure (il pannello MISURE) → gli strati della testa;
    // radice → i nove segmenti del corpo → gli strati; radice → la mano (un nodo per osso); radice → il velo sul viso
    private let radice = SCNNode()
    private let testa = SCNNode()
    private let misure = SCNNode()
    private var nodiTesta: [StratoRaggiX: SCNNode] = [:]
    private var segmenti: [SCNNode] = []
    private var indiceSegmento: [String: Int] = [:]
    private var nodiCorpo: [StratoRaggiX: [SCNNode]] = [:]
    private let mano = SCNNode()
    private var ossaMano: [(pezzo: PezzoManoX, nodo: SCNNode)] = []
    private var ossoEtichetta: [Int: Int] = [:]          // nome della mano → l'osso più vicino
    private var velo: SCNNode?
    private var materiali: [String: SCNMaterial] = [:]   // "raggi.cranio.t", "solido.organi.c"…
    private var materialiTesta: [SCNMaterial] = []       // quelli con la mandibola

    // il viso, la mano, il corpo
    private var scala: Float = 1                         // la persona rispetto al modello (dagli occhi)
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
    private var puntiMano: [String: SIMD3<Float>] = [:]
    private var manoVista: TimeInterval = 0
    private var visioneOccupata = false
    // il corpo intero col SELFIE (Vision): i punti nel mondo dell'ultima analisi, quelli seguiti a ogni immagine, quando l'ha visto
    private var bersagliSelfie: [String: SIMD3<Float>] = [:]
    private var giuntureSelfie: [String: SIMD3<Float>] = [:]
    private var corpoSelfieVisto: TimeInterval = 0
    private var corpoInteroSelfie = false
    private var scambiaSelfie = false                     // i lati di Vision scambiati (si cambia solo con le spalle ben separate)
    private var ultimaFaccia: SIMD3<Float>?
    private var conta = 0
    private var vistaImmagine = CGAffineTransform.identity   // dall'immagine grezza (normalizzata) allo schermo (normalizzato)
    private let codaVisione = DispatchQueue(label: "it.discosizer.jarvis.raggix", qos: .userInitiated)
    private var lente: CGPoint?                           // spostata col dito (in punti); nil: segue la persona

    init(stato: StatoRaggiX) { self.stato = stato; super.init() }

    // MARK: Avvio, modo, pausa

    func avvia() {
        scena.rootNode.addChildNode(radice)
        radice.addChildNode(testa); testa.addChildNode(misure); radice.addChildNode(mano)
        radice.isHidden = true
        stato.mostra([("xr", "RAGGI X · CARICO L'ANATOMIA")])
        Task { @MainActor [weak self] in
            let m = await ArchivioRaggiX.modelli()
            guard let self, !self.fermato else { return }
            guard let m else { self.stato.mostra([("xr", "RAGGI X NON DISPONIBILI")]); self.stato.guasto = true; return }
            self.testaM = m.testa; self.corpoM = m.corpo
            self.costruisci()
            self.pronto = true
            self.applicaScelte()
        }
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
        visoVisto = 0; corpoVisto = 0; giunture = [:]; puntiMano = [:]; lente = nil; manoVista = 0
        misuraDa = 0; misureFatte = 0
        bersagliSelfie = [:]; giuntureSelfie = [:]; corpoSelfieVisto = 0; corpoInteroSelfie = false; scambiaSelfie = false; ultimaFaccia = nil
        radice.isHidden = true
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

    private func materiale(_ tipo: String, _ s: StratoRaggiX, testa suTesta: Bool) -> SCNMaterial {
        let k = "\(tipo).\(s.rawValue).\(suTesta ? "t" : "c")"
        if let m = materiali[k] { return m }
        let m = MaterialiRaggiX.nuovo(tipo, conMandibola: suTesta)
        materiali[k] = m
        if suTesta { materialiTesta.append(m) }
        return m
    }

    /// Un pezzo di strato come geometria di SceneKit (nil se è vuoto).
    private func geometria(_ p: ParteX) -> SCNGeometry? {
        guard p.nv > 0, !p.indici.isEmpty else { return nil }
        let fonti = [SCNGeometrySource(data: p.posizioni, semantic: .vertex, vectorCount: p.nv, usesFloatComponents: true, componentsPerVector: 3,
                                       bytesPerComponent: 4, dataOffset: 0, dataStride: 12),
                     SCNGeometrySource(data: p.normali, semantic: .normal, vectorCount: p.nv, usesFloatComponents: true, componentsPerVector: 3,
                                       bytesPerComponent: 4, dataOffset: 0, dataStride: 12),
                     SCNGeometrySource(data: p.pesi, semantic: .color, vectorCount: p.nv, usesFloatComponents: true, componentsPerVector: 4,
                                       bytesPerComponent: 4, dataOffset: 0, dataStride: 16)]
        return SCNGeometry(sources: fonti, elements: [SCNGeometryElement(indices: p.indici, primitiveType: .triangles)])
    }

    private func vec(_ a: [Float]?) -> SIMD3<Float> { guard let a, a.count == 3 else { return .zero }; return SIMD3(a[0], a[1], a[2]) }

    private func costruisci() {
        guard let t = testaM, let c = corpoM else { return }
        // la testa: cranio, cervello, muscoli, occhi e il contorno (la pelle)
        for (s, nome) in [(StratoRaggiX.cranio, "cranio"), (.cervello, "cervello"), (.muscoli, "muscoli"), (.occhi, "occhi"), (.contorno, "pelle")] {
            guard let st = t.strati[nome], let parte = st.parti.first, let g = geometria(parte) else { continue }
            let n = SCNNode(geometry: g)
            n.renderingOrder = s == .contorno ? 30 : 20
            misure.addChildNode(n); nodiTesta[s] = n
        }
        // il corpo: un nodo per segmento (nell'ordine dell'intestazione), dentro uno per strato (i triangoli del segmento)
        let nomi = c.intest.segmenti ?? []
        segmenti = nomi.map { _ in let n = SCNNode(); radice.addChildNode(n); return n }
        for (i, n) in nomi.enumerated() { indiceSegmento[n] = i }
        for (s, nome) in [(StratoRaggiX.scheletro, "scheletro"), (.organi, "organi"), (.muscoli, "muscoli"), (.vasi, "vasi"), (.contorno, "pelle")] {
            guard let st = c.strati[nome], let tagli = st.info.segmenti, tagli.count == st.parti.count else { continue }
            var nodi: [SCNNode] = []
            for (g, parte) in zip(tagli, st.parti) where g.count == 3 && g[0] >= 0 && g[0] < segmenti.count {
                guard let geo = geometria(parte) else { continue }
                let n = SCNNode(geometry: geo)
                n.renderingOrder = s == .contorno ? 30 : 20
                segmenti[g[0]].addChildNode(n); nodi.append(n)
            }
            nodiCorpo[s] = nodi
        }
        // la mano: un nodo per osso
        if let st = t.strati["mano"], let pezzi = st.info.pezzi, pezzi.count == st.parti.count {
            for (p, parte) in zip(pezzi, st.parti) {
                guard let geo = geometria(parte) else { continue }
                let n = SCNNode(geometry: geo)
                n.renderingOrder = 20
                mano.addChildNode(n); ossaMano.append((pezzo: p, nodo: n))
            }
        }
        // i nomi della mano: ognuno segue l'osso più vicino
        for (i, e) in t.intest.etichette.enumerated() where e.s == "mano" {
            let p = vec(e.p)
            let migliore = ossaMano.indices.min { a, b in
                simd_distance((vec(ossaMano[a].pezzo.base) + vec(ossaMano[a].pezzo.punta)) / 2, p)
                    < simd_distance((vec(ossaMano[b].pezzo.base) + vec(ossaMano[b].pezzo.punta)) / 2, p)
            }
            if let migliore { ossoEtichetta[i] = migliore }
        }
        mano.isHidden = true
    }

    // MARK: Le scelte del pannello

    func aggiornaScelte(_ s: ScelteRaggiX) {
        guard s != scelte else { return }
        scelte = s
        if s.parte != .lente { lente = nil }
        applicaScelte()
    }

    private func applicaScelte() {
        guard pronto else { return }
        let tipo = scelte.solido ? "solido" : "raggi"
        func veste(_ n: SCNNode, _ s: StratoRaggiX, testa suTesta: Bool) {
            n.isHidden = !scelte.accesi.contains(s) || (s == .contorno && scelte.solido)
            n.geometry?.materials = [materiale(s == .contorno ? "raggi" : tipo, s, testa: suTesta)]
        }
        for (s, n) in nodiTesta { veste(n, s, testa: true) }
        for (s, nodi) in nodiCorpo { for n in nodi { veste(n, s, testa: false) } }
        for (_, n) in ossaMano { veste(n, .mano, testa: false) }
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
            guard parti.count == 3, let s = StratoRaggiX(rawValue: String(parti[1])) else { continue }
            // l'ovale della testa vale solo per gli strati della testa (non per la mano né per il corpo)
            let ovale: Float = parti[2] == "t" ? 1 : 0
            if parti[0] == "raggi" {
                let c = MaterialiRaggiX.rgb(s.colore), f = forma(s, testa: parti[2] == "t")
                MaterialiRaggiX.imposta(m, "xrColore", SIMD4(c.x, c.y, c.z, luce))
                MaterialiRaggiX.imposta(m, "xrForma", SIMD4(f.x, f.y, f.z, ovale))
            } else {
                let c = MaterialiRaggiX.rgb(coloreSolido(s))
                MaterialiRaggiX.imposta(m, "xrColore", SIMD4(c.x, c.y, c.z, luceSolido))
                MaterialiRaggiX.imposta(m, "xrForma", SIMD4(0, 0, 1, ovale))
            }
        }
        if let v = velo?.geometry?.firstMaterial {
            MaterialiRaggiX.imposta(v, "xrColore", SIMD4(0, 0, 0, Float(1 - scelte.volto / 100)))
            MaterialiRaggiX.imposta(v, "xrForma", SIMD4(0, 0, 1, 1))
        }
        let g = Float(scelte.misure.grandezza / 100)
        misure.simdScale = SIMD3(g * Float(scelte.misure.larghezza / 100), g * Float(scelte.misure.altezza / 100), g * Float(scelte.misure.profondita / 100))
        misure.simdPosition = SIMD3(Float(scelte.misure.x / 100), Float(scelte.misure.y / 100), Float(scelte.misure.z / 100))
    }

    // MARK: ARSessionDelegate (ARKit consegna sul main: niente delegateQueue)

    nonisolated func session(_ session: ARSession, didUpdate frame: ARFrame) {
        MainActor.assumeIsolated { self.fotogramma(frame) }
    }
    nonisolated func session(_ session: ARSession, didFailWithError error: Error) {
        let testo = motivoScansione(error)
        MainActor.assumeIsolated { if !self.fermato { self.stato.mostra([("xr", "RAGGI X · \(testo)")]) } }
    }

    private func fotogramma(_ f: ARFrame) {
        guard pronto, !fermato, let v = vista, let m = modo else { return }
        let inizio = CACurrentMediaTime()
        let t = f.timestamp
        let visibile: Bool
        switch m {
        case .selfie: visibile = selfie(f, v, t)
        case .corpo: visibile = corpo(f, t)
        }
        radice.isHidden = !visibile
        let n0 = CACurrentMediaTime()
        maschere(v, visibile: visibile)
        let n1 = CACurrentMediaTime()
        scriviRighe(t)
        if m == .selfie, visibile { mandaAVision(f, v) }
        misura(t, m, lavoro: CACurrentMediaTime() - inizio, nomi: n1 - n0)
    }

    private func misura(_ t: TimeInterval, _ m: ModoRaggiX, lavoro: CFTimeInterval, nomi: CFTimeInterval) {
        guard misureFatte < 6, !inPausa else { return }
        let ora = CACurrentMediaTime()
        if misuraDa == 0 {                                    // una finestra nuova, tutto da zero
            misuraDa = ora
            camN = 0; camPersi = 0; camBuco = 0; camUltimo = 0
            lavN = 0; lavLenti = 0; lavMax = 0; nomN = 0; nomLenti = 0; nomMax = 0
            _ = disegni.leggi(daCapo: true)
        }
        if camUltimo > 0 {
            let dt = t - camUltimo
            let mancati = Int((dt * 60).rounded()) - 1
            if mancati > 0 { camPersi += mancati }
            camBuco = max(camBuco, dt)
        }
        camUltimo = t
        camN += 1
        lavN += 1
        if lavoro > 0.008 { lavLenti += 1 }
        lavMax = max(lavMax, lavoro)
        nomN += 1
        if nomi > 0.004 { nomLenti += 1 }
        nomMax = max(nomMax, nomi)
        let durata = ora - misuraDa
        guard durata >= 10 else { return }
        let d = disegni.leggi()
        let nome = m == .selfie ? "xray-selfie" : "xray-corpo"
        let f = Fotogrammi.condiviso
        f.riga(nome + "-disegno", durata: durata, fotogrammi: d.quante, persi: max(0, Int((durata * 60).rounded()) - d.quante), buco: d.buco, hz: 60)
        f.riga(nome + "-camera", durata: durata, fotogrammi: camN, persi: camPersi, buco: camBuco, hz: 60)
        f.riga(nome + "-lavoro", durata: durata, fotogrammi: lavN, persi: lavLenti, buco: lavMax, hz: 60)
        f.riga(nome + "-nomi", durata: durata, fotogrammi: nomN, persi: nomLenti, buco: nomMax, hz: 60)
        misureFatte += 1
        misuraDa = 0
    }

    // MARK: SELFIE: il viso, la mandibola, il busto, la mano

    private func selfie(_ f: ARFrame, _ v: ARSCNView, _ t: TimeInterval) -> Bool {
        guard let viso = f.anchors.lazy.compactMap({ $0 as? ARFaceAnchor }).first, viso.isTracked, let tm = testaM else {
            mano.isHidden = true
            return visoVisto > 0 && t - visoVisto < 0.4
        }
        visoVisto = t
        ultimaFaccia = SIMD3<Float>(viso.transform.columns.3.x, viso.transform.columns.3.y, viso.transform.columns.3.z)
        // il modello sugli occhi veri: la loro distanza dà la misura della persona, il loro centro la posizione (nel viso)
        let oS = vec(tm.intest.occhi?["sx"]), oD = vec(tm.intest.occhi?["dx"])
        let vS = SIMD3<Float>(viso.leftEyeTransform.columns.3.x, viso.leftEyeTransform.columns.3.y, viso.leftEyeTransform.columns.3.z)
        let vD = SIMD3<Float>(viso.rightEyeTransform.columns.3.x, viso.rightEyeTransform.columns.3.y, viso.rightEyeTransform.columns.3.z)
        let dM = simd_distance(oS, oD), dV = simd_distance(vS, vD)
        if dM > 0, dV > 0 { scala += (min(1.25, max(0.8, dV / dM)) - scala) * 0.1 }
        let H = viso.transform * traslazione((vS + vD) / 2) * scalatura(scala) * traslazione(-(oS + oD) / 2)
        testa.simdTransform = H
        // la bocca: aperta del tutto = 0,45 radianti di mandibola
        let aperta = viso.blendShapes[.jawOpen]?.floatValue ?? 0
        bocca += (min(1, max(0, aperta)) * 0.45 - bocca) * 0.5
        let perno = vec(tm.intest.perno)
        for m in materialiTesta { MaterialiRaggiX.imposta(m, "xrMandibola", SIMD4(perno.x, perno.y, perno.z, bocca)) }
        // il velo sul viso vero (VOLTO)
        if velo == nil, let dev = v.device, let g = ARSCNFaceGeometry(device: dev) {
            g.firstMaterial = MaterialiRaggiX.nuovo("velo", conMandibola: false)
            let n = SCNNode(geometry: g)
            n.renderingOrder = 10
            radice.addChildNode(n); velo = n
            applicaScelte()
        }
        if let n = velo, let g = n.geometry as? ARSCNFaceGeometry {
            g.update(from: viso.geometry)
            n.simdTransform = viso.transform
            n.isHidden = false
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
        // 15 dic: la persona intera (lontana, telefono appoggiato): busto, braccia e gambe sui punti di Vision; da vicino come prima
        if corpoSelfieVisto > 0, t - corpoSelfieVisto < 0.5, posaCorpoSelfie(collo: Pc, camera: SIMD3<Float>(cam4.x, cam4.y, cam4.z)) {
            corpoInteroSelfie = true
        } else {
            corpoInteroSelfie = false
            giuntureSelfie = [:]
            for s in segmenti { s.simdTransform = B }
        }
        // la mano (Vision, un fotogramma sì e uno no, solo da vicino): dove l'ha vista l'ultima volta, se è da poco
        mano.isHidden = corpoInteroSelfie || !(scelte.accesi.contains(.mano) && manoVista > 0 && t - manoVista < 0.35 && !puntiMano.isEmpty)
        return true
    }

    /// Vision su un'immagine sì e una no (30 al secondo): la mano da vicino ogni volta; il corpo 15 volte al secondo quando la persona
    /// intera è agganciata, 7,5 quando no (solo per accorgersi che si è allontanata). Con la persona intera la mano non si cerca.
    private func mandaAVision(_ f: ARFrame, _ v: ARSCNView) {
        guard !visioneOccupata else { return }
        conta += 1
        guard conta % 2 == 0 else { return }
        let conCorpo = conta % (corpoInteroSelfie ? 4 : 8) == 0
        let conMano = scelte.accesi.contains(.mano) && !corpoInteroSelfie
        guard conMano || conCorpo else { return }
        visioneOccupata = true
        vistaImmagine = f.displayTransform(for: .portrait, viewportSize: v.bounds.size)      // l'app è solo in verticale
        // nonisolated(unsafe): l'immagine passa alla coda di Vision e qui non si tocca più (come LiDAR)
        nonisolated(unsafe) let immagine = f.capturedImage
        let quando = f.timestamp
        let fx = f.camera.intrinsics[0][0]
        let lato = SIMD2<Float>(Float(f.camera.imageResolution.width), Float(f.camera.imageResolution.height))
        codaVisione.async {
            let e = VisioneRaggiX.analizza(immagine, mano: conMano, corpo: conCorpo)
            Task { @MainActor in self.riceviVisione(e, mano: conMano, corpo: conCorpo, quando: quando, fx: fx, lato: lato) }
        }
    }

    private func riceviVisione(_ e: EsitoManoX, mano conMano: Bool, corpo conCorpo: Bool, quando: TimeInterval, fx: Float, lato: SIMD2<Float>) {
        visioneOccupata = false
        if conCorpo { riceviCorpoSelfie(e.corpo, quando: quando) }
        if conMano { riceviMano(e, quando: quando, fx: fx, lato: lato) }
    }

    /// Il corpo intero col SELFIE (15 dic, il signore: «agganci la persona e la mostri tutta, con entrambe le fotocamere»): con la
    /// frontale ARKit non segue il corpo (limite di Apple), Vision sì, sull'immagine. I punti tornano nella scena alla distanza del viso
    /// (la persona in piedi davanti al telefono). Servono spalle e anche; gomiti, polsi, ginocchia e caviglie se ci sono.
    private func riceviCorpoSelfie(_ punti: [String: SIMD2<Float>], quando: TimeInterval) {
        guard !fermato, modo == .selfie, let v = vista, let faccia = ultimaFaccia, punti["spalla_sx"] != nil, punti["spalla_dx"] != nil,
              punti["anca_sx"] != nil, punti["anca_dx"] != nil else { return }
        let profondita = v.projectPoint(SCNVector3(faccia.x, faccia.y, faccia.z)).z
        let schermo = v.bounds.size
        var nuovi: [String: SIMD3<Float>] = [:]
        for (k, q) in punti {
            let n = CGPoint(x: CGFloat(q.x), y: CGFloat(q.y)).applying(vistaImmagine)
            let u = v.unprojectPoint(SCNVector3(Float(n.x * schermo.width), Float(n.y * schermo.height), profondita))
            nuovi[k] = SIMD3<Float>(u.x, u.y, u.z)
        }
        bersagliSelfie = nuovi
        corpoSelfieVisto = quando
    }

    /// I segmenti sulla persona intera vista da Vision: il busto dal bacino al collo (quello della testa, così sono attaccati) e
    /// rivolto alla fotocamera; braccia e gambe sui loro punti, come nel CORPO. I lati si decidono dal busto (Vision guarda l'immagine
    /// a specchio: la sua «sinistra» può essere la destra della persona). Ogni immagine si va verso gli ultimi punti (15 al secondo).
    private func posaCorpoSelfie(collo Pc: SIMD3<Float>, camera: SIMD3<Float>) -> Bool {
        guard let cm = corpoM, let G = cm.intest.giunture, let iBusto = indiceSegmento["busto"] else { return false }
        var seguiti: [String: SIMD3<Float>] = [:]
        for (k, b) in bersagliSelfie { seguiti[k] = giuntureSelfie[k].map { $0 + (b - $0) * 0.35 } ?? b }
        giuntureSelfie = seguiti
        func r(_ k: String) -> SIMD3<Float> { vec(G[k]) }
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
        func g(_ k: String) -> SIMD3<Float>? {
            guard scambia else { return seguiti[k] }
            if k.hasSuffix("_sx") { return seguiti[String(k.dropLast(3)) + "_dx"] }
            if k.hasSuffix("_dx") { return seguiti[String(k.dropLast(3)) + "_sx"] }
            return seguiti[k]
        }
        let sB = min(1.3, max(0.75, simd_distance(bac, Pc) / max(0.001, simd_distance(r("bacino"), r("collo")))))
        segmenti[iBusto].simdTransform = vB.matrice(scala: sB) * rB.matrice(scala: 1).inverse
        for (nome, a, z) in Self.arti {
            guard let i = indiceSegmento[nome] else { continue }
            guard let va = g(a), let vz = g(z), let cr = cornice(r(a), r(z), laterale: nil, avanti: rB.z),
                  let cv = cornice(va, vz, laterale: nil, avanti: vB.z) else { segmenti[i].simdTransform = segmenti[iBusto].simdTransform; continue }
            let s = min(1.3, max(0.75, simd_distance(va, vz) / max(0.001, simd_distance(r(a), r(z)))))
            segmenti[i].simdTransform = cv.matrice(scala: s) * cr.matrice(scala: 1).inverse
        }
        return true
    }

    /// I punti di Vision nel mondo: dall'immagine grezza allo schermo (la trasformazione di ARKit, che sa dello specchio del selfie),
    /// poi indietro nella scena alla distanza della mano (dalla sua misura: polso → nocca del medio).
    private func riceviMano(_ e: EsitoManoX, quando: TimeInterval, fx: Float, lato: SIMD2<Float>) {
        guard !fermato, modo == .selfie, let v = vista, let pov = v.pointOfView, let w = e.punti["wrist"], let mm = e.punti["middleMCP"],
              let tm = testaM, let st = tm.strati["mano"], let polso = st.info.polso, let mcp = st.info.mcp else { return }
        let lunga = simd_distance(vec(polso), vec(mcp["middle"])) * scala
        let pixel = simd_length((w - mm) * lato)
        guard pixel > 4, lunga > 0 else { return }
        let d = min(1.0, max(0.15, fx * lunga / pixel))
        let riferimento = pov.simdWorldPosition + pov.simdWorldFront * d
        let profondita = v.projectPoint(SCNVector3(riferimento.x, riferimento.y, riferimento.z)).z
        let schermo = v.bounds.size
        var nuovi: [String: SIMD3<Float>] = [:]
        for (k, q) in e.punti {
            let n = CGPoint(x: CGFloat(q.x), y: CGFloat(q.y)).applying(vistaImmagine)
            let u = v.unprojectPoint(SCNVector3(Float(n.x * schermo.width), Float(n.y * schermo.height), profondita))
            let p = SIMD3<Float>(u.x, u.y, u.z)
            if let vecchio = puntiMano[k], manoVista > 0, quando - manoVista < 0.35 { nuovi[k] = vecchio + (p - vecchio) * 0.55 } else { nuovi[k] = p }
        }
        puntiMano = nuovi
        manoVista = quando
        posaMano()
    }

    /// Le ossa della mano sui punti di Vision: il palmo (carpo e metacarpi) sul polso e le nocche, ogni falange sui suoi due punti.
    private func posaMano() {
        guard let tm = testaM, let st = tm.strati["mano"], let polsoR = st.info.polso, let mcpR = st.info.mcp,
              let W = puntiMano["wrist"], let MM = puntiMano["middleMCP"], let MI = puntiMano["indexMCP"], let ML = puntiMano["littleMCP"] else { return }
        let rP = vec(polsoR), rM = vec(mcpR["middle"]), rI = vec(mcpR["index"]), rL = vec(mcpR["little"])
        guard let riposo = cornice(rP, rM, laterale: rI - rL, verso: 1), let vivo = cornice(W, MM, laterale: MI - ML, verso: 1) else { return }
        let sP = min(1.8, max(0.5, simd_distance(W, MM) / max(0.001, simd_distance(rP, rM))))
        let palmo = vivo.matrice(scala: sP) * riposo.matrice(scala: 1).inverse
        for (p, n) in ossaMano {
            if let c = p.catena, c.count == 2, let a = puntiMano[c[0]], let b = puntiMano[c[1]] {
                let rb = vec(p.base), rt = vec(p.punta)
                if let r = cornice(rb, rt, laterale: rI - rL, verso: 1), let l = cornice(a, b, laterale: MI - ML, verso: 1) {
                    let s = min(1.8, max(0.5, simd_distance(a, b) / max(0.001, simd_distance(rb, rt))))
                    n.simdTransform = l.matrice(scala: s) * r.matrice(scala: 1).inverse
                    continue
                }
            }
            n.simdTransform = palmo
        }
    }

    // MARK: CORPO: lo scheletro di ARKit muove i segmenti e la testa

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
    /// Gli arti: il segmento, la giuntura di partenza e quella d'arrivo.
    private static let arti: [(String, String, String)] = [
        ("braccio_dx", "spalla_dx", "gomito_dx"), ("avambraccio_dx", "gomito_dx", "polso_dx"),
        ("braccio_sx", "spalla_sx", "gomito_sx"), ("avambraccio_sx", "gomito_sx", "polso_sx"),
        ("coscia_dx", "anca_dx", "ginocchio_dx"), ("gamba_dx", "ginocchio_dx", "caviglia_dx"),
        ("coscia_sx", "anca_sx", "ginocchio_sx"), ("gamba_sx", "ginocchio_sx", "caviglia_sx")]

    private func corpo(_ f: ARFrame, _ t: TimeInterval) -> Bool {
        mano.isHidden = true; velo?.isHidden = true
        guard let b = f.anchors.lazy.compactMap({ $0 as? ARBodyAnchor }).first, b.isTracked, let cm = corpoM, let tm = testaM,
              let G = cm.intest.giunture, let iBusto = indiceSegmento["busto"] else { return corpoVisto > 0 && t - corpoVisto < 0.4 }
        let mt = b.skeleton.jointModelTransforms
        for (k, i) in Self.indiciARKit where i < mt.count {
            let p4 = b.transform * mt[i].columns.3
            let p = SIMD3<Float>(p4.x, p4.y, p4.z)
            if let vecchio = giunture[k], corpoVisto > 0, t - corpoVisto < 0.4 { giunture[k] = vecchio + (p - vecchio) * 0.6 } else { giunture[k] = p }
        }
        func r(_ k: String) -> SIMD3<Float> { vec(G[k]) }
        guard let bac = giunture["bacino"], let col = giunture["collo"], let aS = giunture["anca_sx"], let aD = giunture["anca_dx"],
              let sS = giunture["spalla_sx"], let sD = giunture["spalla_dx"] else { return false }
        // il busto: dal bacino al collo, il fianco da anche e spalle
        let rLat = (r("anca_sx") - r("anca_dx")) + (r("spalla_sx") - r("spalla_dx")), vLat = (aS - aD) + (sS - sD)
        guard let rB = cornice(r("bacino"), r("collo"), laterale: rLat, verso: 1), let vB = cornice(bac, col, laterale: vLat, verso: 1) else { return false }
        corpoVisto = t
        let sB = min(1.3, max(0.75, simd_distance(bac, col) / max(0.001, simd_distance(r("bacino"), r("collo")))))
        segmenti[iBusto].simdTransform = vB.matrice(scala: sB) * rB.matrice(scala: 1).inverse
        for (nome, a, z) in Self.arti {
            guard let i = indiceSegmento[nome] else { continue }
            guard let va = giunture[a], let vz = giunture[z], let cr = cornice(r(a), r(z), laterale: nil, avanti: rB.z),
                  let cv = cornice(va, vz, laterale: nil, avanti: vB.z) else { segmenti[i].simdTransform = segmenti[iBusto].simdTransform; continue }
            let s = min(1.3, max(0.75, simd_distance(va, vz) / max(0.001, simd_distance(r(a), r(z)))))
            segmenti[i].simdTransform = cv.matrice(scala: s) * cr.matrice(scala: 1).inverse
        }
        // la testa: dal collo al centro degli occhi, il fianco dagli occhi
        let oS = vec(tm.intest.occhi?["sx"]), oD = vec(tm.intest.occhi?["dx"]), colloR = vec(tm.intest.collo)
        if let eS = giunture["occhio_sx"], let eD = giunture["occhio_dx"],
           let rT = cornice(colloR, (oS + oD) / 2, laterale: oS - oD, verso: 1), let vT = cornice(col, (eS + eD) / 2, laterale: eS - eD, verso: 1) {
            let sT = min(1.3, max(0.75, simd_distance(col, (eS + eD) / 2) / max(0.001, simd_distance(colloR, (oS + oD) / 2))))
            testa.simdTransform = vT.matrice(scala: sT) * rT.matrice(scala: 1).inverse
            scala = sT
        } else {
            testa.simdTransform = segmenti[iBusto].simdTransform
        }
        bocca = 0
        let perno = vec(tm.intest.perno)
        for m in materialiTesta { MaterialiRaggiX.imposta(m, "xrMandibola", SIMD4(perno.x, perno.y, perno.z, 0)) }
        return true
    }

    // MARK: Le cornici (origine e tre assi) per portare il modello sulla persona

    struct Cornice {
        let o: SIMD3<Float>, x: SIMD3<Float>, y: SIMD3<Float>, z: SIMD3<Float>
        func matrice(scala s: Float) -> simd_float4x4 {
            simd_float4x4(columns: (SIMD4(x * s, 0), SIMD4(y * s, 0), SIMD4(z * s, 0), SIMD4(o, 1)))
        }
    }

    /// Una cornice da due punti (l'asse lungo) e un riferimento: `laterale` (verso la sinistra della persona) o `avanti`.
    /// `verso` = 1: l'asse y va dal primo punto al secondo (busto, testa, mano); −1 (gli arti): dal secondo al primo, così col
    /// braccio giù y punta in su, come nel modello.
    private func cornice(_ a: SIMD3<Float>, _ b: SIMD3<Float>, laterale: SIMD3<Float>?, avanti: SIMD3<Float>? = nil, verso: Float = -1) -> Cornice? {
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
        return Cornice(o: a, x: x, y: y, z: simd_cross(x, y))
    }

    private func traslazione(_ v: SIMD3<Float>) -> simd_float4x4 {
        var m = matrix_identity_float4x4
        m.columns.3 = SIMD4(v.x, v.y, v.z, 1)
        return m
    }
    private func scalatura(_ s: Float) -> simd_float4x4 { simd_float4x4(diagonal: SIMD4(s, s, s, 1)) }

    // MARK: Le maschere (ovale, lente, metà) e i nomi

    private func maschere(_ v: ARSCNView, visibile: Bool) {
        let W = Float(v.bounds.width), H = Float(v.bounds.height)
        guard W > 1, H > 1, let pov = v.pointOfView else { return }
        let nelCorpo = modo == .corpo
        func schermo(_ p: SIMD3<Float>) -> SIMD3<Float> { let q = v.projectPoint(SCNVector3(p.x, p.y, p.z)); return SIMD3(q.x, q.y, q.z) }
        func ndc(_ x: Float, _ y: Float) -> SIMD2<Float> { SIMD2(x / W * 2 - 1, 1 - y / H * 2) }
        // l'ovale della testa, diritto sullo schermo: il centro dal cranio, la misura dai punti per metro a quella distanza
        let c = misure.simdConvertPosition(SIMD3<Float>(0, -0.02, 0.01), to: nil)
        let sc = schermo(c)
        var lato = simd_cross(simd_normalize(c - pov.simdWorldPosition), SIMD3<Float>(0, 1, 0))
        if simd_length(lato) < 0.1 { lato = SIMD3<Float>(1, 0, 0) }
        let s1 = schermo(c + simd_normalize(lato) * 0.1)
        let perMetro = max(1, simd_length(SIMD2(s1.x - sc.x, s1.y - sc.y)) / 0.1)
        let cc = ndc(sc.x, sc.y)
        let ovale = SIMD4<Float>(cc.x, cc.y, max(0.02, 0.118 * scala * perMetro / W * 2), max(0.02, 0.158 * scala * perMetro / H * 2))
        // la metà: il piano della persona (la testa nel SELFIE, il busto nel CORPO), nel mondo; resta la metà scelta sullo schermo
        var piano = SIMD4<Float>(1, 0, 0, 0), meta: Float = 0
        let busto = indiceSegmento["busto"].flatMap { $0 < segmenti.count ? segmenti[$0] : nil }
        let bacino = vec(corpoM?.intest.giunture?["bacino"])
        if scelte.parte == .sinistra || scelte.parte == .destra {
            let rif = nelCorpo ? (busto ?? testa) : testa
            let P = nelCorpo ? rif.simdConvertPosition(bacino + SIMD3<Float>(0, 0.136, 0), to: nil) : c
            var n = rif.simdConvertVector(SIMD3<Float>(1, 0, 0), to: nil)
            if simd_length(n) > 0.0001 {
                n = simd_normalize(n)
                let segno: Float = schermo(P + n * 0.05).x >= schermo(P).x ? 1 : -1       // n verso destra o sinistra sullo schermo
                n *= scelte.parte == .sinistra ? -segno : segno                          // si tiene la metà verso cui punta n
                piano = SIMD4(n.x, n.y, n.z, -simd_dot(n, P))
                meta = 1
            }
        }
        // la lente: segue la persona, o il dito
        var lenteV = SIMD4<Float>(0, 0, 0, 1)
        var anello: (centro: CGPoint, raggio: CGFloat)?
        if scelte.parte == .lente {
            let centro: CGPoint
            if let l = lente {
                centro = l
            } else if nelCorpo, let b = busto {
                let p = schermo(b.simdConvertPosition(bacino + SIMD3<Float>(0, 0.236, 0.05), to: nil)); centro = CGPoint(x: CGFloat(p.x), y: CGFloat(p.y))
            } else {
                centro = CGPoint(x: CGFloat(sc.x), y: CGFloat(sc.y))
            }
            let r = min(W, H) * 0.3
            let q = ndc(Float(centro.x), Float(centro.y))
            lenteV = SIMD4(q.x, q.y, r / W * 2, r / H * 2)
            anello = (centro: centro, raggio: CGFloat(r))
        }
        let opzioni = SIMD4<Float>(meta, Float(max(0.02, scelte.sfuma / 100 * 0.8)), 0, 0)
        var tutti = Array(materiali.values)
        if let vm = velo?.geometry?.firstMaterial { tutti.append(vm) }
        for m in tutti {
            MaterialiRaggiX.imposta(m, "xrOvale", ovale); MaterialiRaggiX.imposta(m, "xrLente", lenteV)
            MaterialiRaggiX.imposta(m, "xrPiano", piano); MaterialiRaggiX.imposta(m, "xrOpzioni", opzioni)
        }
        nomi(v, schermo: schermo, piano: meta > 0 ? piano : nil, lente: anello, visibile: visibile)
    }

    private func nomi(_ v: ARSCNView, schermo: (SIMD3<Float>) -> SIMD3<Float>, piano: SIMD4<Float>?, lente: (centro: CGPoint, raggio: CGFloat)?, visibile: Bool) {
        guard let tela else { return }
        var voci: [TelaRaggiX.Voce] = []
        if visibile && scelte.etichette, let tm = testaM, let cm = corpoM {
            let W = v.bounds.width
            func aggiungi(_ e: EtichettaIntestX, _ w: SIMD3<Float>, taglio: Bool) {
                guard voci.count < 18, let s = StratoRaggiX(rawValue: e.s), scelte.accesi.contains(s) else { return }
                let q = schermo(w)
                guard q.z <= 1, CGFloat(q.y) >= tela.cima + 6, CGFloat(q.y) <= tela.fondo - 6, q.x >= 0, CGFloat(q.x) <= W else { return }
                if let l = lente, hypot(CGFloat(q.x) - l.centro.x, CGFloat(q.y) - l.centro.y) > l.raggio { return }
                if taglio, let pl = piano, simd_dot(SIMD3(pl.x, pl.y, pl.z), w) + pl.w < 0 { return }     // la metà spenta: niente nomi
                voci.append(TelaRaggiX.Voce(testo: e.t, colore: s.colore, punto: CGPoint(x: CGFloat(q.x), y: CGFloat(q.y))))
            }
            if modo == .selfie && !corpoInteroSelfie {  // SELFIE da vicino: i nomi della testa (e della mano) e del busto; intera: del corpo
                let perno = vec(tm.intest.perno)
                for (i, e) in tm.intest.etichette.enumerated() {
                    var p = vec(e.p)
                    if e.s == "mano" {
                        guard !mano.isHidden, manoVista > 0, let o = ossoEtichetta[i], o < ossaMano.count else { continue }
                        aggiungi(e, ossaMano[o].nodo.simdConvertPosition(p, to: nil), taglio: false)
                        continue
                    }
                    if e.j == 1 {
                        let d = p - perno, cb = cos(bocca), sb = sin(bocca)
                        p = perno + SIMD3(d.x, d.y * cb - d.z * sb, d.y * sb + d.z * cb)
                    }
                    aggiungi(e, misure.simdConvertPosition(p, to: nil), taglio: true)
                }
            }
            for e in cm.intest.etichette {
                guard let g = e.g, g >= 0, g < segmenti.count else { continue }
                aggiungi(e, segmenti[g].simdConvertPosition(vec(e.p), to: nil), taglio: true)
            }
        }
        tela.mostra(voci, lente: visibile ? lente : nil)
    }

    // MARK: Le righe sotto OCCHI · RAGGI X

    private func scriviRighe(_ t: TimeInterval) {
        switch modo {
        case .selfie?:
            guard visoVisto > 0, t - visoVisto < 0.4 else { stato.mostra([("xr", "RAGGI X · CERCO IL VISO")]); return }
            var r: [(chiave: String, testo: String)] = [("xr", "RAGGI X · TESTA AGGANCIATA")]
            if corpoInteroSelfie { r.append(("c", "CORPO AGGANCIATO")) }
            if bocca > 0.12 { boccaAperta = true } else if bocca < 0.08 { boccaAperta = false }
            if boccaAperta { r.append(("b", "MANDIBOLA APERTA")) }
            if !mano.isHidden { r.append(("m", "MANO AGGANCIATA")) }
            stato.mostra(r)
        case .corpo?:
            guard corpoVisto > 0, t - corpoVisto < 0.4 else { stato.mostra([("xr", "RAGGI X · CERCO IL CORPO"), ("c", "INQUADRI LA PERSONA DALLA TESTA AI PIEDI")]); return }
            stato.mostra([("xr", "RAGGI X · CORPO AGGANCIATO")])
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

    var body: some View {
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
            Text("Un modello 3D vero di un adulto, agganciato alla persona: dove stanno le strutture di solito, non una lastra né uno strumento medico. Tutto resta sul telefono. SELFIE, la fotocamera davanti: da vicino testa e spalle, da lontano (telefono appoggiato, fino a 3 metri) la persona intera. CORPO, quella dietro: la persona intera, seguita in 3D. Anatomia: BodyParts3D, © DBCLS (CC BY 4.0 e CC BY-SA 2.1 JP).")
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
                interruttore("Etichette", colore: 0x4fe3ff, acceso: dati.scelte.etichette) { dati.scelte.etichette.toggle() }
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
