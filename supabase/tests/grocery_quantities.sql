begin;
insert into public.shopping_list(id, user_id, name)
values ('fixture-legacy', gen_random_uuid(), 'Spinach');
insert into public.shopping_list(id,user_id,name,display_quantity,numeric_amount,unit,category,recipe_count)
values ('fixture-new',gen_random_uuid(),'Rice','1½ cups',1.5,'cup','Grains',2);
do $test$
begin
  assert exists(select from public.shopping_list where id='fixture-legacy' and recipe_count=1);
  assert exists(select from public.shopping_list where id='fixture-new' and numeric_amount=1.5 and unit='cup' and recipe_count=2);
  assert (select relrowsecurity from pg_class where oid='public.shopping_list'::regclass);
end $test$;
rollback;
