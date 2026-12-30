"""il guscio di una dichiarazione: firme vere, corpi vuoti (per controllare chi la usa senza tirarsi dietro tutta l'app)"""
import re
from tira import pulito
MOD = r"(?:(?:@\w+(?:\([^)]*\))?|private(?:\(set\))?|fileprivate(?:\(set\))?|public|final|nonisolated(?:\(unsafe\))?|static|class|override|mutating|nonmutating|lazy|weak|unowned|convenience|required|indirect|open|@MainActor|dynamic|isolated|consuming|borrowing|async)\s+)*"
FUN = re.compile(r"^" + MOD + r"(func|init|deinit|subscript)\b")
VAR = re.compile(r"^" + MOD + r"(var|let)\s+(\w+|\()")
TIPO = re.compile(r"^" + MOD + r"(class|struct|enum|actor|protocol|extension)\s+(\w[\w.]*)")


def chiude(p, i):
    b = 0
    for j in range(i, len(p)):
        if p[j] == "{": b += 1
        elif p[j] == "}":
            b -= 1
            if b == 0: return j
    return len(p) - 1


def prima_graffa(p, da=0):
    """la prima { fuori da parentesi e quadre"""
    b = 0
    for j in range(da, len(p)):
        c = p[j]
        if c in "([": b += 1
        elif c in ")]": b -= 1
        elif c == "{" and b == 0: return j
    return -1


def membri(t, p):
    """divide il corpo di un tipo nei suoi membri (testo, pulito)"""
    out = []; i = 0; n = len(p)
    while i < n:
        while i < n and p[i] in " \t\n;": i += 1
        if i >= n: break
        ini = i; b = 0
        while i < n:
            c = p[i]
            if c in "([{": b += 1
            elif c in ")]}": b -= 1
            if b == 0 and c in "\n;":
                # finito? non se la riga dopo continua (where, {, ., ?, :, operatori) o questa finisce con un segno aperto
                q = p[ini:i].rstrip(); d = p[i + 1:].lstrip()
                attr = re.fullmatch(r"(?:@\w+(?:\([^)]*\))?\s*)+", p[ini:i].strip() or "x")
                if c == ";" or not (attr or q.endswith((",", "=", ":", "->", "&&", "||", " ?", "+", "(", "&")) or re.match(r"(where\b|\{|\.|\?|:|&&|\|\||\+|->|\?\?)", d)): break
            i += 1
        out.append((t[ini:i], p[ini:i])); i += 1
    return out


def guscio(t, tipi_veri=True):
    p = pulito(t, False); s = p.lstrip(); d = len(p) - len(s); t = t[d:]; p = p[d:]
    piatto = re.sub(r"\n\s*", " ", p)
    m = TIPO.match(piatto)
    if m:
        a = prima_graffa(p); z = chiude(p, a); testa = t[:a]
        corpo = [guscio_membro(x, y, m.group(1)) for x, y in membri(t[a + 1:z], p[a + 1:z])]
        return testa + "{\n" + "\n".join("    " + c for c in corpo if c) + "\n}"
    return guscio_membro(t, p, "")


def guscio_membro(t, p, in_tipo):
    if not p.strip(): return ""
    piatto = re.sub(r"\n\s*", " ", p.strip())
    if piatto.startswith("#"): return ""
    if in_tipo and re.match(r"^(?:@\w+(?:\([^)]*\))?\s+)*(?:static\s+)?(private|fileprivate)\s", piatto): return ""       # chi usa il tipo non lo vede
    if TIPO.match(piatto) and not FUN.match(piatto) and not VAR.match(piatto): return guscio(t)
    m = FUN.match(piatto)
    if m:
        if m.group(1) == "deinit": return ""
        a = prima_graffa(p)
        if a < 0: return t.strip()
        testa = t[:a].rstrip()
        if "some View" in testa.split("->")[-1]: return testa + " { EmptyView() }"
        if m.group(1) == "subscript": return testa + " { fatalError() }"
        return testa + " { fatalError() }"
    m = VAR.match(piatto)
    if m:
        # var nome: Tipo = valore { didSet }   ·   var nome: Tipo { … }
        b = 0; uguale = -1; graffa = -1; due = -1
        for j, c in enumerate(p):
            if c in "([": b += 1
            elif c in ")]": b -= 1
            elif c == "<": b += 0
            elif b == 0 and c == ":" and due < 0 and uguale < 0: due = j
            elif b == 0 and c == "=" and uguale < 0 and p[j - 1] not in "!<>=" and p[j + 1:j + 2] != "=": uguale = j
            elif c == "{" and b == 0:
                graffa = j; break
        if graffa >= 0 and uguale < 0:                         # calcolata
            testa = t[:graffa].rstrip(); dentro = p[graffa:]
            if re.search(r"some View\s*$", testa): return testa + " { EmptyView() }"
            if re.search(r"\b(willSet|didSet)\b", dentro.split("{")[1][:40] if dentro.count("{") > 1 else dentro[:40]): return testa   # deposito con osservatore
            return testa + (" { get { fatalError() } set { } }" if re.search(r"\bset\s*(\(\w+\))?\s*\{", dentro) else " { fatalError() }")
        if uguale >= 0:
            fine = len(p)
            if graffa >= 0:
                z = chiude(p, graffa); testo = p[graffa:z + 1]
                if re.match(r"\{\s*(willSet|didSet)\b", testo): fine = graffa
            if due >= 0 and due < uguale:
                tipo = t[due + 1:uguale].strip()
                if tipo.endswith("?") and " let " not in " " + piatto.split(":")[0] + " ": return t[:uguale].rstrip() + " = nil"
                if re.match(r"^(Bool|Int|Double|CGFloat|String|Float|TimeInterval)$", tipo): return t[:fine].rstrip()
                return t[:uguale].rstrip() + " = { fatalError() }()"
            return t[:fine].rstrip()
        return t.strip()
    return t.strip()


if __name__ == "__main__":
    import sys, glob
    from tira import indice, R
    d, e = indice(glob.glob(R + "Untitled Project/**/*.swift", recursive=True) + glob.glob(R + "*.swift"))
    print(guscio(d[sys.argv[1]][1]))
