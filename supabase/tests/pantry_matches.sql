-- Run against a disposable local database after the matching migration.
begin;
insert into public.recipes (title, cuisine, cleaned_ingredients, total_time_mins)
values ('Omelet', 'match_fixture', array['Eggs', ' eggs ', 'Tomatoes',''], 9),
       ('Curry', 'match_fixture', array['eggplant','pineapple','rice'], 30),
       ('Soup', 'match_fixture', array['tomato', 'stock'], 25);
do $test$
declare
  first_match record;
begin
  select * into strict first_match from public.match_recipes(
    array[' egg ', 'TOMATO', 'egg'], 15, 'match_fixture', 5);
  assert first_match.title = 'Omelet' and first_match.match_percentage = 100
    and first_match.total_count = 2 and cardinality(first_match.missing_ingredients) = 0;
  assert (select count(*) from public.match_recipes(
    array['egg','apple','%','_',''], null, 'match_fixture')) = 1;
  assert (select count(*) from public.match_recipes(
    array['tomato'], null, 'match_fixture', 1)) = 1;
  assert (select count(*) from public.match_recipes(
    array['tomato'], null, 'match_fixture', -1)) = 0;
  assert not exists(select from public.match_recipes('{}', null, 'match_fixture'));
end $test$;
rollback;
