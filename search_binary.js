const fs = require('fs');
const path = String.raw`D:\softwares\envs\nodejs\node_modules\@openai\codex\node_modules\@openai\codex-win32-x64\vendor\x86_64-pc-windows-msvc\codex\codex.exe`;

const buf = fs.readFileSync(path);
const text = buf.toString('latin1');

// Search for strings containing "invalid" near "token"
const re = /[\x20-\x7e]{5,80}invalid[\x20-\x7e]{0,10}[Tt]oken[\x20-\x7e]{0,200}/g;
let m;
while ((m = re.exec(text)) !== null) {
  console.log(m[0].substring(0, 300));
  console.log('---');
}

// Also search for IdTokenInfo and auth-related structs  
const re2 = /[\x20-\x7e]{0,50}IdToken[\x20-\x7e]{0,200}/g;
while ((m = re2.exec(text)) !== null) {
  console.log(m[0].substring(0, 300));
  console.log('---');
}

// Search for id_token related deserialization
const re3 = /[\x20-\x7e]{0,50}id_token[\x20-\x7e]{0,200}/g;
while ((m = re3.exec(text)) !== null) {
  console.log(m[0].substring(0, 300));
  console.log('---');
}
