import Foundation
import HealthKit
import WatchConnectivity
import WatchKit

/// 14.0 (34) · «MISURA ADESSO» dal Cuore dell'iPhone (scelta del signore, 9 dic): l'iPhone fa partire questa app con una sessione di
/// Salute (HKHealthStore.startWatchApp); qui si legge il battito per 15 secondi, si scarta l'allenamento (in Salute non resta niente)
/// e il numero torna all'iPhone («polso_battito», oppure «polso_battito_errore» col perché).
@MainActor
final class MisuraPolso: NSObject {
    static let condivisa = MisuraPolso()

    private let store = HKHealthStore()
    private var sessione: HKWorkoutSession?
    private var builder: HKLiveWorkoutBuilder?
    private var battiti: [Double] = []
    private var finita = true

    /// La sessione chiesta dall'iPhone: una alla volta.
    func avvia(_ configurazione: HKWorkoutConfiguration) {
        guard finita else { return }
        finita = false
        battiti = []
        Task {
            let battito = HKQuantityType(.heartRate)
            try? await store.requestAuthorization(toShare: [HKObjectType.workoutType()], read: [battito])
            do {
                let s = try HKWorkoutSession(healthStore: store, configuration: configurazione)
                let b = s.associatedWorkoutBuilder()
                b.dataSource = HKLiveWorkoutDataSource(healthStore: store, workoutConfiguration: configurazione)
                b.delegate = self
                sessione = s
                builder = b
                let ora = Date()
                s.startActivity(with: ora)
                try await b.beginCollection(at: ora)
                try? await Task.sleep(for: .seconds(15))
                chiudi()
            } catch {
                chiudi(errore: "La misura non è partita sull'orologio")
            }
        }
    }

    /// Fine: la sessione si chiude e si butta (niente allenamento in Salute); all'iPhone la media degli ultimi battiti letti.
    private func chiudi(errore: String? = nil) {
        guard !finita else { return }
        finita = true
        sessione?.end()
        builder?.discardWorkout()
        sessione = nil
        builder = nil
        let ultimi = battiti.suffix(5)
        let letto = errore == nil && !ultimi.isEmpty
        if letto {
            manda(["polso_battito": ultimi.reduce(0, +) / Double(ultimi.count)])
        } else {
            manda(["polso_battito_errore": errore ?? "L'orologio non ha letto il battito: lo stringa un po' al polso e riprovi"])
        }
        WKInterfaceDevice.current().play(letto ? .success : .failure)   // 15.0 (19): prima vibrava «riuscita» anche senza battito
    }

    private func manda(_ dati: [String: Any]) {
        var m = dati
        m["quando"] = Date().timeIntervalSince1970
        guard WCSession.isSupported() else { return }
        let s = WCSession.default
        guard s.activationState == .activated else { return }
        if s.isReachable { s.sendMessage(m, replyHandler: nil, errorHandler: nil) } else { s.transferUserInfo(m) }
    }

    fileprivate func letto(_ bpm: Double) { battiti.append(bpm) }
}

extension MisuraPolso: HKLiveWorkoutBuilderDelegate {
    nonisolated func workoutBuilderDidCollectEvent(_ workoutBuilder: HKLiveWorkoutBuilder) {}

    nonisolated func workoutBuilder(_ workoutBuilder: HKLiveWorkoutBuilder, didCollectDataOf collectedTypes: Set<HKSampleType>) {
        let battito = HKQuantityType(.heartRate)
        guard collectedTypes.contains(battito), let q = workoutBuilder.statistics(for: battito)?.mostRecentQuantity() else { return }
        let bpm = q.doubleValue(for: HKUnit.count().unitDivided(by: .minute()))
        Task { @MainActor in MisuraPolso.condivisa.letto(bpm) }
    }
}

/// L'iPhone apre l'app con la configurazione di Salute: la misura parte da qui.
final class DelegatoPolso: NSObject, WKApplicationDelegate {
    func handle(_ workoutConfiguration: HKWorkoutConfiguration) {
        MisuraPolso.condivisa.avvia(workoutConfiguration)
    }
}
