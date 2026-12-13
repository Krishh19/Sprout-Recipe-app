-- ============================================================================
-- SPROUT DATABASE SCHEMA
-- ============================================================================

-- Extensions

CREATE EXTENSION IF NOT EXISTS "pg_trgm" WITH SCHEMA extensions;
set local search_path = public, extensions;

-- 1. RECIPES TABLE
CREATE TABLE IF NOT EXISTS public.recipes (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    title TEXT NOT NULL,
    slug TEXT,
    description TEXT,
    ingredients JSONB NOT NULL DEFAULT '[]'::jsonb,
    cleaned_ingredients TEXT[] NOT NULL DEFAULT '{}',
    instructions JSONB NOT NULL DEFAULT '[]'::jsonb,
    total_time_mins INTEGER DEFAULT 30,
    cuisine TEXT DEFAULT 'Indian',
    source_url TEXT,
    image_url TEXT,
    servings INTEGER DEFAULT 4,
    rating NUMERIC(3, 2),
    review_count INTEGER DEFAULT 0,
    is_featured BOOLEAN DEFAULT false,
    created_at TIMESTAMPTZ DEFAULT timezone('utc'::text, now()) NOT NULL
);

-- Indexes for lightning-fast queries
CREATE INDEX IF NOT EXISTS idx_recipes_cuisine ON public.recipes (cuisine);
CREATE INDEX IF NOT EXISTS idx_recipes_total_time ON public.recipes (total_time_mins);
CREATE INDEX IF NOT EXISTS idx_recipes_rating ON public.recipes (rating DESC);
CREATE INDEX IF NOT EXISTS idx_recipes_cleaned_ingredients ON public.recipes USING GIN (cleaned_ingredients);
CREATE INDEX IF NOT EXISTS idx_recipes_title_trgm ON public.recipes USING GIN (title gin_trgm_ops);

-- 2. USER PROFILES TABLE
CREATE TABLE IF NOT EXISTS public.user_profiles (
    id UUID PRIMARY KEY,
    display_name TEXT DEFAULT 'Chef',
    dietary_preferences TEXT[] DEFAULT '{}',
    created_at TIMESTAMPTZ DEFAULT timezone('utc'::text, now()) NOT NULL,
    updated_at TIMESTAMPTZ DEFAULT timezone('utc'::text, now()) NOT NULL
);

-- 3. SAVED RECIPES (FAVORITES) TABLE
CREATE TABLE IF NOT EXISTS public.saved_recipes (
    id UUID UNIQUE DEFAULT gen_random_uuid(),
    user_id UUID NOT NULL,
    recipe_id UUID NOT NULL REFERENCES public.recipes(id) ON DELETE CASCADE,
    created_at TIMESTAMPTZ DEFAULT now() NOT NULL,
    PRIMARY KEY (user_id, recipe_id)
);

CREATE INDEX IF NOT EXISTS idx_saved_recipes_user ON public.saved_recipes (user_id);

-- 4. COLLECTIONS TABLE
CREATE TABLE IF NOT EXISTS public.collections (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    user_id UUID NOT NULL,
    name TEXT NOT NULL,
    description TEXT,
    icon TEXT DEFAULT 'bookmark',
    created_at TIMESTAMPTZ DEFAULT timezone('utc'::text, now()) NOT NULL
);

CREATE INDEX IF NOT EXISTS idx_collections_user ON public.collections (user_id);

-- 5. COLLECTION RECIPES JUNCTION
CREATE TABLE IF NOT EXISTS public.collection_recipes (
    collection_id UUID NOT NULL REFERENCES public.collections(id) ON DELETE CASCADE,
    recipe_id UUID NOT NULL REFERENCES public.recipes(id) ON DELETE CASCADE,
    added_at TIMESTAMPTZ DEFAULT timezone('utc'::text, now()) NOT NULL,
    PRIMARY KEY (collection_id, recipe_id)
);

-- 6. COOK HISTORY TABLE
CREATE TABLE IF NOT EXISTS public.cook_history (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    user_id UUID NOT NULL,
    recipe_id UUID NOT NULL REFERENCES public.recipes(id) ON DELETE CASCADE,
    cooked_at TIMESTAMPTZ DEFAULT timezone('utc'::text, now()) NOT NULL
);

CREATE INDEX IF NOT EXISTS idx_cook_history_user ON public.cook_history (user_id);

-- ============================================================================
-- ROW LEVEL SECURITY (RLS) POLICIES
-- ============================================================================
ALTER TABLE public.recipes ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.user_profiles ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.saved_recipes ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.collections ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.collection_recipes ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.cook_history ENABLE ROW LEVEL SECURITY;

-- Recipes are viewable by anyone (anon & authenticated)
DO $$
BEGIN
    IF NOT EXISTS (
        SELECT 1 FROM pg_policies WHERE tablename = 'recipes' AND policyname = 'Public read recipes'
    ) THEN
        CREATE POLICY "Public read recipes" ON public.recipes FOR SELECT USING (true);
    END IF;
END $$;
-- ============================================================================
-- SPROUT MIGRATION 02: SHOPPING LIST & COOK HISTORY RESILIENCE
-- ============================================================================

-- 1. SHOPPING LIST TABLE
CREATE TABLE IF NOT EXISTS public.shopping_list (
    id TEXT PRIMARY KEY DEFAULT ('shop-' || replace(gen_random_uuid()::text, '-', '')),
    user_id UUID NOT NULL,
    name TEXT NOT NULL,
    recipe_title TEXT,
    is_bought BOOLEAN NOT NULL DEFAULT false,
    created_at TIMESTAMPTZ DEFAULT timezone('utc'::text, now()) NOT NULL
);

CREATE INDEX IF NOT EXISTS idx_shopping_list_user ON public.shopping_list (user_id);
CREATE INDEX IF NOT EXISTS idx_shopping_list_created ON public.shopping_list (created_at DESC);

-- Enable RLS on shopping_list
ALTER TABLE public.shopping_list ENABLE ROW LEVEL SECURITY;

DO $$
BEGIN
    DROP POLICY IF EXISTS "Users can manage their shopping list" ON public.shopping_list;
    CREATE POLICY "Users can manage their shopping list" ON public.shopping_list
        FOR ALL
        TO authenticated
        USING ((select auth.uid()) = user_id)
        WITH CHECK ((select auth.uid()) = user_id);
END $$;

-- 2. COOK HISTORY RESILIENCE & METADATA
ALTER TABLE public.cook_history DROP CONSTRAINT IF EXISTS cook_history_recipe_id_fkey;
ALTER TABLE public.cook_history ALTER COLUMN recipe_id DROP NOT NULL;
ALTER TABLE public.cook_history ALTER COLUMN recipe_id TYPE TEXT USING recipe_id::text;
ALTER TABLE public.cook_history ADD COLUMN IF NOT EXISTS recipe_title TEXT;
ALTER TABLE public.cook_history ADD COLUMN IF NOT EXISTS cuisine TEXT;
ALTER TABLE public.cook_history ADD COLUMN IF NOT EXISTS image_url TEXT;
ALTER TABLE public.cook_history ADD COLUMN IF NOT EXISTS total_time_mins INTEGER;

-- Enable RLS policies for user data tables
DO $$
BEGIN
    DROP POLICY IF EXISTS "Users can manage their cook history" ON public.cook_history;
    CREATE POLICY "Users can manage their cook history" ON public.cook_history
        FOR ALL
        TO authenticated
        USING ((select auth.uid()) = user_id)
        WITH CHECK ((select auth.uid()) = user_id);

    DROP POLICY IF EXISTS "Users can manage their saved recipes" ON public.saved_recipes;
    CREATE POLICY "Users can manage their saved recipes" ON public.saved_recipes
        FOR ALL
        TO authenticated
        USING ((select auth.uid()) = user_id)
        WITH CHECK ((select auth.uid()) = user_id);

    DROP POLICY IF EXISTS "Users can manage their collections" ON public.collections;
    CREATE POLICY "Users can manage their collections" ON public.collections
        FOR ALL
        TO authenticated
        USING ((select auth.uid()) = user_id)
        WITH CHECK ((select auth.uid()) = user_id);

    DROP POLICY IF EXISTS "Users can manage their collection recipes" ON public.collection_recipes;
    CREATE POLICY "Users can manage their collection recipes" ON public.collection_recipes
        FOR ALL
        TO authenticated
        USING (
            EXISTS (
                SELECT 1 FROM public.collections c
                WHERE c.id = collection_recipes.collection_id
                  AND c.user_id = (select auth.uid())
            )
        )
        WITH CHECK (
            EXISTS (
                SELECT 1 FROM public.collections c
                WHERE c.id = collection_recipes.collection_id
                  AND c.user_id = (select auth.uid())
            )
        );

    DROP POLICY IF EXISTS "Users can view and edit own profile" ON public.user_profiles;
    CREATE POLICY "Users can view and edit own profile" ON public.user_profiles
        FOR ALL
        TO authenticated
        USING ((select auth.uid()) = id)
        WITH CHECK ((select auth.uid()) = id);
END $$;
ALTER TABLE public.recipes
  ADD COLUMN IF NOT EXISTS region TEXT,
  ADD COLUMN IF NOT EXISTS diet TEXT NOT NULL
                         CHECK (diet IN ('veg', 'egg', 'non-veg')),
  ADD COLUMN IF NOT EXISTS image_status TEXT NOT NULL DEFAULT 'none'
                         CHECK (image_status IN ('none', 'verified', 'mismatch', 'unsure')),
  ADD COLUMN IF NOT EXISTS image_source TEXT,
  ADD COLUMN IF NOT EXISTS image_license TEXT,
  ADD COLUMN IF NOT EXISTS data_source TEXT;

-- Remove hardcoded 4.8 default ratings and reset review default
ALTER TABLE public.recipes ALTER COLUMN rating DROP DEFAULT;
ALTER TABLE public.recipes ALTER COLUMN review_count SET DEFAULT 0;

-- Additional performance indexes for diet, lower-case cuisine lookups, and unique slugs
CREATE INDEX IF NOT EXISTS idx_recipes_diet ON public.recipes (diet);
CREATE INDEX IF NOT EXISTS idx_recipes_cuisine_lower ON public.recipes (lower(cuisine));
CREATE UNIQUE INDEX IF NOT EXISTS idx_recipes_slug_unique ON public.recipes (slug);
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
-- Additive only. Existing rows, ownership policies, and primary keys stay intact.
alter table public.shopping_list
  add column if not exists display_quantity text,
  add column if not exists recipe_count integer not null default 1,
  add column if not exists category text,
  add column if not exists numeric_amount double precision,
  add column if not exists unit text;

alter table public.recipes add column storage_path text, add column course text;
create index recipes_storage_path on public.recipes(storage_path);
create index collection_recipe_fk on public.collection_recipes(recipe_id);
create index saved_recipe_fk on public.saved_recipes(recipe_id);
alter table public.recipes alter column total_time_mins drop default;
alter table public.recipes alter column cuisine drop default;
revoke all on public.recipes from anon, authenticated;
grant select on public.recipes to anon, authenticated;
revoke execute on function public.match_recipes(text[],integer,text,integer) from public;
grant execute on function public.match_recipes(text[],integer,text,integer) to anon,authenticated,service_role;
do $acl$
declare t text;
begin
 foreach t in array array['shopping_list','cook_history','saved_recipes','collections','collection_recipes','user_profiles'] loop
   execute format('revoke all on public.%I from anon, authenticated', t);
   execute format('grant select,insert,update,delete on public.%I to authenticated, service_role', t);
 end loop;
end $acl$;
grant select,insert,update,delete on public.recipes to service_role;
