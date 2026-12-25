# JARVIS — `main` non è il ramo di lavoro

Questo ramo è fermo al 21 novembre 2026: da qui non si modifica, non si compila e non si pubblica niente.

1. Passare al ramo di Xcode, oggi `claude/build-23` (non `claude/build-24`: è di ottobre, nonostante il numero):
   `git fetch origin claude/build-23:claude/build-23 && git checkout claude/build-23`
2. Prima di qualsiasi altra cosa leggere lì `CLAUDE.md`, con tutte le regole di Alessandro. Le skill sono in `.claude/skills`.
3. Un lavoro che ha già il suo ramo (per esempio `cervello/clone` o `friday-app`) resta sul suo. Le regole si leggono anche da lì:
   `git fetch origin claude/build-23:claude/build-23 && git show claude/build-23:CLAUDE.md`

Se quel ramo non c'è più, o non è chiaro qual è quello di Xcode, chiederlo ad Alessandro: non sceglierlo da soli.
