# SmartForm · Panel de soporte (Fase N.3)

Panel web para revisar los reportes de fallas enviados desde la app y marcarlos como **listos**.
Vue 3 + Vite + TypeScript + supabase-js. Sin backend propio: los datos están en Supabase y
la seguridad la ponen las políticas RLS de `supabase/fase_n_tickets.sql`.

## Requisitos
- Node 22 (`node -v` ≥ 22.12)
- Haber ejecutado `supabase/fase_n_tickets.sql` y tener al menos un administrador.

## Desarrollo local
```bash
cd panel-web
npm install
cp .env.example .env      # en Windows: copy .env.example .env
# edita .env con la URL y la clave pública de Supabase (las mismas que la app)
npm run dev               # abre http://localhost:5173
```

Comprobación completa (tipos + build de producción): `npm run build`.

## Variables de entorno
| Variable | Dónde se obtiene |
|---|---|
| `VITE_SUPABASE_URL` | Supabase › Project Settings › API › Project URL |
| `VITE_SUPABASE_PUBLISHABLE_KEY` | Supabase › Project Settings › API Keys › clave *publishable* (o la *anon* antigua) |

> ⚠️ Nunca uses la clave `service_role` / `secret`: quedaría expuesta en el navegador.
> Las variables `VITE_*` se incrustan al **construir**: si las cambias en Railway, vuelve a desplegar.

## Despliegue en Railway
Railpack detecta `vite.config.ts`, ejecuta `npm run build` y sirve `dist/` con Caddy.
No hay script `start` a propósito (si lo hubiera, Railpack dejaría de servirlo como sitio estático).

1. New Project › Deploy from GitHub repo › el repositorio del proyecto.
2. En el servicio: Settings › Source › **Root Directory** = `/panel-web`.
3. Variables › agrega `VITE_SUPABASE_URL` y `VITE_SUPABASE_PUBLISHABLE_KEY`.
4. Settings › Networking › **Generate Domain**.
5. (Opcional) Settings › Watch Paths = `/panel-web/**` para que solo se redespliegue cuando cambie el panel.

## Administradores
Ver el final de `supabase/fase_n_tickets.sql`:
1. Supabase › Authentication › Users › Add user (marcar *Auto Confirm User*).
2. SQL Editor: `insert into public.administradores (user_id, nombre) select id, 'Nombre' from auth.users where email = '...';`

## Atajos
- `↑` / `↓` (o `j` / `k`): moverse por la lista.
- `Ctrl` + `Enter` en la nota: marcar como listo.
