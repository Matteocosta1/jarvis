// La finta di Deno e dei pacchetti: quanto basta per far leggere i tipi delle funzioni a tsc, senza rete.
declare const Deno: { env: { get(nome: string): string | undefined }; serve(f: (req: Request) => Response | Promise<Response>): void; [k: string]: any };
declare const EdgeRuntime: any;
declare module "npm:*"; declare module "jsr:*"; declare module "https:*"; declare module "node:*";
