import Foundation
import SwiftUI

// L'app minuscola: la testata dell'iPhone (misura vera e ingrandita) e quella dell'orologio, coi tempi veri dell'avvio, a ripetizione.
@main struct BancoScritta: App { var body: some Scene { WindowGroup { Casa() } } }

struct Casa: View {
    @State private var giro = 0
    @State private var polso = 0
    var body: some View {
        ZStack(alignment: .topLeading) {
            Color(red: 2 / 255, green: 8 / 255, blue: 10 / 255).ignoresSafeArea()
            VStack(alignment: .leading, spacing: 30) {
                Testata().id(giro)
                Testata().id(giro + 100_000).scaleEffect(1.75, anchor: .topLeading).frame(height: 80, alignment: .topLeading)
                Polso().id(polso)
                Polso().id(polso + 100_000).scaleEffect(1.75, anchor: .topLeading).frame(height: 60, alignment: .topLeading)
            }
            .padding(16)
        }
        .preferredColorScheme(.dark)
        .task { while !Task.isCancelled { try? await Task.sleep(for: .seconds(8)); giro += 1 } }
        .task { while !Task.isCancelled { try? await Task.sleep(for: .seconds(17)); polso += 1 } }
    }
}

struct Testata: View {
    @State private var testo = ""
    @State private var nome = ""
    @State private var cuffie = false
    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text("J.A.R.V.I.S.").font(.system(size: 20, weight: .bold, design: .monospaced)).tracking(5).foregroundStyle(.white)
            HStack(alignment: .firstTextBaseline, spacing: 0) {
                ScrittaAvvio(testo: testo, nome: nome)
                    .font(.system(size: 10, weight: .medium, design: .monospaced))
                    .tracking(3)
                if cuffie { Text("· HEADPHONES").font(.system(size: 10, weight: .medium, design: .monospaced)).tracking(3).foregroundStyle(Color.tenue) }
            }
        }
        .task {                                                    // la stessa scaletta di accendi()
            testo = ScrittaAvvio.avvio
            let v = 1.6, zero = Date().addingTimeInterval(0.65 / 1.6)
            func fino(_ t: Double) async { let m = zero.addingTimeInterval(t).timeIntervalSinceNow; if m > 0 { try? await Task.sleep(for: .seconds(m)) } }
            for (k, c) in Partitura.colpi.enumerated() { await fino(c / v); nome = Partitura.nomi[k].uppercased() }
            await fino(max(4.35 / v, (Partitura.colpi.last ?? 0) / v + 0.12 / v)); testo = ScrittaAvvio.linea
            try? await Task.sleep(for: .seconds(2.4 / v)); testo = Partitura.marca
            try? await Task.sleep(for: .seconds(PassiScritta.cuffie)); withAnimation(.easeOut(duration: 0.6)) { cuffie = true }
        }
    }
}

struct Polso: View {
    @State private var zero = Date().addingTimeInterval(0.3)
    var body: some View {
        TestaPolso(zero: zero, icone: IconePolso().icone(), finita: false)
            .frame(width: 176)                                    // SE 44 mm: 184 punti, meno i 4 per lato della vista
            .padding(.vertical, 6)
            .overlay(RoundedRectangle(cornerRadius: 10).stroke(Color.ciano.opacity(0.15)))
    }
}
