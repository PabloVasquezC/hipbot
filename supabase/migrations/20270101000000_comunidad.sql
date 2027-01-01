-- La comunidad: quién publica, qué publica, y cómo se modera.
--
-- Leer no pide cuenta. Publicar, reportar y bloquear sí. La app entra con la
-- clave pública, así que todo lo que protege a la gente está aquí, no en la app.

create schema privado;
revoke all on schema privado from public;

-- Tablas --------------------------------------------------------------------

create table public.mcs (
  id uuid primary key references auth.users on delete cascade,
  nombre text not null check (char_length(nombre) between 1 and 20),
  acepto_normas timestamptz not null default now(),
  -- Lo marca quien modera: no publica más y sus rimas dejan de verse.
  suspendido boolean not null default false
);

create table public.rimas (
  id bigint generated always as identity primary key,
  autor uuid not null default auth.uid() references public.mcs on delete cascade,
  texto text not null check (char_length(texto) between 3 and 1000),
  del_bot boolean not null default false,
  creada timestamptz not null default now(),
  -- Con tres reportes se oculta sola hasta que alguien la revise.
  oculta boolean not null default false,
  -- Lo marca quien modera cuando está bien: más reportes ya no la ocultan.
  revisada boolean not null default false
);
create index on public.rimas (autor, creada);

create table public.reportes (
  rima bigint not null references public.rimas on delete cascade,
  mc uuid not null default auth.uid() references public.mcs on delete cascade,
  motivo text not null check (motivo in
    ('odio', 'acoso', 'sexual', 'datos', 'spam', 'otro')),
  creado timestamptz not null default now(),
  primary key (rima, mc)
);

create table public.bloqueos (
  mc uuid not null default auth.uid() references public.mcs on delete cascade,
  bloqueado uuid not null references public.mcs on delete cascade,
  primary key (mc, bloqueado),
  check (mc <> bloqueado)
);

-- Lo que no se puede publicar, ya sin tildes y en minúsculas. Se busca como
-- palabra completa. Son insultos contra grupos de personas, no groserías: el
-- rap lleva groserías.
create table privado.vetadas (palabra text primary key);
insert into privado.vetadas values
  ('maricon'), ('maricones'), ('marica'), ('maricas'), ('sudaca'), ('sudacas'),
  ('machupichu de mierda'), ('negro de mierda'), ('negra de mierda'),
  ('indio de mierda'), ('india de mierda'), ('judio de mierda'),
  ('moro de mierda'), ('mongolico'), ('mongolica'), ('mogolico'),
  ('mogolica'), ('travelo'), ('travelos'), ('heil hitler');

-- Reglas --------------------------------------------------------------------

create function privado.llano(t text) returns text
language sql immutable set search_path = '' as $$
  select translate(lower(t), 'áéíóúüàèìòù', 'aeiouuaeiou')
$$;

create function privado.vetado(t text) returns boolean
language sql stable security definer set search_path = '' as $$
  select exists (
    select from privado.vetadas
    where privado.llano(t) ~ ('\m' || palabra || '\M')
  )
$$;

create function privado.revisar_mc() returns trigger
language plpgsql security definer set search_path = '' as $$
begin
  new.nombre := btrim(new.nombre);
  if privado.vetado(new.nombre) then
    raise exception 'vetada';
  end if;
  return new;
end $$;
create trigger revisar before insert or update of nombre on public.mcs
  for each row execute function privado.revisar_mc();

create function privado.revisar_rima() returns trigger
language plpgsql security definer set search_path = '' as $$
begin
  -- Una por una por MC, para que dos a la vez no burlen el límite.
  perform from public.mcs where id = new.autor and not suspendido for update;
  if not found then
    raise exception 'suspendido';
  end if;
  new.texto := btrim(new.texto, E' \t\r\n');
  if array_length(string_to_array(new.texto, E'\n'), 1) > 16 then
    raise exception 'larga';
  end if;
  if new.texto ~* '(https?:|www\.|\.com\M|@\w|\d([ .-]?\d){6})' then
    raise exception 'enlace';
  end if;
  if privado.vetado(new.texto) then
    raise exception 'vetada';
  end if;
  if exists (
    select from public.rimas where autor = new.autor and texto = new.texto
  ) then
    raise exception 'repetida';
  end if;
  if (
    select count(*) from public.rimas
    where autor = new.autor and creada > now() - interval '1 hour'
  ) >= 10 then
    raise exception 'limite';
  end if;
  return new;
end $$;
create trigger revisar before insert on public.rimas
  for each row execute function privado.revisar_rima();

create function privado.contar_reporte() returns trigger
language plpgsql security definer set search_path = '' as $$
begin
  -- Un reporte a la vez por rima, para no perder la cuenta.
  perform from public.rimas where id = new.rima for update;
  update public.rimas set oculta = true
  where id = new.rima and not revisada
    and (select count(*) from public.reportes where rima = new.rima) >= 3;
  return null;
end $$;
create trigger contar after insert on public.reportes
  for each row execute function privado.contar_reporte();

-- Si quien mira puede ver lo de este autor.
create function privado.a_la_vista(quien uuid) returns boolean
language sql stable security definer set search_path = '' as $$
  select not exists (select from public.mcs where id = quien and suspendido)
    and not exists (
      select from public.bloqueos
      where mc = (select auth.uid()) and bloqueado = quien
    )
$$;

-- Si quien mira la reportó: deja de verla enseguida.
create function privado.reportada_por_mi(cual bigint) returns boolean
language sql stable security definer set search_path = '' as $$
  select exists (
    select from public.reportes where rima = cual and mc = (select auth.uid())
  )
$$;

-- Lo que llama la app ---------------------------------------------------------

-- Acepta las normas y toma un nombre, o lo cambia.
create function public.entrar(nombre text) returns void
language plpgsql security definer set search_path = '' as $$
begin
  if auth.uid() is null then
    raise exception 'sin cuenta';
  end if;
  insert into public.mcs (id, nombre) values (auth.uid(), entrar.nombre)
  on conflict (id) do update set nombre = excluded.nombre;
end $$;

-- Borra la cuenta y, con ella, todo lo que publicó.
create function public.borrar_cuenta() returns void
language sql security definer set search_path = '' as $$
  delete from auth.users where id = auth.uid()
$$;

-- Permisos --------------------------------------------------------------------

alter table public.mcs enable row level security;
alter table public.rimas enable row level security;
alter table public.reportes enable row level security;
alter table public.bloqueos enable row level security;

revoke all on public.mcs, public.rimas, public.reportes, public.bloqueos
  from anon, authenticated;
revoke execute on all functions in schema privado from public;
revoke execute on function public.entrar, public.borrar_cuenta from public, anon;

grant usage on schema privado to anon, authenticated;
grant execute on function privado.a_la_vista, privado.reportada_por_mi to anon, authenticated;
grant execute on function public.entrar, public.borrar_cuenta to authenticated;

grant select (id, nombre) on public.mcs to anon, authenticated;
grant select (id, autor, texto, del_bot, creada, oculta) on public.rimas
  to anon, authenticated;
grant insert (texto, del_bot), delete on public.rimas to authenticated;
grant insert (rima, motivo) on public.reportes to authenticated;
grant insert (bloqueado), select, delete on public.bloqueos to authenticated;

create policy "Los nombres son públicos" on public.mcs
  for select to anon, authenticated using (true);

create policy "Se leen las que están a la vista" on public.rimas
  for select to anon, authenticated
  using (not oculta and privado.a_la_vista(autor)
    and not privado.reportada_por_mi(id));
create policy "Cada uno ve las suyas" on public.rimas
  for select to authenticated using (autor = (select auth.uid()));
create policy "Cada uno publica lo suyo" on public.rimas
  for insert to authenticated with check (autor = (select auth.uid()));
create policy "Cada uno borra lo suyo" on public.rimas
  for delete to authenticated using (autor = (select auth.uid()));

create policy "Cada uno reporta a su nombre" on public.reportes
  for insert to authenticated with check (mc = (select auth.uid()));

create policy "Cada uno ve sus bloqueos" on public.bloqueos
  for select to authenticated using (mc = (select auth.uid()));
create policy "Cada uno bloquea a su nombre" on public.bloqueos
  for insert to authenticated with check (mc = (select auth.uid()));
create policy "Cada uno quita sus bloqueos" on public.bloqueos
  for delete to authenticated using (mc = (select auth.uid()));

-- Moderación ------------------------------------------------------------------

-- La cola de quien modera. Se lee en el panel de Supabase, no desde la app.
create view privado.por_revisar with (security_invoker = true) as
  select r.id, m.nombre, r.autor, r.texto, r.oculta,
    count(*) as reportes, array_agg(distinct p.motivo) as motivos
  from public.rimas r
  join public.mcs m on m.id = r.autor
  join public.reportes p on p.rima = r.id
  where not r.revisada
  group by r.id, m.nombre
  order by count(*) desc, r.id;
