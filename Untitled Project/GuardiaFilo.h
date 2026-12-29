// Banco del tocco (29 dic 2026, sera): solo sul simulatore, mai nell'app che va su TestFlight.
#ifndef GUARDIA_FILO_H
#define GUARDIA_FILO_H
#include <stdint.h>
/// Da chiamare una volta dal filo principale.
void guardia_prepara(void);
/// Ferma il filo principale un istante e scrive dove si trova, dal punto più interno. Quanti indirizzi ha scritto.
int guardia_guarda(uintptr_t *dove, int massimo);
/// Il nome di un indirizzo: libreria`funzione.
void guardia_nome(uintptr_t a, char *b, int n);
#endif
