-- Las respuestas correctas y las explicaciones solo se entregan cuando el participante aprueba.
-- Ejecútelo en Supabase: SQL Editor → New query → Run. Se puede ejecutar más de una vez.
-- No reescribe la calificación: renombra la función actual a calificar_evaluacion_base
-- y pone delante una que filtra lo que devuelve.
begin;

do $$
declare f record;
begin
  if to_regprocedure('public.calificar_evaluacion_base(text,text,jsonb)') is null then
    select p.oid, pg_get_function_identity_arguments(p.oid) as args, format_type(p.prorettype, null) as tipo,
           oidvectortypes(p.proargtypes) as tipos
      into strict f
      from pg_proc p join pg_namespace n on n.oid = p.pronamespace
     where n.nspname = 'public' and p.proname = 'calificar_evaluacion';
    if f.tipos <> 'text, text, jsonb' or f.tipo not in ('json', 'jsonb') then
      raise exception 'calificar_evaluacion no tiene la firma esperada: (%) devuelve %. No se cambió nada.', f.tipos, f.tipo;
    end if;
    execute format('alter function public.calificar_evaluacion(%s) rename to calificar_evaluacion_base', f.args);
  end if;
end $$;

create or replace function public.calificar_evaluacion(p_curso text, p_modulo text, p_respuestas jsonb)
returns jsonb
language plpgsql security definer set search_path = public
as $$
declare
  r jsonb;
  aprobado boolean;
begin
  r := to_jsonb(public.calificar_evaluacion_base(p_curso, p_modulo, p_respuestas));

  aprobado := coalesce((r->>'aprobada')::boolean, false) or exists (
    select 1 from intentos_evaluacion i
     where i.user_id = auth.uid() and i.curso_id = p_curso and i.modulo_id = p_modulo and i.aprobada);

  return jsonb_set(r, '{detalle}', coalesce((
    select jsonb_agg(
             case when aprobado then d else jsonb_build_object('id', d->'id') end
             || jsonb_build_object('acierto', coalesce((p_respuestas->>(d->>'id')) = (d->>'correcta'), false)))
      from jsonb_array_elements(r->'detalle') d), '[]'::jsonb));
end;
$$;

-- La función original queda inaccesible desde la página.
revoke all on function public.calificar_evaluacion_base(text, text, jsonb) from public, anon, authenticated;
revoke all on function public.calificar_evaluacion(text, text, jsonb) from public, anon;
grant execute on function public.calificar_evaluacion(text, text, jsonb) to authenticated;

-- Tampoco se pueden leer las respuestas directamente de la tabla.
revoke select on public.preguntas from anon, authenticated;
revoke select (correcta, explicacion) on public.preguntas from anon, authenticated;
grant select (curso_id, modulo_id, id, orden, enunciado) on public.preguntas to authenticated;

commit;
