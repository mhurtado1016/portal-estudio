# Portal de estudio: despliegue en Vercel con Supabase

Es un sitio estático (HTML, JSON e imágenes) que se publica en Vercel. Supabase se encarga del inicio de sesión con correo y contraseña y de la base de datos PostgreSQL, que guarda el avance de cada persona.

```
portal-estudio/
├── public/                 ← lo que Vercel publica
│   ├── index.html          ← el portal
│   ├── curso.json          ← curso incluido (Microservicios con .NET 10)
│   └── diagramas/          ← imágenes que usa el curso
├── supabase/esquema.sql    ← tablas y reglas de seguridad
├── generar-config.js       ← crea public/config.js a partir de las variables de entorno
├── vercel.json             ← configuración del despliegue
└── package.json
```

## 1. Crear el proyecto en Supabase (unos 5 minutos)

1. Entre en <https://supabase.com>, cree una cuenta y luego un proyecto (**New project**). Elija la región más cercana; para Colombia suele ser *East US*.
2. Vaya a **SQL Editor → New query**, pegue el contenido de `supabase/esquema.sql` y pulse **Run**.
3. Vaya a **Project Settings → API** y copie dos valores:
   - **Project URL**, por ejemplo `https://abcd1234.supabase.co`
   - La clave **anon public**. Es pública por diseño; lo que protege los datos son las reglas RLS del script.
   - **No use** la clave `service_role` en el portal.
4. Vaya a **Authentication → Sign In / Providers → Email** y revise dos opciones:
   - **Confirm email**: si está activada, cada persona debe confirmar su correo antes de entrar. Se recomienda dejarla activada.
   - **Minimum password length**: póngala en 8.

## 2. Subir el código a GitHub

```powershell
cd portal-estudio
git init
git add .
git commit -m "Portal de estudio"
git branch -M main
git remote add origin https://github.com/SU-USUARIO/portal-estudio.git
git push -u origin main
```

## 3. Desplegar en Vercel

1. En <https://vercel.com>, elija **Add New → Project** e importe el repositorio.
2. En **Framework Preset**, elija **Other**. El archivo `vercel.json` ya define el comando de build y la carpeta `public`.
3. En **Environment Variables**, agregue:

   | Nombre | Valor |
   |---|---|
   | `SUPABASE_URL` | El Project URL de Supabase |
   | `SUPABASE_ANON_KEY` | La clave anon public |
   | `PORTAL_TITULO` | (opcional) Texto de la pantalla de inicio de sesión |

4. Pulse **Deploy**. Vercel le dará una dirección del tipo `https://portal-estudio.vercel.app`.

Si prefiere la línea de comandos, use `npm i -g vercel`, luego `vercel`, después `vercel env add SUPABASE_URL` y `vercel env add SUPABASE_ANON_KEY`, y por último `vercel --prod`.

## 4. Conectar la dirección de Vercel con Supabase

En Supabase, vaya a **Authentication → URL Configuration**:

- **Site URL**: `https://portal-estudio.vercel.app`, es decir, su dirección de Vercel.
- **Redirect URLs**: agregue `https://portal-estudio.vercel.app/**`. Si va a probar en local, agregue también `http://localhost:3000/**`.

Sin esta configuración, los enlaces de confirmación de cuenta y de recuperación de contraseña llevan a una dirección equivocada.

## 5. Convertirse en administrador

1. Abra el portal y cree su cuenta con **Crear una cuenta**.
2. En Supabase, en **SQL Editor**, ejecute:

   ```sql
   update public.perfiles set rol = 'admin' where email = 'su-correo@empresa.com';
   ```

3. Recargue el portal. Aparecerá el menú **Seguimiento**, que muestra:
   - el avance de cada participante y el detalle por módulo;
   - la opción de cargar otro curso en JSON.

## Quién ve qué

| | Participante | Administrador |
|---|---|---|
| Leer el curso y presentar evaluaciones | Sí | Sí |
| Ver y guardar su propio avance | Sí | Sí |
| Ver el avance de los demás | No | Sí |
| Cargar o restablecer el curso | No | Sí |
| Cambiar roles | No | Solo desde Supabase |

Estas reglas se aplican en la base de datos mediante RLS, no solo en la página. Un participante no puede leer el avance de otra persona aunque modifique el código del navegador.

## Cambiar de curso

Hay dos formas:

- **Desde el portal:** en **Seguimiento → Cargar un curso desde un archivo JSON**. El portal valida el archivo y lo publica para todos. El curso queda guardado en la tabla `config`.
- **En el repositorio:** reemplace `public/curso.json` y haga `git push`. Vercel vuelve a desplegar solo.

El avance se guarda por `curso.id`, así que cambiar de curso no borra el avance del anterior.

Las imágenes del curso deben estar en `public/` (y se referencian con una ruta relativa, como `diagramas/m01.png`) o ser direcciones `https://`.

## Probar en local

```powershell
$env:SUPABASE_URL="https://abcd1234.supabase.co"
$env:SUPABASE_ANON_KEY="su-clave-anon"
npm run dev
```

Abra la dirección que muestra la consola (normalmente `http://localhost:3000`).

## Notas

- **Plan gratuito de Supabase:** si el proyecto pasa una semana sin actividad, se pausa. Se reactiva desde el panel de Supabase.
- **Correos de confirmación y recuperación:** el servidor de correo incluido en Supabase solo envía unos pocos correos por hora. Para un grupo grande, configure su propio SMTP en **Authentication → Emails → SMTP Settings**, por ejemplo con Microsoft 365, SendGrid o Resend.
- **Exportar el avance:** en **Table Editor → progreso → Export to CSV**, o con una consulta SQL sobre la columna `datos`.
