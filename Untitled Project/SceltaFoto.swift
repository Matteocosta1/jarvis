#if os(iOS)
import SwiftUI
import PhotosUI
import UIKit
import UniformTypeIdentifiers

/// 27 nov · FOTO INSIEME (mockup approvato dal signore, JARVIS Mark XIII v111): «Scegli dalla libreria» apre il selettore di iOS
/// con la scelta multipla, fino a `limite` foto, nell'ordine in cui il signore le tocca. Le foto tornano già nell'ordine scelto.
/// «Scatta una foto» resta la fotocamera di sempre (`Fotocamera`, una foto).
/// 4 dic · VIDEO (pagina «JARVIS · Video», approvata dal signore alle 23:40): con `suVideo` il selettore mostra anche i video; se fra
/// le scelte c'è un video parte solo quello (il primo), copiato in un file temporaneo: le foto scelte insieme restano fuori.
struct SceltaFoto: UIViewControllerRepresentable {
    let limite: Int
    let suFoto: ([UIImage]) -> Void
    var suVideo: ((URL, Bool) -> Void)? = nil
    @Environment(\.chiudiOVia) var chiudi

    func makeUIViewController(context: Context) -> PHPickerViewController {
        var c = PHPickerConfiguration()
        c.filter = suVideo == nil ? .images : .any(of: [.images, .videos])
        c.selectionLimit = limite
        c.selection = .ordered
        let p = PHPickerViewController(configuration: c)
        p.delegate = context.coordinator
        return p
    }

    func updateUIViewController(_ controller: PHPickerViewController, context: Context) {}

    func makeCoordinator() -> Coordinatore { Coordinatore(self) }

    final class Coordinatore: NSObject, PHPickerViewControllerDelegate {
        let padre: SceltaFoto
        init(_ padre: SceltaFoto) { self.padre = padre }

        func picker(_ picker: PHPickerViewController, didFinishPicking results: [PHPickerResult]) {
            let fornitori: [NSItemProvider] = results.map(\.itemProvider)
            let suFoto = padre.suFoto
            let suVideo = padre.suVideo
            padre.chiudi()
            guard !fornitori.isEmpty else { return }          // «Annulla»: niente
            if let suVideo, let v = fornitori.first(where: { $0.hasItemConformingToTypeIdentifier(UTType.movie.identifier) }) {
                let altre = fornitori.count > 1
                Task { @MainActor in
                    if let url = await SceltaFoto.caricaVideo(v) { suVideo(url, altre) }
                }
                return
            }
            Task { @MainActor in
                var immagini: [UIImage] = []
                for f in fornitori {                          // una dopo l'altra: l'ordine resta quello scelto dal signore
                    if let i = await SceltaFoto.carica(f) { immagini.append(i) }
                }
                if !immagini.isEmpty { suFoto(immagini) }
            }
        }
    }

    /// Il video scelto (anche da iCloud: iOS lo scarica), copiato in un file temporaneo: quello di iOS sparisce appena finito qui.
    nonisolated static func caricaVideo(_ f: NSItemProvider) async -> URL? {
        await withCheckedContinuation { (c: CheckedContinuation<URL?, Never>) in
            _ = f.loadFileRepresentation(forTypeIdentifier: UTType.movie.identifier) { url, _ in
                guard let url else { c.resume(returning: nil); return }
                let est = url.pathExtension.isEmpty ? "mov" : url.pathExtension
                let copia = FileManager.default.temporaryDirectory.appendingPathComponent("video-\(UUID().uuidString).\(est)")
                do { try FileManager.default.copyItem(at: url, to: copia); c.resume(returning: copia) } catch { c.resume(returning: nil) }
            }
        }
    }

    /// L'immagine di una foto scelta (anche da iCloud: iOS la scarica). Nil se non si può leggere.
    static func carica(_ f: NSItemProvider) async -> UIImage? {
        guard f.canLoadObject(ofClass: UIImage.self) else { return nil }
        return await withCheckedContinuation { (c: CheckedContinuation<UIImage?, Never>) in
            _ = f.loadObject(ofClass: UIImage.self) { oggetto, _ in
                c.resume(returning: oggetto as? UIImage)
            }
        }
    }
}
#endif
