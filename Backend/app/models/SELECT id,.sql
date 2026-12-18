SELECT id,
       name,
       phone,
       email,
       address,
       city,
       is_active,
       created_by,
       created_at,
       updated_at
FROM public.customers
LIMIT 1000;