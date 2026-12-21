-- Calcula la tabla de posiciones de la fase de liga desde nuestros propios
-- partidos (matches), en vez de depender de la API: desde dic-2026 la API manda
-- la tabla sin goles, puntos ni posición, así que ya no sirve como fuente.
--
-- Desempate: criterios 1 a 6 de la UEFA (puntos, diferencia de goles, goles a
-- favor, goles de visitante, victorias, victorias de visitante). Los criterios
-- 7 a 11 (puntos de rivales, disciplina, coeficiente) NO se calculan: si dos
-- equipos empatan en todo lo anterior, desempata el nombre y hay que revisarlo
-- a mano.
--
-- Solo escribe las filas que cambian: on_standings_changed recalcula los
-- puntos de clasificados y el ranking completo por cada fila tocada.
--
-- Quién la puede llamar: un administrador (SuperAdmin desde la app) o el
-- servicio (Edge Function / SQL Editor, donde auth.uid() es null).

create or replace function public.recalcular_tabla(p_tournament_id bigint)
returns integer
language plpgsql
security definer
set search_path to 'public'
as $function$
declare
  v_cambios integer;
begin
  if auth.uid() is not null and not is_admin() then
    raise exception 'No autorizado';
  end if;

  with partidos as (
    select equipo_local_id as eq, marcador_local as gf, marcador_visitante as gc, false as visita
    from matches
    where tournament_id = p_tournament_id and fase = 'liga'
      and status in ('finished', 'published')
      and marcador_local is not null and marcador_visitante is not null
    union all
    select equipo_visitante_id, marcador_visitante, marcador_local, true
    from matches
    where tournament_id = p_tournament_id and fase = 'liga'
      and status in ('finished', 'published')
      and marcador_local is not null and marcador_visitante is not null
  ), agregado as (
    select eq,
      count(*) as pj,
      count(*) filter (where gf > gc) as g,
      count(*) filter (where gf = gc) as e,
      count(*) filter (where gf < gc) as p,
      sum(gf) as gf,
      sum(gc) as gc,
      coalesce(sum(gf) filter (where visita), 0) as gf_visita,
      count(*) filter (where visita and gf > gc) as g_visita
    from partidos
    group by eq
  ), tabla as (
    -- Parte de teams para que también aparezcan los equipos sin partidos jugados.
    select t.id as equipo_id,
      coalesce(a.pj, 0) as pj,
      coalesce(a.g, 0) as g,
      coalesce(a.e, 0) as e,
      coalesce(a.p, 0) as p,
      coalesce(a.gf, 0) as gf,
      coalesce(a.gc, 0) as gc,
      coalesce(a.gf, 0) - coalesce(a.gc, 0) as dg,
      coalesce(a.g, 0) * 3 + coalesce(a.e, 0) as pts,
      coalesce(a.gf_visita, 0) as gf_visita,
      coalesce(a.g_visita, 0) as g_visita,
      t.nombre
    from teams t
    left join agregado a on a.eq = t.id
    where t.tournament_id = p_tournament_id
  ), ordenada as (
    select *,
      row_number() over (
        order by pts desc, dg desc, gf desc, gf_visita desc, g desc, g_visita desc, nombre
      ) as posicion
    from tabla
  )
  insert into standings (tournament_id, equipo_id, posicion, pj, g, e, p, gf, gc, dg, pts)
  select p_tournament_id, equipo_id, posicion, pj, g, e, p, gf, gc, dg, pts
  from ordenada
  on conflict (tournament_id, equipo_id) do update
    set posicion = excluded.posicion,
        pj = excluded.pj,
        g = excluded.g,
        e = excluded.e,
        p = excluded.p,
        gf = excluded.gf,
        gc = excluded.gc,
        dg = excluded.dg,
        pts = excluded.pts
    where (standings.posicion, standings.pj, standings.g, standings.e, standings.p,
           standings.gf, standings.gc, standings.dg, standings.pts)
      is distinct from
          (excluded.posicion, excluded.pj, excluded.g, excluded.e, excluded.p,
           excluded.gf, excluded.gc, excluded.dg, excluded.pts);

  get diagnostics v_cambios = row_count;
  return v_cambios;
end;
$function$;

revoke execute on function public.recalcular_tabla(bigint) from public, anon;
grant execute on function public.recalcular_tabla(bigint) to authenticated, service_role;
