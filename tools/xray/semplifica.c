/* Semplificazione di una mesh per collasso degli spigoli con le quadriche (Garland-Heckbert), passate a soglia crescente.
   Uso: semplifica <ingresso.bin> <uscita.bin> <triangoli_obiettivo>
   Formato (little endian): uint32 nv, uint32 nt, float32 pos[nv*3], uint32 idx[nt*3]. In uscita lo stesso, compattato. */
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <math.h>
#include <stdint.h>

typedef struct { double m[10]; } Q;
typedef struct { double p[3]; Q q; int ts, tc, bordo; } V;
typedef struct { int v[3]; double e[4]; int morto, sporco; double n[3]; } T;
typedef struct { int t, k; } R;

static V *vv; static T *tt; static R *rr; static int nv, nt, nr, cap_r;

static Q qpiano(double a, double b, double c, double d) {
  Q q = {{a*a, a*b, a*c, a*d, b*b, b*c, b*d, c*c, c*d, d*d}}; return q; }
static void qsom(Q *a, const Q *b) { for (int i = 0; i < 10; i++) a->m[i] += b->m[i]; }
static double det3(const double *m, int a11,int a12,int a13,int a21,int a22,int a23,int a31,int a32,int a33) {
  return m[a11]*m[a22]*m[a33] + m[a13]*m[a21]*m[a32] + m[a12]*m[a23]*m[a31]
       - m[a13]*m[a22]*m[a31] - m[a11]*m[a23]*m[a32] - m[a12]*m[a21]*m[a33]; }
static double verr(const Q *q, double x, double y, double z) {
  const double *m = q->m;
  return m[0]*x*x + 2*m[1]*x*y + 2*m[2]*x*z + 2*m[3]*x + m[4]*y*y + 2*m[5]*y*z + 2*m[6]*y + m[7]*z*z + 2*m[8]*z + m[9]; }
static void sub(const double *a, const double *b, double *r) { for (int i = 0; i < 3; i++) r[i] = a[i] - b[i]; }
static void cross(const double *a, const double *b, double *r) { r[0]=a[1]*b[2]-a[2]*b[1]; r[1]=a[2]*b[0]-a[0]*b[2]; r[2]=a[0]*b[1]-a[1]*b[0]; }
static double dot(const double *a, const double *b) { return a[0]*b[0]+a[1]*b[1]+a[2]*b[2]; }
static void norm(double *a) { double l = sqrt(dot(a,a)); if (l > 0) { a[0]/=l; a[1]/=l; a[2]/=l; } }

static double errore(int a, int b, double *pr) {
  Q q = vv[a].q; qsom(&q, &vv[b].q); const double *m = q.m;
  int bordo = vv[a].bordo & vv[b].bordo; double e = 0;
  double d = det3(m, 0,1,2, 1,4,5, 2,5,7);
  if (d != 0 && !bordo) {
    pr[0] = -1/d * det3(m, 1,2,3, 4,5,6, 5,7,8);
    pr[1] =  1/d * det3(m, 0,2,3, 1,5,6, 2,7,8);
    pr[2] = -1/d * det3(m, 0,1,3, 1,4,6, 2,5,8);
    e = verr(&q, pr[0], pr[1], pr[2]);
  } else {
    double *p1 = vv[a].p, *p2 = vv[b].p, p3[3] = {(p1[0]+p2[0])/2, (p1[1]+p2[1])/2, (p1[2]+p2[2])/2};
    double e1 = verr(&q, p1[0],p1[1],p1[2]), e2 = verr(&q, p2[0],p2[1],p2[2]), e3 = verr(&q, p3[0],p3[1],p3[2]);
    e = fmin(e1, fmin(e2, e3));
    const double *s = e1 == e ? p1 : e2 == e ? p2 : p3; memcpy(pr, s, sizeof(double)*3);
  }
  return e;
}

/* il collasso girerebbe un triangolo attorno a i0 (che va in p, l'altro capo è i1)? */
static int gira(const double *p, int i0, int i1, char *tolto) {
  for (int k = 0; k < vv[i0].tc; k++) {
    R r = rr[vv[i0].ts + k]; T *t = &tt[r.t]; if (t->morto) continue;
    int s = r.k, a = t->v[(s+1)%3], b = t->v[(s+2)%3];
    if (a == i1 || b == i1) { tolto[k] = 1; continue; }
    double d1[3], d2[3], n[3]; sub(vv[a].p, p, d1); norm(d1); sub(vv[b].p, p, d2); norm(d2);
    if (fabs(dot(d1, d2)) > 0.999) return 1;
    tolto[k] = 0; cross(d1, d2, n); norm(n);
    if (dot(n, t->n) < 0.2) return 1;
  }
  return 0;
}

static void aggiorna_tri(int i0, const V *v, char *tolto, int *morti) {
  for (int k = 0; k < v->tc; k++) {
    R r = rr[v->ts + k]; T *t = &tt[r.t]; if (t->morto) continue;
    if (tolto[k]) { t->morto = 1; (*morti)++; continue; }
    t->v[r.k] = i0; t->sporco = 1; double p[3];
    t->e[0] = errore(t->v[0], t->v[1], p); t->e[1] = errore(t->v[1], t->v[2], p); t->e[2] = errore(t->v[2], t->v[0], p);
    t->e[3] = fmin(t->e[0], fmin(t->e[1], t->e[2]));
    if (nr >= cap_r) { cap_r *= 2; rr = realloc(rr, sizeof(R) * cap_r); }
    rr[nr++] = r;
  }
}

static void ricostruisci(int iter) {
  if (iter > 0) { int d = 0; for (int i = 0; i < nt; i++) if (!tt[i].morto) tt[d++] = tt[i]; nt = d; }
  for (int i = 0; i < nv; i++) { vv[i].ts = 0; vv[i].tc = 0; }
  for (int i = 0; i < nt; i++) for (int j = 0; j < 3; j++) vv[tt[i].v[j]].tc++;
  int ts = 0; for (int i = 0; i < nv; i++) { vv[i].ts = ts; ts += vv[i].tc; vv[i].tc = 0; }
  nr = nt * 3; if (cap_r < nr) { cap_r = nr * 2; rr = realloc(rr, sizeof(R) * cap_r); }
  for (int i = 0; i < nt; i++) for (int j = 0; j < 3; j++) { V *v = &vv[tt[i].v[j]]; rr[v->ts + v->tc].t = i; rr[v->ts + v->tc].k = j; v->tc++; }
  if (iter == 0) {
    int *conta = calloc(nv, sizeof(int)), *ids = calloc(nv, sizeof(int));
    for (int i = 0; i < nv; i++) vv[i].bordo = 0;
    for (int i = 0; i < nv; i++) {
      int n = 0;
      for (int k = 0; k < vv[i].tc; k++) { T *t = &tt[rr[vv[i].ts + k].t];
        for (int j = 0; j < 3; j++) { int id = t->v[j], f = 0; for (; f < n; f++) if (ids[f] == id) { conta[f]++; break; }
          if (f == n) { ids[n] = id; conta[n] = 1; n++; } } }
      for (int f = 0; f < n; f++) if (conta[f] == 1) vv[ids[f]].bordo = 1;
    }
    free(conta); free(ids);
    for (int i = 0; i < nv; i++) memset(&vv[i].q, 0, sizeof(Q));
    for (int i = 0; i < nt; i++) { T *t = &tt[i]; double a[3], b[3], n[3];
      sub(vv[t->v[1]].p, vv[t->v[0]].p, a); sub(vv[t->v[2]].p, vv[t->v[0]].p, b); cross(a, b, n); norm(n);
      memcpy(t->n, n, sizeof n); Q q = qpiano(n[0], n[1], n[2], -dot(n, vv[t->v[0]].p));
      for (int j = 0; j < 3; j++) qsom(&vv[t->v[j]].q, &q); }
    for (int i = 0; i < nt; i++) { T *t = &tt[i]; double p[3];
      for (int j = 0; j < 3; j++) t->e[j] = errore(t->v[j], t->v[(j+1)%3], p);
      t->e[3] = fmin(t->e[0], fmin(t->e[1], t->e[2])); }
  }
}

int main(int argc, char **argv) {
  if (argc < 4) { fprintf(stderr, "uso: semplifica in out triangoli\n"); return 1; }
  FILE *f = fopen(argv[1], "rb"); uint32_t h[2]; if (fread(h, 4, 2, f) != 2) return 1; nv = h[0]; nt = h[1];
  float *fp = malloc(sizeof(float) * nv * 3); uint32_t *fi = malloc(4 * nt * 3);
  if (fread(fp, 4, nv * 3, f) != (size_t)nv * 3 || fread(fi, 4, nt * 3, f) != (size_t)nt * 3) return 1; fclose(f);
  int obiettivo = atoi(argv[3]);
  vv = calloc(nv, sizeof(V)); tt = calloc(nt, sizeof(T)); cap_r = nt * 6; rr = malloc(sizeof(R) * cap_r);
  for (int i = 0; i < nv; i++) for (int j = 0; j < 3; j++) vv[i].p[j] = fp[i*3+j];
  for (int i = 0; i < nt; i++) for (int j = 0; j < 3; j++) tt[i].v[j] = fi[i*3+j];
  int morti = 0, iniziali = nt; char *t0 = malloc(4096 * 64), *t1 = malloc(4096 * 64);
  for (int iter = 0; iter < 120; iter++) {
    if (iniziali - morti <= obiettivo) break;
    if (iter % 5 == 0) ricostruisci(iter);
    for (int i = 0; i < nt; i++) tt[i].sporco = 0;
    double soglia = 1e-9 * pow(iter + 3, 7.0) * 1e-6;     /* le coordinate sono in metri: le soglie scalano di (1e-3)^2 */
    for (int i = 0; i < nt; i++) {
      T *t = &tt[i]; if (t->e[3] > soglia || t->morto || t->sporco) continue;
      for (int j = 0; j < 3; j++) {
        if (t->e[j] >= soglia) continue;
        int i0 = t->v[j], i1 = t->v[(j+1)%3];
        if (vv[i0].bordo != vv[i1].bordo) continue;
        if (vv[i0].tc > 4096 * 64 || vv[i1].tc > 4096 * 64) continue;
        double p[3]; errore(i0, i1, p);
        if (gira(p, i0, i1, t0) || gira(p, i1, i0, t1)) continue;
        memcpy(vv[i0].p, p, sizeof p); qsom(&vv[i0].q, &vv[i1].q);
        int inizio = nr;
        aggiorna_tri(i0, &vv[i0], t0, &morti); aggiorna_tri(i0, &vv[i1], t1, &morti);
        int quanti = nr - inizio;
        if (quanti <= vv[i0].tc) { if (quanti) memmove(&rr[vv[i0].ts], &rr[inizio], sizeof(R) * quanti); }
        else vv[i0].ts = inizio;
        vv[i0].tc = quanti;
        break;
      }
      if (iniziali - morti <= obiettivo) break;
    }
  }
  /* compatta */
  int d = 0; for (int i = 0; i < nt; i++) if (!tt[i].morto) tt[d++] = tt[i]; nt = d;
  int *nuovo = malloc(sizeof(int) * nv); for (int i = 0; i < nv; i++) nuovo[i] = -1;
  int k = 0; for (int i = 0; i < nt; i++) for (int j = 0; j < 3; j++) { int v = tt[i].v[j]; if (nuovo[v] < 0) nuovo[v] = k++; }
  FILE *o = fopen(argv[2], "wb"); uint32_t ho[2] = {(uint32_t)k, (uint32_t)nt}; fwrite(ho, 4, 2, o);
  float *op = malloc(sizeof(float) * k * 3);
  for (int i = 0; i < nv; i++) if (nuovo[i] >= 0) for (int j = 0; j < 3; j++) op[nuovo[i]*3+j] = (float)vv[i].p[j];
  fwrite(op, 4, k * 3, o);
  for (int i = 0; i < nt; i++) for (int j = 0; j < 3; j++) { uint32_t x = nuovo[tt[i].v[j]]; fwrite(&x, 4, 1, o); }
  fclose(o);
  fprintf(stderr, "%d→%d triangoli, %d vertici\n", iniziali, nt, k);
  return 0;
}
