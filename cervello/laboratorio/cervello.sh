#!/bin/bash
# avvia un cervello nel laboratorio. Uso: cervello.sh <file.ts> <porta>
cd /home/claude/lab
export SUPABASE_URL=http://127.0.0.1:54321 SUPABASE_SERVICE_ROLE_KEY=$(node chiave.mjs) SUPABASE_DB_URL=postgres://postgres@127.0.0.1:55432/postgres NO_PROXY=127.0.0.1,localhost no_proxy=127.0.0.1,localhost NO_COLOR=1
export JARVIS_TOKEN=parola-lab GEMINI_API_KEY=chiave-di-jarvis-finta ANTHROPIC_API_KEY=chiave-claude-finta; for v in GITHUB_TOKEN ELEVENLABS_API_KEY ELEVENLABS_VOICE_ID ICLOUD_APP_PASSWORD ICLOUD_EMAIL JARVIS_SUPABASE_TOKEN INSTAGRAM_TOKEN CLICKSEND_API_KEY CLICKSEND_USERNAME DISCOGS_TOKEN BRAVE_API_KEY SERPER_API_KEY LANGFUSE_SECRET_KEY LANGFUSE_PUBLIC_KEY EMERGENZA_WHATSAPP GESTIONALE_BEA_KEY WEATHERKIT_P8; do export $v=finta-$v; done; export GESTIONALE_BEA_URL=https://finto.invalid
export VOCE_TONI=on ELEVENLABS_MODELLO=eleven_v4_turbo   # come sul server (26 dic): senza, alle istruzioni manca la sezione TONI DELLA VOCE
export DENO_SERVE_ADDRESS=tcp:127.0.0.1:$2
exec ./deno/node_modules/.bin/deno run --no-check --no-lock --allow-all --import-map=mappa.json "$1"
