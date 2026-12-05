#if os(iOS)
import Foundation
import SwiftUI
import Translation

/// Una frase tradotta per la ricerca: l'italiano scritto e l'inglese (nil: la traduzione non è riuscita, si usa il dizionario).
nonisolated struct TraduzioneRicerca: Equatable, Sendable {
    let it: String
    let en: String?
}

/// 5 dic · RICERCA in tutto il rullino: la frase scritta in Foto tradotta in inglese da Apple, sul telefono (gratis; la prima volta
/// iOS chiede da solo di scaricare italiano e inglese). Il modello del rullino capisce l'inglese. Prima di iOS 18 la traduzione non
/// c'è: la sezione ripiega sulle parole del dizionario (FotoLocali.ingleseDiRipiego).
struct TraduciRicerca: ViewModifier {
    let testo: String                                  // la frase da tradurre ("" = niente)
    @Binding var risultato: TraduzioneRicerca?

    static var disponibile: Bool {
        if #available(iOS 18.0, *) { return true }
        return false
    }

    func body(content: Content) -> some View {
        if #available(iOS 18.0, *) {
            content.modifier(TraduciRicerca18(testo: testo, risultato: $risultato))
        } else {
            content
        }
    }
}

@available(iOS 18.0, *)
private struct TraduciRicerca18: ViewModifier {
    let testo: String
    @Binding var risultato: TraduzioneRicerca?
    @State private var configurazione: TranslationSession.Configuration?
    @State private var daFare = ""

    func body(content: Content) -> some View {
        let frase = daFare
        content
            .translationTask(configurazione) { sessione in
                guard !frase.isEmpty else { return }
                let inglese = try? await sessione.translate(frase).targetText
                Task { @MainActor in risultato = TraduzioneRicerca(it: frase, en: inglese) }
            }
            // mentre scrive non si traduce a ogni lettera: la frase ferma per un terzo di secondo
            .task(id: testo) {
                guard !testo.isEmpty, testo != daFare else { return }
                try? await Task.sleep(for: .milliseconds(320))
                guard !Task.isCancelled else { return }
                daFare = testo
                if configurazione == nil {
                    configurazione = TranslationSession.Configuration(source: Locale.Language(identifier: "it"), target: Locale.Language(identifier: "en"))
                } else {
                    configurazione?.invalidate()
                }
            }
    }
}
#endif
