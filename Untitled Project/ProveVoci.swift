#if DEBUG && os(iOS)
import AVFoundation
import Foundation
import SwiftUI
import UIKit
import QuartzCore

// MARK: - IL ROBOT · le voci di iOS (2 gen 2027)
// iOS 27 tiene fermo il filo che gli chiede le voci finché non gliele dà un lavoro suo, sui fili in comune di Swift. Chieste da quei fili all'avvio e a ogni
// apertura di Impostazioni, due volte (stanotte e oggi) li hanno fermati tutti: lo schermo si muoveva e l'app non faceva più niente.
// Dieci aperture di Impostazioni una dietro l'altra, appena partita l'app (è quando iOS è più lento): dopo ognuna un lavoro qualsiasi deve passare subito.
// Se restasse tutto fermo questa prova non andrebbe più avanti: lo dice BattitoComune (riga C), e il Mac fotografa i fili.

extension RegistaTocco {
    func provaVoci() async {
        guard let g = ganci else { return }
        for k in 0..<10 {
            g.jarvis.repartoRichiesto = .impostazioni
            await dormi(1.2)
            let aperta = g.pila.voceDavanti?.sezione.nome ?? "-"
            let t0 = CACurrentMediaTime()
            await Task.detached(priority: .userInitiated) { }.value
            let t = CACurrentMediaTime() - t0
            esito("voci-apre", ["ok": aperta != "-" && t < 1, "volta": k, "davanti": aperta, "passa_ms": Int(t * 1000)])
            g.chiudiSezioni()
            await dormi(0.7)
        }
        await comanda(["foto": "voci"])
        // la voce dell'iPhone scritta in un file, come per il suono delle notifiche: o il file c'è, o entro venti secondi si va avanti col suono di iOS
        for k in 0..<2 {
            let f = FileManager.default.temporaryDirectory.appendingPathComponent("prova-voce-\(k).caf")
            try? FileManager.default.removeItem(at: f)
            let t0 = CACurrentMediaTime()
            let si = await FileVoceAvviso.daVoceIphone("Sir, la prova della voce numero \(k).", voce: Jarvis.voceScelta()?.identifier, a: f)
            let peso = (try? FileManager.default.attributesOfItem(atPath: f.path)[.size] as? Int) ?? 0
            let s = CACurrentMediaTime() - t0
            esito("voci-file", ["ok": si ? peso > 4096 : s < 22, "scritto": si, "byte": peso, "ms": Int(s * 1000)])
        }
    }
}
#endif
