-- =====================================================================
-- 02_seguridad.sql — Cerrar las tablas a la API pública de Supabase
-- =====================================================================
-- Supabase publica automáticamente todo lo que está en el esquema "public"
-- por su API REST/GraphQL, usando los roles "anon" y "authenticated".
-- Este sistema NO usa esa API: la aplicación se conecta directo a
-- PostgreSQL. Si no se cierra, cualquiera con la "anon key" del proyecto
-- podría leer credenciales cifradas, facturas y datos de clientes.
--
-- Este script:
--   1. Activa Row Level Security (RLS) en todas las tablas, sin políticas:
--      para anon y authenticated equivale a "no se ve nada".
--   2. Les quita todo permiso sobre tablas, secuencias y funciones.
--   3. Hace lo mismo con las tablas que creen migraciones futuras.
--
-- La aplicación debe conectarse con el usuario "postgres" (dueño de las
-- tablas). El dueño no queda limitado por RLS, así que la aplicación sigue
-- funcionando igual.
-- =====================================================================

BEGIN;

-- 1. RLS en todas las tablas del esquema public
DO $$
DECLARE t record;
BEGIN
  FOR t IN SELECT tablename FROM pg_tables WHERE schemaname = 'public' LOOP
    EXECUTE format('ALTER TABLE public.%I ENABLE ROW LEVEL SECURITY', t.tablename);
  END LOOP;
END $$;

-- 2 y 3. Quitar permisos a los roles de la API (solo existen en Supabase)
DO $$
DECLARE r text;
BEGIN
  FOREACH r IN ARRAY ARRAY['anon', 'authenticated'] LOOP
    IF EXISTS (SELECT 1 FROM pg_roles WHERE rolname = r) THEN
      EXECUTE format('REVOKE ALL ON ALL TABLES IN SCHEMA public FROM %I', r);
      EXECUTE format('REVOKE ALL ON ALL SEQUENCES IN SCHEMA public FROM %I', r);
      EXECUTE format('REVOKE ALL ON ALL FUNCTIONS IN SCHEMA public FROM %I', r);
      EXECUTE format('ALTER DEFAULT PRIVILEGES IN SCHEMA public REVOKE ALL ON TABLES FROM %I', r);
      EXECUTE format('ALTER DEFAULT PRIVILEGES IN SCHEMA public REVOKE ALL ON SEQUENCES FROM %I', r);
      EXECUTE format('ALTER DEFAULT PRIVILEGES IN SCHEMA public REVOKE ALL ON FUNCTIONS FROM %I', r);
    END IF;
  END LOOP;
END $$;

COMMIT;

-- Comprobación: debe devolver 0 filas (ninguna tabla sin RLS)
SELECT tablename AS tabla_sin_rls
FROM pg_tables
WHERE schemaname = 'public' AND NOT rowsecurity;
