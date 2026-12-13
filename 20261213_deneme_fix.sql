-- Deneme Sonuclari: exam_results tablosuna authenticated yetkisi (ekleme/yukleme fixi)
-- Supabase SQL Editor'de tek seferlik calistirilir.
grant select, insert, update, delete on public.exam_results to authenticated;
