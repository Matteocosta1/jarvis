// Banco del tocco (29 dic 2026, sera): solo sul simulatore, mai nell'app che va su TestFlight.
// Quando l'app resta ferma, su cosa è ferma il filo principale? Un altro filo lo sospende, segue i suoi fogli di pila e lo lascia andare. Finché è
// sospeso qui non si chiede memoria e non si prende nessuna serratura: potrebbe averla lui.
#include "GuardiaFilo.h"
#include <stdio.h>
#include <string.h>
#ifdef __APPLE__
#include <mach/mach.h>
#include <pthread.h>
#include <dlfcn.h>
static thread_t principale = MACH_PORT_NULL;
void guardia_prepara(void) { principale = pthread_mach_thread_np(pthread_self()); }
static uintptr_t nudo(uintptr_t a) { return a & 0x00007fffffffffffULL; }

static int pila(thread_t filo, uintptr_t *dove, int massimo) {
    int k = 0;
#if defined(__arm64__) || defined(__aarch64__)
    if (filo == MACH_PORT_NULL || massimo < 4 || thread_suspend(filo) != KERN_SUCCESS) return 0;
    arm_thread_state64_t s;
    mach_msg_type_number_t n = ARM_THREAD_STATE64_COUNT;
    if (thread_get_state(filo, ARM_THREAD_STATE64, (thread_state_t)&s, &n) == KERN_SUCCESS) {
        uintptr_t fp = nudo((uintptr_t)arm_thread_state64_get_fp(s));
        dove[k++] = nudo((uintptr_t)arm_thread_state64_get_pc(s));
        dove[k++] = nudo((uintptr_t)arm_thread_state64_get_lr(s));
        while (fp != 0 && (fp & 7) == 0 && k < massimo) {
            uintptr_t pezzo[2] = {0, 0};
            vm_size_t letti = 0;
            if (vm_read_overwrite(mach_task_self(), (vm_address_t)fp, sizeof(pezzo), (vm_address_t)pezzo, &letti) != KERN_SUCCESS || letti != sizeof(pezzo)) break;
            uintptr_t torna = nudo(pezzo[1]), sopra = nudo(pezzo[0]);
            if (torna < 0x1000) break;
            dove[k++] = torna;
            if (sopra <= fp) break;
            fp = sopra;
        }
    }
    thread_resume(filo);
#endif
    return k;
}
int guardia_guarda(uintptr_t *dove, int massimo) { return pila(principale, dove, massimo); }

int guardia_serratura(uintptr_t dove) {
    static uintptr_t inizio = 0;
    if (inizio == 0) { void *q = dlsym(RTLD_DEFAULT, "__psynch_mutexwait"); inizio = q ? nudo((uintptr_t)q) : 1; }
    return inizio > 1 && dove >= inizio && dove < inizio + 40;
}
int guardia_altri(uintptr_t *dove, int per, int fili) {
    thread_act_array_t v = NULL;
    mach_msg_type_number_t n = 0;
    if (task_threads(mach_task_self(), &v, &n) != KERN_SUCCESS) return 0;
    thread_t io = pthread_mach_thread_np(pthread_self());
    int k = 0;
    for (mach_msg_type_number_t i = 0; i < n; i++) {
        if (v[i] != principale && v[i] != io && k < fili) {
            uintptr_t *q = dove + (size_t)k * (size_t)per;
            int m = pila(v[i], q, per - 1);
            q[m] = 0;
            if (m > 0) k++;
        }
        mach_port_deallocate(mach_task_self(), v[i]);
    }
    vm_deallocate(mach_task_self(), (vm_address_t)v, n * sizeof(thread_t));
    return k;
}

void guardia_nome(uintptr_t a, char *b, int n) {
    Dl_info i;
    memset(&i, 0, sizeof(i));
    if (dladdr((const void *)a, &i) == 0) { snprintf(b, (size_t)n, "0x%lx", (unsigned long)a); return; }
    const char *f = i.dli_fname ? strrchr(i.dli_fname, '/') : NULL;
    snprintf(b, (size_t)n, "%s`%s", f ? f + 1 : "?", i.dli_sname ? i.dli_sname : "?");
}
#else
void guardia_prepara(void) {}
int guardia_guarda(uintptr_t *dove, int massimo) { (void)dove; (void)massimo; return 0; }
int guardia_serratura(uintptr_t dove) { (void)dove; return 0; }
int guardia_altri(uintptr_t *dove, int per, int fili) { (void)dove; (void)per; (void)fili; return 0; }
void guardia_nome(uintptr_t a, char *b, int n) { snprintf(b, (size_t)n, "0x%lx", (unsigned long)a); }
#endif
