// Genera public/config.js con las variables de entorno de Vercel.
// La clave "anon" de Supabase es pública por diseño: la seguridad la dan las políticas RLS.
const fs = require('fs');
const url = process.env.SUPABASE_URL || '';
const key = process.env.SUPABASE_ANON_KEY || '';
const titulo = process.env.PORTAL_TITULO || 'Portal de estudio';
if (!url || !key) console.warn('Aviso: faltan SUPABASE_URL o SUPABASE_ANON_KEY; el portal mostrará un mensaje de configuración.');
const cfg = { supabaseUrl: url, supabaseAnonKey: key, titulo };
fs.writeFileSync('public/config.js', 'window.PORTAL_CONFIG = ' + JSON.stringify(cfg).replace(/</g, '\\u003c') + ';\n');
console.log('public/config.js generado');
