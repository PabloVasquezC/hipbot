-- Lo mínimo de Supabase para probar las reglas en un Postgres cualquiera.
-- Los roles son de todo el servidor y quedan de una vez para otra.
select format('create role %I nologin', r) from unnest('{anon,authenticated}'::text[]) r
where not exists (select from pg_roles where rolname = r) \gexec
create schema auth;
create table auth.users (id uuid primary key default gen_random_uuid());
create function auth.uid() returns uuid language sql stable as $$
  select (nullif(current_setting('request.jwt.claims', true), '')::jsonb ->> 'sub')::uuid
$$;
grant usage on schema auth, public to anon, authenticated;
-- Como Supabase: todo lo nuevo queda abierto si nadie lo cierra.
alter default privileges in schema public grant all on tables to anon, authenticated;
alter default privileges in schema public grant execute on functions to anon, authenticated;
