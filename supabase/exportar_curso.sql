-- Exporta un curso completo con el formato "portal-estudio/1" (solo administradores).
-- Ejecútelo una vez en Supabase: SQL Editor → New query → Run.
-- Solo crea la función; no modifica tablas ni datos.
create or replace function public.exportar_curso(p_id text)
returns jsonb
language plpgsql stable security definer set search_path = public
as $$
declare
  salida jsonb;
begin
  if not exists (select 1 from perfiles where id = auth.uid() and rol = 'admin') then
    raise exception 'Solo un administrador puede exportar cursos.' using errcode = '42501';
  end if;

  select jsonb_build_object(
    'formato', 'portal-estudio/1',
    'curso', jsonb_strip_nulls(jsonb_build_object(
      'id', c.id, 'titulo', c.titulo, 'descripcion', c.descripcion,
      'version', c.version, 'notaAprobacion', c.nota_aprobacion)),
    'modulos', coalesce((
      select jsonb_agg(jsonb_build_object(
        'id', m.id,
        'titulo', m.titulo,
        'duracion', jsonb_strip_nulls(jsonb_build_object(
          'semana', m.semana, 'semanas', m.semanas, 'horasMin', m.horas_min, 'horasMax', m.horas_max)),
        'secciones', coalesce((
          select jsonb_agg(jsonb_build_object('id', s.id, 'titulo', s.titulo, 'contenido', s.contenido) order by s.orden)
          from secciones s where s.curso_id = c.id and s.modulo_id = m.id), '[]'::jsonb),
        'evaluacion', jsonb_strip_nulls(jsonb_build_object('notaMinima', m.nota_minima)) || jsonb_build_object(
          'preguntas', coalesce((
            select jsonb_agg(jsonb_strip_nulls(jsonb_build_object(
              'id', p.id,
              'enunciado', p.enunciado,
              'opciones', (
                select jsonb_agg(o.texto order by o.indice) from opciones o
                where o.curso_id = c.id and o.modulo_id = m.id and o.pregunta_id = p.id),
              -- posición (desde 0) de la opción correcta dentro de la lista exportada
              'correcta', (
                select count(*) from opciones o
                where o.curso_id = c.id and o.modulo_id = m.id and o.pregunta_id = p.id and o.indice < p.correcta),
              'explicacion', p.explicacion)) order by p.orden)
            from preguntas p where p.curso_id = c.id and p.modulo_id = m.id), '[]'::jsonb))
      ) order by m.orden)
      from modulos m where m.curso_id = c.id), '[]'::jsonb))
  into salida
  from cursos c where c.id = p_id;

  if salida is null then
    raise exception 'No existe el curso %.', p_id;
  end if;
  return salida;
end;
$$;

revoke all on function public.exportar_curso(text) from public, anon;
grant execute on function public.exportar_curso(text) to authenticated;
