// la porta del laboratorio: come l'indirizzo di Supabase (/rest/v1/…), ma tutto in locale
import http from "node:http";
http.createServer((q, s) => {
  const m = q.url.match(/^\/rest\/v1(\/.*)$/);
  if (!m) { s.writeHead(404, { "content-type": "application/json" }); s.end("{}"); return; }
  const p = http.request({ host: "127.0.0.1", port: 54322, path: m[1], method: q.method, headers: { ...q.headers, host: "127.0.0.1:54322" } }, (r) => { s.writeHead(r.statusCode, r.headers); r.pipe(s); });
  p.on("error", (e) => { s.writeHead(502); s.end(JSON.stringify({ message: e.message })); });
  q.pipe(p);
}).listen(54321, "127.0.0.1");
