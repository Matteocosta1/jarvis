from centro import *
ep=sq("select id, vettore_g::text, coalesce(banale,false), riservato is not null from clone_episodi where vettore_g is not null order by id"); EID=[r[0] for r in ep]; EV=n(V([r[1] for r in ep])); em=EV.mean(0); EP={i:k for k,i in enumerate(EID)}
DM=json.load(open('/home/claude/lab/sonno/domande.json')); D=[(pos[PER[imp(d["domanda"])]],EP[d["ep"]]) for d in DM if imp(d["domanda"]) in PER and d["ep"] in EP]
no=sq("select n.episodio, v.vettore::text from clone_notte n join clone_vettori v on v.impronta=n.impronta_riga where n.giro='a mano' and n.stato='valido' order by n.id"); NE=np.array([EP.get(r[0],-1) for r in no]); NV=n(V([r[1] for r in no])); nm=NV.mean(0)
pz=sq("select p.id_episodio, v.vettore::text from clone_pezzi p join clone_vettori v on v.impronta=clone_impronta_riga(p.testo)"); PE=np.array([EP.get(r[0],-1) for r in pz]); PV=n(V([r[1] for r in pz])); pm=PV.mean(0)
def rango(f):
    rk=[]
    for j,g in D: s=f(WQ[j]); rk.append(int((s>s[g]).sum())+1)
    rk=np.array(rk); return [int((rk<=c).sum()) for c in (1,2,3,5,10)],round(float(np.mean(1/rk)),3)
def massimo(z,E): o=np.full(len(EV),-9.); np.maximum.at(o,E[E>=0],z[E>=0]); return o
print("domande sulle conversazioni:",len(D))
print("riassunto intero, com'è     ",rango(lambda q:EV@q)); print("riassunto intero, centrato  ",rango(lambda q:(EV-em)@(q-qm)))
print("appunti, com'è              ",rango(lambda q:massimo(NV@q,NE))); print("appunti, centrati           ",rango(lambda q:massimo((NV-nm)@(q-qm),NE)))
print("frasi dell'indice, com'è    ",rango(lambda q:massimo(PV@q,PE))); print("frasi dell'indice, centrate ",rango(lambda q:massimo((PV-pm)@(q-qm),PE)))
print("il migliore dei tre, com'è  ",rango(lambda q:np.maximum.reduce([EV@q,massimo(NV@q,NE),massimo(PV@q,PE)]))); print("il migliore dei tre, centrato",rango(lambda q:np.maximum.reduce([(EV-em)@(q-qm),massimo((NV-nm)@(q-qm),NE),massimo((PV-pm)@(q-qm),PE)])))
print("somma dei tre, centrata      ",rango(lambda q:(EV-em)@(q-qm)+massimo((NV-nm)@(q-qm),NE)+massimo((PV-pm)@(q-qm),PE)))
print("somma dei tre, com'è         ",rango(lambda q:EV@q+massimo(NV@q,NE)+massimo(PV@q,PE)))
