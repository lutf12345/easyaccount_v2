-- Shared by before.sql and check.sql (pg_temp lasts one session).
\set ON_ERROR_STOP 1

-- Tries to upload a receipt as p_email into p_shop's folder (or p_folder).
-- Returns true when storage accepts it; the row is rolled back either way.
create function pg_temp.can_upload(p_email text, p_shop text default 'Burger Abang', p_folder text default null)
returns boolean language plpgsql as $$
declare
  v_folder text := coalesce(p_folder, (select id::text from public.companies where name = p_shop));
begin
  perform set_config('request.jwt.claim.sub', (select id::text from auth.users where email = p_email), true);
  set local role authenticated;
  begin
    insert into storage.objects (bucket_id, name) values ('receipts', v_folder || '/receipt.jpg');
    raise exception 'uploaded';
  exception
    when sqlstate '42501' then
      reset role;
      return false;
    when raise_exception then
      if sqlerrm <> 'uploaded' then raise; end if;
      reset role;
      return true;
  end;
end $$;

create function pg_temp.expect(p_email text, p_allowed boolean, p_label text,
                               p_shop text default 'Burger Abang', p_folder text default null)
returns void language plpgsql as $$
begin
  if pg_temp.can_upload(p_email, p_shop, p_folder) is distinct from p_allowed then
    raise exception '% (% expected %)', p_label, p_email, case when p_allowed then 'allowed' else 'refused' end;
  end if;
end $$;
