import Foundation

// MARK: - MARK XVI · MUOVERSI NELL'INTERFACCIA A VOCE
// (il signore, 23 dic 17:53: «se ci sono comandi vocali da aggiungere per muoversi nella nuova interfaccia, aggiungili»)
// La stessa scala delle dita: reattore solo › icone › cerchi › cerchio aperto. Una frase, un'azione, tutta fatta dall'app, senza cervello:
//  · «mostra le icone», «torna alle icone» · «nascondi le icone», «solo il reattore» · «apri i cerchi», «vista a cerchi» · «cambia vista»
//  · «apri Perception», «apri Biometrics», «apri il cerchio Operations», «vai a Engineering», «mostrami Intelligence» (e in italiano: «apri biometria»)
//  · «chiudi Perception», «chiudi il cerchio», «chiudi i cerchi»
// «Chiudi» e «indietro» da soli, con JARVIS davanti e i cerchi in scena, scendono un gradino.
// Solo frasi intere: «apri la porta dei cerchi», «che icone hai?» restano a JARVIS.

nonisolated enum ComandoPalco: Equatable {
    case icone
    case reattore
    case cerchi
    case vista                    // il tasto VISTA
    case apri(String)             // il cerchio, col suo nome a schermo (PERCEPTION…)
    case chiudi(String?)          // quel cerchio; nil: quelli aperti (se non ce ne sono, dai cerchi si torna alle icone)

    /// Come la trascrizione può scrivere i cinque nomi (detti in inglese da un italiano) e come si dicono in italiano.
    private static let inglesi: [(String, String)] = [
        ("BIOMETRICS", "biometrics?|biometrix|bio metrics?|bio metrix|baiometrics?"),
        ("OPERATIONS", "operations?|operescions?|operescion|operescionz|opereishons?"),
        ("PERCEPTION", "perceptions?|persepscion|persepshon|persepsion|percepscion|perseption|percepsion"),
        ("ENGINEERING", "engineerings?|enginering|enginiring|engineerin|engine ering|ingineering|ingegnering"),
        ("INTELLIGENCE", "intelligence|intelligens|inteligence|intelligenc|intelligences"),
    ]
    private static let italiani: [(String, String)] = [
        ("BIOMETRICS", "biometria|biometriche|biometrica|biometrici|biometrico"),
        ("OPERATIONS", "operazioni"),
        ("PERCEPTION", "percezione|percezioni"),
        ("ENGINEERING", "ingegneria"),
        ("INTELLIGENCE", "intelligenza"),
    ]
    private static let radici = ["icon", "cerchi", "reattore", "vista", "visualizz", "biometri", "baiometri", "bio metri", "operation", "operesc", "opereish", "operazion",
                                  "percep", "persep", "percez", "engin", "ingegn", "ingin", "intellig", "intelig"]
    private static let articolo = "(il |lo |la |l |i |gli |le )?"
    private static let mostra = "(apri|aprimi|riapri|mostra|mostrami|rimostrami|fammi vedere|vediamo|vai|torna|tornami|passa|passami|metti|rimetti|rimettimi|riportami|richiama|tira fuori|fuori|entra)( a| ai| al| alla| alle| in| nei| nel| nella| nelle| su| sui)? "
    private static let togli = "(nascondi|nascondimi|chiudi|chiudimi|richiudi|togli|toglimi|leva|via|metti via|manda via|fai sparire|fai rientrare|ritira|spegni|esci)( da| dal| dalla| dai| dalle)? "

    /// Il comando; nil: la frase non è di qui. `esplicito`: dice cosa fare (col verbo), vale anche senza «Jarvis» con l'interfaccia davanti.
    static func capisci(_ frase: String) -> (comando: ComandoPalco, esplicito: Bool)? {
        // quasi tutte le frasi non parlano di questo: si scartano qui, senza nessun conto (questa domanda si fa mentre lui sta ancora parlando)
        let grezza = frase.lowercased().folding(options: .diacriticInsensitive, locale: Locale(identifier: "it_IT"))
        guard radici.contains(where: { grezza.contains($0) }) else { return nil }
        let t = ComandoTab.pulisci(frase).replacingOccurrences(of: #" (cortesemente|piacere|per piacere|pure|un attimo)$"#, with: "", options: .regularExpression)
        guard !t.isEmpty, t.split(separator: " ").count <= 7 else { return nil }
        func e(_ r: String) -> Bool { t.range(of: "^(" + r + ")$", options: .regularExpression) != nil }
        let icone = "(le |tutte le )?icone|(la )?(vista|modalita) (a |ad |delle |con le )?icone"
        let cerchi = "(i )?(cinque )?cerchi|(la )?(vista|modalita) (a |ad |dei |con i )?cerchi"

        // il reattore da solo
        if e("(solo|soltanto|lascia solo|voglio solo|mostra solo|mostrami solo|fammi vedere solo) (il )?reattore|(il )?reattore (da )?solo|reattore e basta") { return (.reattore, true) }
        if e(togli + "(" + icone + ")") { return (.reattore, true) }
        // le icone
        if e(mostra + "(" + icone + ")") { return (.icone, true) }
        if e(icone) { return (.icone, false) }
        // i cerchi
        if e(mostra + "(" + cerchi + ")") { return (.cerchi, true) }
        if e(cerchi) { return (.cerchi, false) }
        if e(togli + "(" + cerchi + "|(il |questo |quel )?cerchio|tutti i cerchi)") { return (.chiudi(nil), true) }
        // il tasto VISTA
        if e("cambia(mi)? (la )?(vista|visualizzazione)|(l )?altra vista|(la )?vista dopo|passa all altra vista") { return (.vista, true) }
        // i cinque cerchi per nome
        let cerchio = "((il |nel |al |sul )?(cerchio|gruppo) (di |del |della |delle )?)"
        for (nome, modi) in inglesi {
            if e(mostra + cerchio + "?" + articolo + "(" + modi + ")") { return (.apri(nome), true) }
            if e(togli + cerchio + "?" + articolo + "(" + modi + ")") { return (.chiudi(nome), true) }
            if e(cerchio + "?(" + modi + ")") { return (.apri(nome), false) }
        }
        // in italiano solo con «apri»/«chiudi» o dicendo «cerchio»: «mostrami le operazioni» può voler dire altro
        for (nome, modi) in italiani {
            if e("(apri|aprimi|riapri) " + articolo + "(" + modi + ")") || e("(" + mostra + ")?" + cerchio + articolo + "(" + modi + ")") { return (.apri(nome), true) }
            if e("(chiudi|chiudimi|richiudi) " + articolo + "(" + modi + ")") || e(togli + cerchio + articolo + "(" + modi + ")") { return (.chiudi(nome), true) }
        }
        return nil
    }

    static func riconosci(_ frase: String) -> ComandoPalco? { capisci(frase)?.comando }
}
