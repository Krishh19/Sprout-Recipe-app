-- Preserve the deployed RPC contract and its grants. Match whole words,
-- handle common plural forms, and count each listed ingredient only once.
create or replace function public.match_recipes(
  user_ingredients text[], max_time int default null,
  cuisine_filter text default null, limit_count int default 50
)
returns table (
  id uuid, title text, description text, ingredients jsonb,
  cleaned_ingredients text[], instructions jsonb, total_time_mins int,
  cuisine text, image_url text, servings int, rating numeric, review_count int,
  matched_ingredients text[], missing_ingredients text[],
  matched_count int, total_count int, match_percentage numeric
)
language sql stable parallel safe security invoker
set search_path = ''
as $function$
  with inputs as (
    select distinct btrim(regexp_replace(lower(u), '[^a-z]+', ' ', 'g')) as name
    from unnest(user_ingredients) u
  ), variants as (
    select distinct v as term
    from inputs cross join lateral unnest(array[
      name, name || 's',
      case when name in ('tomato','potato') then name || 'es' end,
      case when name ~ '(tomato|potato)es$' then left(name, -2)
           when length(name) > 3 and right(name, 1) = 's' then left(name, -1) end
    ]) v where name <> '' and v is not null
  ), pattern as (
    -- Terms contain only letters and spaces. No user regex or LIKE wildcards.
    select '\m(' || string_agg(term, '|') || ')\M' as words from variants
  ), scored as (
    select r.id, counts.have, counts.need,
      round(100.0 * cardinality(counts.have) /
            (cardinality(counts.have) + cardinality(counts.need)), 1) as pct
    from public.recipes r cross join pattern p
    cross join lateral (
      with items as (
        select lower(btrim(raw)) as i, min(ord) as pos,
               lower(btrim(raw)) ~ p.words as hit
        from unnest(r.cleaned_ingredients) with ordinality as t(raw, ord)
        where btrim(raw) <> ''
        group by lower(btrim(raw))
      )
      select array(select i from items where hit order by pos) as have,
             array(select i from items where not hit order by pos) as need
    ) counts
    where (max_time is null or r.total_time_mins <= max_time)
      and (cuisine_filter is null or strpos(lower(coalesce(r.cuisine, '')), lower(cuisine_filter)) > 0)
      and p.words is not null
      and array_to_string(r.cleaned_ingredients, ',') ~* p.words
      and cardinality(counts.have) > 0
  )
  select r.id, r.title, r.description, r.ingredients, r.cleaned_ingredients,
         r.instructions, r.total_time_mins, r.cuisine, r.image_url, r.servings,
         r.rating, r.review_count, s.have, s.need, cardinality(s.have),
         cardinality(s.have) + cardinality(s.need), s.pct
  from scored s join public.recipes r on r.id = s.id
  order by s.pct desc, cardinality(s.have) desc, r.rating desc nulls last, r.id
  limit greatest(0, least(coalesce(limit_count, 50), 200));
$function$;
