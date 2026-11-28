// Regenerates "RAZN NFC/Utility/Phone/PhoneMetadata.json" from libphonenumber-js.
// Usage: npm i libphonenumber-js && node scripts/generate-phone-metadata.js > "RAZN NFC/Utility/Phone/PhoneMetadata.json"
const m = require("libphonenumber-js/metadata.min.json");
const ex = require("libphonenumber-js/examples.mobile.json");
const pkg = require("libphonenumber-js/package.json");
const out = [];
const mainFor = {};
for (const [code, isos] of Object.entries(m.country_calling_codes)) mainFor[code] = isos[0];
for (const [iso, c] of Object.entries(m.countries)) {
  if (iso === "001") continue;
  const code = c[0];
  const main = m.countries[mainFor[code]];
  const rawFormats = c[4] || main[4] || [];
  const formats = rawFormats.map(f => {
    const o = { p: f[0], f: f[1] };
    if (f[2] && f[2].length) o.l = f[2];
    return o;
  });
  const e = { iso, code, main: mainFor[code] === iso, pattern: c[2], lengths: c[3] };
  if (c[5]) e.np = c[5];
  if (c[7]) e.npp = c[7];
  if (c[8]) e.npt = c[8];
  if (c[10]) e.ld = c[10];
  if (ex[iso]) e.ex = ex[iso];
  e.formats = formats;
  out.push(e);
}
out.sort((a, b) => a.iso.localeCompare(b.iso));
process.stdout.write(JSON.stringify({ source: `libphonenumber-js ${pkg.version} (Google libphonenumber metadata, Apache-2.0)`, countries: out }));
