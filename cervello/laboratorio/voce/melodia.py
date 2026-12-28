# il tono della voce dal telefono: port in Python della misura che l'app fa già (YIN a 12 kHz, 20 ms) più i due numeri nuovi, altezza ed escursione contro il suo solito.
# Voci sintetiche con altezza nota (non è la sua voce vera): serve a provare che la misura e le regole reggono, non a tarare le soglie
import numpy as np, statistics as st, sys
R=np.random.default_rng(int(sys.argv[1]) if len(sys.argv)>1 else 28)
def voce(sec=4,f0=110,alto=0,vivo=1.0,rumore=18,hz=48000):
    n=int(sec*hz); t=np.arange(n)/hz; k=int(sec/0.35)+2; nodi=np.interp(t,np.linspace(0,sec,k),R.normal(0,1.6,k)*vivo)
    st_=alto+nodi-1.5*vivo*t/sec; f=f0*2**(st_/12); fase=np.cumsum(f)/hz
    s=np.zeros(n)
    for h in range(1,22):
        fh=f*h; a=1/h*(1+3*np.exp(-((fh-550)/160)**2)+2*np.exp(-((fh-1500)/250)**2)); s+=a*np.sin(2*np.pi*h*fase)
    sillaba=np.clip(np.sin(2*np.pi*4.5*t+R.uniform(0,6))*1.6+.6,0,1); s*=sillaba; s/=np.sqrt(np.mean(s**2)); return s+R.normal(0,10**(-rumore/20),n), sillaba, st_
def misure(x,sill,hz=48000):
    passo=round(hz/12000); a=1-np.exp(-2*np.pi*1000/hz)
    from scipy.signal import lfilter
    y=lfilter([a],[1,-(1-a)],x); y=y[:len(y)//passo*passo].reshape(-1,passo).mean(1); h=hz/passo; W=384; tmin,tmax=int(h/430),min(319,int(h/60)); salto=int(h*.02); out=[]
    for i in range(0,len(y)-W-tmax,salto):
        if sill[min(len(sill)-1,(i+W//2)*passo)]<.25: continue
        w=y[i:i+W]; S=np.lib.stride_tricks.sliding_window_view(y[i:i+W+tmax],W)[1:tmax+1]; d=((S-w)**2).sum(1); c=d*np.arange(1,tmax+1)/np.maximum(np.cumsum(d),1e-12)
        q=np.nonzero(c[tmin-1:]<.15)[0]
        if not len(q): continue
        k=q[0]+tmin-1
        while k+1<tmax and c[k+1]<c[k]: k+=1
        tau=k+1.0
        if 0<k<tmax-1:
            den=c[k-1]+c[k+1]-2*c[k]
            if abs(den)>1e-9: tau+=.5*(c[k-1]-c[k+1])/den
        f0=h/tau
        if 60<=f0<=430: out.append(12*np.log2(f0/100))
    return out
def melodia(m):
    if len(m)<25: return None
    c=st.median(m); b=sorted(x for x in m if abs(x-c)<=7)
    return (st.median(b),b[int((len(b)-1)*.9)]-b[int((len(b)-1)*.1)]) if len(b)>=25 else None
class Solito:   # il suo solito: media mobile e scarto, come fa già ComeParla per la velocità
    def __init__(s): s.a=s.e=s.sa=s.se=0.; s.n=0
    def note(s,m):
        if s.n<12: return ""
        da,re_=m[0]-s.a,m[1]/max(.5,s.e); so=max(.8,s.sa)
        # due segni insieme (altezza ed escursione dalla stessa parte) bastano più bassi; uno da solo deve essere netto
        if da<-max(1.4,1.7*so) and re_<.68: return "tono più basso e piatto del solito"
        if da>max(1.9,2.3*so) and re_>1.33: return "tono più alto e voce più viva del solito"
        return "voce piatta" if re_<.42 else "voce più viva del solito" if re_>2 else "tono più alto del solito" if da>max(3,3.4*so) else ""
    def impara(s,m):
        p=1/(s.n+1) if s.n<12 else .08; s.sa+=(abs(m[0]-s.a)*(1 if s.n else 0)-s.sa)*p; s.a+=(m[0]-s.a)*p; s.e+=(m[1]-s.e)*p; s.n+=1
if __name__=="__main__":
    err=[]
    for _ in range(30):
        x,s,v=voce(alto=R.uniform(-3,4),vivo=R.uniform(.4,1.6),rumore=R.choice([25,18,12])); m=melodia(misure(x,s)); vere=v[s>=.25]
        if m: err.append((m[0]-12*np.log2(1.1)-np.median(vere),m[1]-(np.percentile(vere,90)-np.percentile(vere,10))))
    print("misura contro il vero, 30 voci: altezza errore medio %.2f semitoni, escursione %.2f"%(np.mean([abs(a) for a,_ in err]),np.mean([abs(b) for _,b in err])),"| misurate",len(err),"su 30")
    # il solito: frasi normali che variano da sole (±1 semitono, ±15 % di escursione); poi 60 normali, 40 basse e piatte, 40 alte e vive
    S=Solito(); normale=lambda: dict(alto=R.normal(0,1),vivo=max(.5,R.normal(1,.15)),rumore=R.choice([25,18,12]))
    def una(**k): x,s,_=voce(sec=R.uniform(2,5),**k); return melodia(misure(x,s))
    for _ in range(40):
        m=una(**normale()); S.impara(m) if m else None
    c={}
    for nome,n,k in (("normali",300,None),("basse e piatte",80,dict(alto=-2.6,vivo=.45)),("alte e vive",80,dict(alto=3.2,vivo=1.5))):
        o=[]
        for _ in range(n):
            q=normale(); q=q if k is None else {**q,"alto":q["alto"]*.6+k["alto"],"vivo":k["vivo"]}; m=una(**q); o.append(S.note(m) if m else "non misurata")
        c[nome]={x:o.count(x) for x in sorted(set(o),key=o.count,reverse=True)}
    for k,v in c.items(): print(k,v)
