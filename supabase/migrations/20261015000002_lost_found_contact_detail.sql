ALTER TABLE public.lost_found_posts
    ADD COLUMN IF NOT EXISTS contact_detail TEXT
    CHECK (contact_detail IS NULL OR length(trim(contact_detail)) <= 255);