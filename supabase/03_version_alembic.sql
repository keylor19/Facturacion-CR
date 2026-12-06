-- =====================================================================
-- 03_version_alembic.sql — Marcar la base como migrada hasta la 0023
-- =====================================================================
-- El esquema de 01_esquema.sql ya incluye todas las migraciones.
-- Con esta fila, cuando la API arranque y ejecute "alembic upgrade head",
-- Alembic sabrá que no tiene nada que aplicar. Sin ella intentaría crear
-- las tablas de nuevo desde la migración 0001 y fallaría.
--
-- Si después del corte se agregan migraciones nuevas (0024 en adelante),
-- Alembic las aplicará normalmente sobre Supabase.
-- =====================================================================

INSERT INTO public.alembic_version (version_num) VALUES ('0023')
ON CONFLICT (version_num) DO NOTHING;

SELECT version_num AS version_alembic FROM public.alembic_version;
