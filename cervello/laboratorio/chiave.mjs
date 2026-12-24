import { createHmac } from "node:crypto";
const b = (o) => Buffer.from(typeof o === "string" ? o : JSON.stringify(o)).toString("base64url");
const t = `${b({ alg: "HS256", typ: "JWT" })}.${b({ role: "service_role", iss: "lab", exp: 4102444800 })}`;
console.log(`${t}.${createHmac("sha256", "laboratorio-del-cervello-digitale-segreto-solo-locale").update(t).digest("base64url")}`);
