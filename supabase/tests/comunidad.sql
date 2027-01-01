-- Revisa las reglas de la comunidad. Se corre con supabase/tests/probar.sh.
\set QUIET on
insert into auth.users select ('00000000-0000-0000-0000-00000000000' || n)::uuid
from generate_series(1, 5) n;

create function pg_temp.soy(n int) returns void language sql as $$
  select set_config('request.jwt.claims', case when n = 0 then '' else
    '{"sub":"00000000-0000-0000-0000-00000000000' || n || '"}' end, false)
$$;
create function pg_temp.falla(orden text, esperado text) returns void
language plpgsql as $$
begin
  execute orden;
  raise exception 'NO FALLÓ: %', orden;
exception when others then
  if sqlerrm not like '%' || esperado || '%' then
    raise exception 'Se esperaba «%» y salió «%» con: %', esperado, sqlerrm, orden;
  end if;
end $$;
create function pg_temp.visibles(n int) returns void language plpgsql as $$
declare hay int;
begin
  select count(*) into hay from public.rimas;
  if hay <> n then raise exception 'Se esperaban % rimas y hay %', n, hay; end if;
end $$;

set role authenticated;
-- Sin nombre no se publica.
select pg_temp.soy(1);
select pg_temp.falla($$insert into rimas (texto) values ('sin nombre')$$, 'suspendido');
select pg_temp.falla($$select entrar('Maricón')$$, 'vetada');
select pg_temp.falla($$select entrar('   ')$$, 'check');
select entrar(' MC Uno ');
insert into rimas (texto) values ('traigo el flow' || E'\n' || 'y gano el show');
select id as reportada from rimas \gset
select pg_temp.soy(2); select entrar('MC Dos');
select pg_temp.soy(3); select entrar('MC Tres');
select pg_temp.soy(4); select entrar('MC Cuatro');
insert into rimas (texto, del_bot) values ('rima del bot', true);

-- Lo que no se publica.
select pg_temp.falla($$insert into rimas (texto) values ('eres un maricón')$$, 'vetada');
select pg_temp.falla($$insert into rimas (texto) values ('mira www.algo.cl')$$, 'enlace');
select pg_temp.falla($$insert into rimas (texto) values ('llama al 9 8765 4321')$$, 'enlace');
select pg_temp.falla($$insert into rimas (texto) values ('rima del bot')$$, 'repetida');
select pg_temp.falla($$insert into rimas (texto) values (repeat(E'a\n', 16) || 'a')$$, 'larga');
insert into rimas (texto) values ('gané la FMS en 2026, hijo de puta'); -- Groserías sí.

-- Nadie publica, borra ni se absuelve en nombre de otro.
select pg_temp.falla($$insert into rimas (autor, texto) values ('00000000-0000-0000-0000-000000000001', 'falsa')$$, 'permission denied');
select pg_temp.falla($$update rimas set revisada = true$$, 'permission denied');
select pg_temp.falla($$select revisada from rimas$$, 'permission denied');
select pg_temp.falla($$select suspendido from mcs$$, 'permission denied');
select pg_temp.falla($$update mcs set suspendido = false$$, 'permission denied');
select pg_temp.falla($$select * from reportes$$, 'permission denied');
select pg_temp.falla($$select * from privado.por_revisar$$, 'permission denied');
select pg_temp.falla($$select * from privado.vetadas$$, 'permission denied');
delete from rimas where autor = '00000000-0000-0000-0000-000000000001';
select pg_temp.visibles(3);

-- Sin cuenta se lee y nada más.
select pg_temp.soy(0);
set role anon;
select pg_temp.visibles(3);
select pg_temp.falla($$insert into rimas (texto) values ('anónima')$$, 'permission denied');
select pg_temp.falla($$select entrar('x')$$, 'permission denied');
select pg_temp.falla($$select borrar_cuenta()$$, 'permission denied');
set role authenticated;

-- Bloquear la esconde solo a quien bloquea.
select pg_temp.soy(2);
insert into bloqueos (bloqueado) values ('00000000-0000-0000-0000-000000000004');
select pg_temp.visibles(1);
select pg_temp.soy(3);
select pg_temp.visibles(3);
select pg_temp.falla($$insert into bloqueos (bloqueado) values ('00000000-0000-0000-0000-000000000003')$$, 'check');

-- Quien reporta deja de verla, y tres reportes la ocultan, salvo a su autor.
select pg_temp.falla('insert into reportes (rima, motivo) values (' || :reportada || ', ''feo'')', 'check');
insert into reportes (rima, motivo) values (:reportada, 'odio');
select pg_temp.falla('insert into reportes (rima, motivo) values (' || :reportada || ', ''odio'')', 'duplicate');
select pg_temp.visibles(2);
select pg_temp.soy(2);
insert into reportes (rima, motivo) values (:reportada, 'spam');
select pg_temp.soy(0);
select pg_temp.visibles(3);
select pg_temp.soy(4);
insert into reportes (rima, motivo) values (:reportada, 'odio');
select pg_temp.soy(0);
select pg_temp.visibles(2);
select pg_temp.soy(1);
select pg_temp.visibles(3);

-- Quien modera la ve en la cola, y si la absuelve ya no se oculta.
reset role;
do $$ begin
  assert (select reportes = 3 and motivos = '{odio,spam}' from privado.por_revisar);
end $$;
update rimas set oculta = false, revisada = true where id = :reportada;
select pg_temp.soy(5);
set role authenticated;
select entrar('MC Cinco');
insert into reportes (rima, motivo) values (:reportada, 'odio');
select pg_temp.soy(0);
select pg_temp.visibles(3);
select pg_temp.soy(5);

-- Diez por hora.
insert into rimas (texto) select 'verso ' || n from generate_series(1, 10) n;
select pg_temp.falla($$insert into rimas (texto) values ('verso 11')$$, 'limite');

-- Un suspendido no publica ni se ve, y volver a entrar no lo absuelve.
reset role;
update mcs set suspendido = true where nombre = 'MC Cinco';
set role authenticated;
select entrar('Otro nombre');
select pg_temp.falla($$insert into rimas (texto) values ('vuelvo')$$, 'suspendido');
select pg_temp.soy(0);
select pg_temp.visibles(3);

-- Borrar la cuenta se lleva lo publicado.
select pg_temp.soy(4);
select borrar_cuenta();
select pg_temp.soy(0);
select pg_temp.visibles(1);
reset role;
\echo Reglas de la comunidad: bien
