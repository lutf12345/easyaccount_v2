-- Receipt uploads follow the `expenses` permission.
--
-- receipts_insert (20261206) predates the role matrix and still allowed only
-- owner and accountant. public.can(…, 'expenses') also allows managers, and
-- record_expense() checks it, so a manager could open Spend and save an
-- expense, but not one with a receipt photo: the upload ran first and storage
-- refused it. Checking can() here keeps the policy in step with the matrix
-- (and with is_active(), which can() checks too).

drop policy if exists receipts_insert on storage.objects;

create policy receipts_insert on storage.objects
  for insert to authenticated
  with check (
    bucket_id = 'receipts'
    and public.can(public.try_uuid((storage.foldername(name))[1]), 'expenses')
  );
