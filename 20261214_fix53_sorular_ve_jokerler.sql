-- ============================================================
-- YKS ARENA fix53 — Yarışma Soruları (+120 yeni YKS sorusu)
--                   & Sunucu Taraflı Gerçek Joker Sistemi
-- Geriye uyumlu, tamamen idempotent (tekrar çalıştırılabilir).
-- Hiçbir mevcut veriyi silmez, RLS politikalarını gevşetmez.
-- ============================================================

-- ---------- 1) Joker fiyatları & duel_joker / refund_joker güncellemesi ----------
insert into public.app_config(key, value_json)
values ('joker_prices', '{"hint":10,"5050":15,"time":20,"answer":30}'::jsonb)
on conflict (key) do update
  set value_json = coalesce(public.app_config.value_json, '{}'::jsonb) || '{"hint":10,"5050":15,"time":20,"answer":30}'::jsonb;

do $$
begin
  if to_regclass('public.duel_joker_uses') is not null then
    execute 'alter table public.duel_joker_uses drop constraint if exists duel_joker_uses_kind_check';
    execute 'alter table public.duel_joker_uses add constraint duel_joker_uses_kind_check check (kind in (''5050'',''time'',''phone'',''hint'',''double'',''answer''))';
  end if;
exception when others then
  raise notice 'duel_joker_uses constraint güncellemesi atlandı: %', sqlerrm;
end $$;

-- Bot, 1v1 düello ve 4 kişilik/hayatta kalma/özel oda joker kullanım kayıtları
create table if not exists public.match_joker_uses (
  id uuid primary key default gen_random_uuid(),
  mode text not null check (mode in ('bot','duel','group')),
  match_id text not null,
  user_id uuid not null references public.profiles(id) on delete cascade,
  kind text not null check (kind in ('5050','time','hint','answer','phone','double')),
  q_index int not null default 0,
  created_at timestamptz not null default now(),
  unique(mode, match_id, user_id, kind, q_index)
);
alter table public.match_joker_uses enable row level security;
do $$
begin
  if not exists (
    select 1 from pg_policies
    where schemaname = 'public' and tablename = 'match_joker_uses' and policyname = 'match_joker_uses_own'
  ) then
    create policy match_joker_uses_own on public.match_joker_uses
      for select to authenticated using (user_id = auth.uid());
  end if;
end $$;
grant select on public.match_joker_uses to authenticated;

-- Güncellenmiş duel_joker ('answer' destekli)
create or replace function public.duel_joker(p_match text, p_kind text, p_index int)
returns jsonb language plpgsql security definer set search_path = public as $$
declare
  v_uid uuid := auth.uid();
  v_price bigint;
  v_bal bigint;
  v_qty int;
  v_used boolean := false;
  v_newbal bigint;
begin
  perform set_config('yks.coin_rpc', 'on', true);
  if v_uid is null then raise exception 'auth_required'; end if;
  if p_kind not in ('5050','time','phone','hint','double','answer') then raise exception 'invalid_kind'; end if;
  if p_match is null or p_match = '' or p_index is null or p_index < 0 then raise exception 'invalid_match'; end if;

  select exists(
    select 1 from public.duel_joker_uses
    where match_id = p_match and user_id = v_uid and kind = p_kind and q_index = p_index
  ) into v_used;
  if v_used then
    return jsonb_build_object('ok', false, 'reason', 'already_used_this_question');
  end if;

  v_price := coalesce(
    ((select value_json from public.app_config where key = 'joker_prices')->>p_kind)::bigint,
    case p_kind
      when '5050' then 15
      when 'time' then 20
      when 'phone' then 25
      when 'hint' then 10
      when 'answer' then 30
      else 30
    end
  );

  select qty into v_qty from public.user_joker_inventory where user_id = v_uid and kind = p_kind for update;
  if v_qty is not null and v_qty > 0 then
    update public.user_joker_inventory set qty = qty - 1, updated_at = now()
      where user_id = v_uid and kind = p_kind;
    v_newbal := (select coins from public.profiles where id = v_uid);
  else
    select coins into v_bal from public.profiles where id = v_uid for update;
    if v_bal is null then raise exception 'no_user'; end if;
    if v_price is null or v_price < 0 then raise exception 'bad_price'; end if;
    if v_bal < v_price then raise exception 'insufficient_coins'; end if;
    v_bal := v_bal - v_price;
    update public.profiles set coins = v_bal where id = v_uid;
    if (select coins from public.profiles where id = v_uid) is distinct from v_bal then
      raise exception 'coin_write_failed';
    end if;
    insert into public.coin_transactions(user_id, amount, kind, ref, reason, balance_after, actor_id)
      values (v_uid, -v_price, 'joker_shop', 'duel:'||p_match||':'||p_index||':'||p_kind, 'joker:'||p_kind||' (1v1)', v_bal, v_uid);
    v_newbal := v_bal;
  end if;

  insert into public.duel_joker_uses(match_id, user_id, kind, q_index)
    values (p_match, v_uid, p_kind, p_index)
    on conflict (match_id, user_id, kind, q_index) do nothing;

  return jsonb_build_object('ok', true, 'kind', p_kind, 'new_balance', v_newbal, 'price', v_price);
end $$;
grant execute on function public.duel_joker(text,text,int) to authenticated;

-- Güncellenmiş refund_joker ('answer' + match_joker_uses destekli)
create or replace function public.refund_joker(p_match text, p_kind text, p_index int)
returns jsonb language plpgsql security definer set search_path = public as $$
declare
  v_uid uuid := auth.uid();
  v_has boolean := false;
begin
  perform set_config('yks.coin_rpc', 'on', true);
  if v_uid is null then raise exception 'auth_required'; end if;
  if p_kind not in ('5050','time','phone','hint','double','answer') then raise exception 'invalid_kind'; end if;

  select (
    exists(select 1 from public.duel_joker_uses where match_id = p_match and user_id = v_uid and kind = p_kind and q_index = p_index)
    or exists(select 1 from public.match_joker_uses where match_id = p_match and user_id = v_uid and kind = p_kind and q_index = p_index)
  ) into v_has;

  if not v_has then
    return jsonb_build_object('ok', false, 'reason', 'no_record');
  end if;

  insert into public.user_joker_inventory(user_id, kind, qty) values (v_uid, p_kind, 1)
    on conflict (user_id, kind) do update set qty = public.user_joker_inventory.qty + 1, updated_at = now();
  perform public.audit_log('joker_refund', v_uid, p_match||':'||p_kind||':'||p_index);
  return jsonb_build_object('ok', true, 'kind', p_kind);
end $$;
grant execute on function public.refund_joker(text,text,int) to authenticated;

-- ---------- 2) Gerçek Sunucu Taraflı Joker Çözümleyici (use_match_joker) ----------
-- Bot, 1v1 düello ve 4 kişilik/hayatta kalma/özel oda için ortak çalışır:
-- - Önce aynı maç+soru tekrarını ve sorunun doğrulanabilirliğini kontrol eder (başarısızsa coin/hak DÜŞMEZ).
-- - Envanterde hak varsa envanterden, yoksa profilden atomik coin düşer.
-- - 50:50: sunucuda doğru şık dışından 2 yanlış şık indeksini seçer, doğru cevabı sızdırmaz.
-- - Doğru Cevap: doğru şık indeksini + açıklamasını döner.
-- - İpucu: sorunun konusu/açıklamasından spoiler'sız ipucu + 1 yanlış şık elemesi döner.
-- - +Süre: sunucuda mümkünse süreyi uzatır ve 15 sn ek süre döner.
create or replace function public.use_match_joker(
  p_mode text,
  p_match text,
  p_index int,
  p_kind text,
  p_body text default null
)
returns jsonb language plpgsql security definer set search_path = public as $$
declare
  v_uid uuid := auth.uid();
  v_used boolean := false;
  v_price bigint;
  v_qty int;
  v_bal bigint;
  v_newbal bigint;
  v_used_inv boolean := false;

  v_body_col text;
  v_ans_col text;
  v_subj_col text;
  v_topic_col text;
  v_diff_col text;
  v_expl_col text;

  v_norm_body text;
  v_correct int := null;
  v_subj text := '';
  v_topic text := '';
  v_diff text := '';
  v_expl text := '';

  v_wrongs int[] := '{}';
  v_hidden int[] := '{}';
  v_elim_one int := null;
  v_hint text := '';
  v_clean_expl text := '';
  v_added_sec int := 15;
  v_tbl text;
  v_sql text;
begin
  perform set_config('yks.coin_rpc', 'on', true);
  if v_uid is null then raise exception 'auth_required'; end if;
  if p_mode not in ('bot','duel','group') then raise exception 'invalid_mode'; end if;
  if p_kind not in ('5050','time','hint','answer') then raise exception 'invalid_kind'; end if;
  if p_match is null or btrim(p_match) = '' or p_index is null or p_index < 0 then
    raise exception 'invalid_match';
  end if;

  -- Aynı maç + soruda aynı joker 2. kez engeli (ücret kesilmeden önce)
  select (
    exists(
      select 1 from public.match_joker_uses
      where mode = p_mode and match_id = p_match and user_id = v_uid and kind = p_kind and q_index = p_index
    )
    or (
      p_mode = 'duel' and exists(
        select 1 from public.duel_joker_uses
        where match_id = p_match and user_id = v_uid and kind = p_kind and q_index = p_index
      )
    )
  ) into v_used;

  if v_used then
    return jsonb_build_object('ok', false, 'reason', 'already_used_this_question');
  end if;

  -- questions tablosu kolon adlarını dinamik keşfet
  select column_name into v_body_col
  from information_schema.columns
  where table_schema = 'public' and table_name = 'questions'
    and column_name in ('body','question','text','prompt','soru')
  order by case column_name when 'body' then 1 when 'question' then 2 when 'text' then 3 else 4 end
  limit 1;

  select column_name into v_ans_col
  from information_schema.columns
  where table_schema = 'public' and table_name = 'questions'
    and column_name in ('correct_index','correct','answer_index','answer','right_index')
  order by case column_name when 'correct_index' then 1 when 'correct' then 2 when 'answer_index' then 3 else 4 end
  limit 1;

  select column_name into v_subj_col
  from information_schema.columns
  where table_schema = 'public' and table_name = 'questions' and column_name = 'subject' limit 1;

  select column_name into v_topic_col
  from information_schema.columns
  where table_schema = 'public' and table_name = 'questions' and column_name = 'topic' limit 1;

  select column_name into v_diff_col
  from information_schema.columns
  where table_schema = 'public' and table_name = 'questions' and column_name = 'difficulty' limit 1;

  select column_name into v_expl_col
  from information_schema.columns
  where table_schema = 'public' and table_name = 'questions' and column_name = 'explanation' limit 1;

  -- Soruyu sunucuda çöz (önce p_body ile tam / normalize eşleşme)
  if p_body is not null and btrim(p_body) <> '' and v_body_col is not null and v_ans_col is not null then
    v_norm_body := regexp_replace(lower(btrim(p_body)), '\s+', ' ', 'g');
    v_sql := format(
      'select (case upper(btrim((%I)::text)) when ''A'' then 0 when ''B'' then 1 when ''C'' then 2 when ''D'' then 3 else (%I)::int end), %s, %s, %s, %s
       from public.questions
       where regexp_replace(lower(btrim(%I)), ''\s+'', '' '', ''g'') = $1
       limit 1',
      v_ans_col,
      v_ans_col,
      case when v_subj_col is not null then format('coalesce(%I::text, '''')', v_subj_col) else '''''' end,
      case when v_topic_col is not null then format('coalesce(%I::text, '''')', v_topic_col) else '''''' end,
      case when v_diff_col is not null then format('coalesce(%I::text, '''')', v_diff_col) else '''''' end,
      case when v_expl_col is not null then format('coalesce(%I::text, '''')', v_expl_col) else '''''' end,
      v_body_col
    );
    execute v_sql into v_correct, v_subj, v_topic, v_diff, v_expl using v_norm_body;
  end if;

  if p_kind in ('5050','answer') and (v_correct is null or v_correct < 0 or v_correct > 3) then
    return jsonb_build_object('ok', false, 'reason', 'question_not_found');
  end if;

  -- Fiyat & bakiye / envanter düşümü (yalnız doğrulama geçerse)
  v_price := coalesce(
    ((select value_json from public.app_config where key = 'joker_prices')->>p_kind)::bigint,
    case p_kind when 'hint' then 10 when '5050' then 15 when 'time' then 20 when 'answer' then 30 else 20 end
  );

  select qty into v_qty from public.user_joker_inventory where user_id = v_uid and kind = p_kind for update;
  if v_qty is not null and v_qty > 0 then
    update public.user_joker_inventory set qty = qty - 1, updated_at = now()
      where user_id = v_uid and kind = p_kind;
    v_used_inv := true;
    v_newbal := (select coins from public.profiles where id = v_uid);
  else
    select coins into v_bal from public.profiles where id = v_uid for update;
    if v_bal is null then raise exception 'no_user'; end if;
    if v_bal < v_price then raise exception 'insufficient_coins'; end if;
    v_bal := v_bal - v_price;
    update public.profiles set coins = v_bal where id = v_uid;
    if (select coins from public.profiles where id = v_uid) is distinct from v_bal then
      raise exception 'coin_write_failed';
    end if;
    insert into public.coin_transactions(user_id, amount, kind, ref, reason, balance_after, actor_id)
      values (
        v_uid, -v_price, 'joker_shop',
        p_mode||':'||p_match||':'||p_index||':'||p_kind,
        'joker:'||p_kind||' ('||p_mode||')',
        v_bal, v_uid
      )
      on conflict (user_id, kind, ref) where ref is not null do nothing;
    v_newbal := v_bal;
  end if;

  insert into public.match_joker_uses(mode, match_id, user_id, kind, q_index)
    values (p_mode, p_match, v_uid, p_kind, p_index)
    on conflict (mode, match_id, user_id, kind, q_index) do nothing;

  if p_mode = 'duel' and to_regclass('public.duel_joker_uses') is not null then
    begin
      insert into public.duel_joker_uses(match_id, user_id, kind, q_index)
        values (p_match, v_uid, p_kind, p_index)
        on conflict (match_id, user_id, kind, q_index) do nothing;
    exception when others then null;
    end;
  end if;

  -- +Süre: sunucu maç tablosundaki aktif soru başlangıcını/bitişini mümkünse 15 sn ileri taşı
  if p_kind = 'time' then
    v_tbl := case p_mode
      when 'bot' then 'matches'
      when 'duel' then 'duel_matches'
      when 'group' then 'g_matches'
      else null
    end;
    if v_tbl is not null and to_regclass('public.'||v_tbl) is not null then
      begin
        if exists (
          select 1 from information_schema.columns
          where table_schema = 'public' and table_name = v_tbl and column_name = 'q_started_at'
        ) then
          execute format(
            'update public.%I set q_started_at = coalesce(q_started_at, now()) + interval ''15 seconds'' where id::text = $1',
            v_tbl
          ) using p_match;
        elsif exists (
          select 1 from information_schema.columns
          where table_schema = 'public' and table_name = v_tbl and column_name = 'question_started_at'
        ) then
          execute format(
            'update public.%I set question_started_at = coalesce(question_started_at, now()) + interval ''15 seconds'' where id::text = $1',
            v_tbl
          ) using p_match;
        elsif exists (
          select 1 from information_schema.columns
          where table_schema = 'public' and table_name = v_tbl and column_name = 'deadline'
        ) then
          execute format(
            'update public.%I set deadline = coalesce(deadline, now()) + interval ''15 seconds'' where id::text = $1',
            v_tbl
          ) using p_match;
        end if;
      exception when others then null;
      end;
    end if;

    return jsonb_build_object(
      'ok', true,
      'kind', 'time',
      'added_sec', v_added_sec,
      'used_inventory', v_used_inv,
      'new_balance', v_newbal
    );
  end if;

  -- 50:50: doğru şık dışından rastgele 2 yanlış şık döndür
  if p_kind = '5050' then
    select array_agg(i order by random()) into v_wrongs
    from unnest(array[0,1,2,3]) as i
    where i <> v_correct;
    v_hidden := v_wrongs[1:2];
    return jsonb_build_object(
      'ok', true,
      'kind', '5050',
      'hidden', to_jsonb(v_hidden),
      'used_inventory', v_used_inv,
      'new_balance', v_newbal
    );
  end if;

  -- Doğru Cevap: doğru şıkkı ve açıklamayı döndür
  if p_kind = 'answer' then
    return jsonb_build_object(
      'ok', true,
      'kind', 'answer',
      'correct_index', v_correct,
      'explanation', nullif(v_expl, ''),
      'used_inventory', v_used_inv,
      'new_balance', v_newbal
    );
  end if;

  -- İpucu: spoiler içermeyen kavramsal ipucu + 1 yanlış şık elemesi
  if v_correct is not null and v_correct between 0 and 3 then
    select i into v_elim_one
    from unnest(array[0,1,2,3]) as i
    where i <> v_correct
    order by random()
    limit 1;
  end if;

  if v_expl <> '' then
    v_clean_expl := regexp_replace(v_expl, '(?i)(doğru\s*cevap|cevap)\s*[:\-]?\s*[A-D]\)?', '', 'g');
    v_clean_expl := regexp_replace(v_clean_expl, '\m[A-D]\)\s*', '', 'g');
    v_clean_expl := btrim(regexp_replace(v_clean_expl, '\s+', ' ', 'g'));
  end if;

  v_hint := concat_ws(' · ',
    case when v_subj <> '' then 'Ders: '||v_subj end,
    case when v_topic <> '' then 'Konu: '||v_topic end,
    case when v_clean_expl <> '' then 'Yol Gösterici: '||left(v_clean_expl, 220) end
  );
  if v_hint = '' then
    v_hint := 'Sorudaki anahtar kavramı ve birimleri kontrol et.';
  end if;
  if v_elim_one is not null then
    v_hint := v_hint || ' · Ayrıca ' || substr('ABCD', v_elim_one + 1, 1) || ' şıkkı elendi.';
  end if;

  return jsonb_build_object(
    'ok', true,
    'kind', 'hint',
    'hint', v_hint,
    'elim_one', v_elim_one,
    'used_inventory', v_used_inv,
    'new_balance', v_newbal
  );
end $$;
grant execute on function public.use_match_joker(text,text,int,text,text) to authenticated;

-- ---------- 3) Yarışmalara 120+ Yeni, Doğrulanmış YKS Sorusu Ekle ----------
-- Şema adaptif blok: questions tablosundaki kolon isimlerini ve options tipini
-- (jsonb / text[]) otomatik algılar; aynı metinli soru zaten varsa atlar.
do $$
declare
  v_body_col text;
  v_opts_col text;
  v_opts_type text;
  v_ans_col text;
  v_ans_type text;
  v_has_exam boolean;
  v_has_subj boolean;
  v_diff_type text;
  v_has_expl boolean;
  v_has_topic boolean;
  v_has_active boolean;
  v_q jsonb;
  v_arr jsonb;
  v_exists boolean;
  v_inserted int := 0;
  v_cols text[];
  v_vals text[];
  v_idx int;
  v_opts_txt text[];
begin
  if to_regclass('public.questions') is null then
    raise notice 'public.questions tablosu bulunamadı; soru ekleme atlandı.';
    return;
  end if;

  select column_name into v_body_col
  from information_schema.columns
  where table_schema='public' and table_name='questions'
    and column_name in ('body','question','text','prompt','soru')
  order by case column_name when 'body' then 1 when 'question' then 2 when 'text' then 3 else 4 end
  limit 1;

  select column_name, data_type into v_opts_col, v_opts_type
  from information_schema.columns
  where table_schema='public' and table_name='questions'
    and column_name in ('options','choices','secenekler')
  limit 1;

  select column_name, data_type into v_ans_col, v_ans_type
  from information_schema.columns
  where table_schema='public' and table_name='questions'
    and column_name in ('correct_index','correct','answer_index','answer','right_index')
  order by case column_name when 'correct_index' then 1 when 'correct' then 2 when 'answer_index' then 3 else 4 end
  limit 1;

  if v_body_col is null or v_opts_col is null or v_ans_col is null then
    raise notice 'public.questions beklenen kolonlara sahip değil (%, %, %).', v_body_col, v_opts_col, v_ans_col;
    return;
  end if;

  select exists(select 1 from information_schema.columns where table_schema='public' and table_name='questions' and column_name='exam') into v_has_exam;
  select exists(select 1 from information_schema.columns where table_schema='public' and table_name='questions' and column_name='subject') into v_has_subj;
  select data_type into v_diff_type from information_schema.columns where table_schema='public' and table_name='questions' and column_name='difficulty' limit 1;
  select exists(select 1 from information_schema.columns where table_schema='public' and table_name='questions' and column_name='explanation') into v_has_expl;
  select exists(select 1 from information_schema.columns where table_schema='public' and table_name='questions' and column_name='topic') into v_has_topic;
  select exists(select 1 from information_schema.columns where table_schema='public' and table_name='questions' and column_name='is_active') into v_has_active;

  v_arr := $QUESTIONS$[
  {"exam":"TYT","subject":"Türkçe","difficulty":"kolay","topic":"Ses Bilgisi","body":"Aşağıdaki sözcüklerin hangisinde ünsüz yumuşamasına uğramış bir sözcük vardır?","options":["Kitabı","Sertlik","Koştu","Defter"],"correct_index":0,"explanation":"'kitap + ı' ekini alırken p ünsüzü b'ye yumuşayarak 'kitabı' olur."},
  {"exam":"TYT","subject":"Türkçe","difficulty":"orta","topic":"Ses Bilgisi","body":"'Aklım hep o köyde kaldı.' cümlesinde altı çizili sözcüklerden 'aklım' kelimesinde hangi ses olayı vardır?","options":["Ünsüz türemesi","Ünlü düşmesi","Ünsüz benzeşmesi","Ünlü daralması"],"correct_index":1,"explanation":"'akıl + ım' birleşirken ikinci hecedeki dar ünlü düşer ve 'aklım' olur."},
  {"exam":"TYT","subject":"Türkçe","difficulty":"orta","topic":"Yazım Kuralları","body":"Aşağıdaki cümlelerin hangisinde 'ki' nin yazımıyla ilgili bir yanlışlık yapılmıştır?","options":["Sen ki bu işi başarırsın.","Evdeki hesap çarşıya uymadı.","Baktım ki kimse gelmemiş.","Sabah ki toplantı ertelendi."],"correct_index":3,"explanation":"Sıfat yapan -ki eki sözcüğe bitişik yazılır: 'sabahki toplantı' olmalıdır."},
  {"exam":"TYT","subject":"Türkçe","difficulty":"kolay","topic":"Yazım Kuralları","body":"Aşağıdaki birleşik sözcüklerden hangisinin yazımı doğrudur?","options":["Herkez","Bir çok","Hiçbir şey","Yanlız"],"correct_index":2,"explanation":"'şey' sözcüğü her zaman ayrı yazılır; doğru yazım 'hiçbir şey'dir."},
  {"exam":"TYT","subject":"Türkçe","difficulty":"orta","topic":"Noktalama İşaretleri","body":"Sıralı cümleleri birbirinden ayırmak için, öğeleri arasında virgül bulunan cümlelerde hangi noktalama işareti kullanılır?","options":["İki nokta","Noktalı virgül","Üç nokta","Kısa çizgi"],"correct_index":1,"explanation":"İçinde virgül bulunan sıralı cümleleri ayırmada noktalı virgül (;) kullanılır."},
  {"exam":"TYT","subject":"Türkçe","difficulty":"orta","topic":"Sözcükte Yapı","body":"Aşağıdaki sözcüklerden hangisi yapıca birleşik bir sözcüktür?","options":["Bilgisayar","Kitaplık","Güzellik","Yazarlar"],"correct_index":0,"explanation":"'bilgi + sayar' iki sözcüğün birleşmesiyle oluşmuş birleşik sözcüktür."},
  {"exam":"TYT","subject":"Türkçe","difficulty":"orta","topic":"Fiilimsiler","body":"'Çalışan öğrenciler sınavda başarılı oldu.' cümlesindeki 'çalışan' sözcüğü hangi tür fiilimsidir?","options":["İsim-fiil","Sıfat-fiil","Zarf-fiil","Çekimli fiil"],"correct_index":1,"explanation":"'-an/-en' ekiyle türeyip ismi nitelediği için sıfat-fiildir (ortaç)."},
  {"exam":"TYT","subject":"Türkçe","difficulty":"zor","topic":"Cümlenin Ögeleri","body":"'Dün akşam okulun bahçesinde eski arkadaşımla karşılaştım.' cümlesinde yüklemden önce gelen 'eski arkadaşımla' söz öbeği hangi ögedir?","options":["Belirtili nesne","Dolaylı tümleç","Zarf tümleci","Özne"],"correct_index":2,"explanation":"'kiminle?' sorusuna yanıt veren edat/birliktelik öbeği zarf tümleci olarak değerlendirilir."},
  {"exam":"TYT","subject":"Türkçe","difficulty":"orta","topic":"Anlatım Bozukluğu","body":"'Yaklaşık olarak tam beş yıldır bu şehirde yaşıyorum.' cümlesindeki anlatım bozukluğunun sebebi nedir?","options":["Özne-yüklem uyumsuzluğu","Çelişen sözcüklerin bir arada kullanılması","Tamlayan eksikliği","Yanlış deyim kullanımı"],"correct_index":1,"explanation":"'yaklaşık' (tahmin) ile 'tam' (kesinlik) anlamca çelişmektedir."},
  {"exam":"TYT","subject":"Türkçe","difficulty":"kolay","topic":"Söz Sanatları","body":"'Rüzgâr gece boyunca pencereye fısıldadı.' dizesindeki söz sanatı aşağıdakilerden hangisidir?","options":["Teşhis (Kişileştirme)","Telmih","Tezat","Kinaye"],"correct_index":0,"explanation":"İnsana özgü 'fısıldamak' özelliği cansız varlık rüzgâra verilmiştir."},
  {"exam":"AYT","subject":"Türkçe","difficulty":"orta","topic":"Divan Edebiyatı","body":"Aşağıdakilerden hangisi Divan edebiyatında beyitlerle kurulan nazım biçimlerinden biri değildir?","options":["Gazel","Kaside","Mesnevi","Rubai"],"correct_index":3,"explanation":"Rubai 4 dizeden (bent) oluşur; gazel, kaside ve mesnevi beyit nazım birimini kullanır."},
  {"exam":"AYT","subject":"Türkçe","difficulty":"orta","topic":"Geçiş Dönemi Eserleri","body":"Türk edebiyatının ilk siyasetnamesi ve mesnevi biçiminde yazılmış ilk eseri aşağıdakilerden hangisidir?","options":["Kutadgu Bilig","Divanü Lugati't-Türk","Atabetü'l-Hakayık","Divan-ı Hikmet"],"correct_index":0,"explanation":"Yusuf Has Hacip'in yazdığı Kutadgu Bilig, Türk-İslam edebiyatının ilk siyasetname örneğidir."},
  {"exam":"AYT","subject":"Türkçe","difficulty":"zor","topic":"Tanzimat Edebiyatı","body":"Türk edebiyatında ilk yerli roman kabul edilen 'Taaşşuk-ı Talat ve Fitnat' hangi yazarımıza aittir?","options":["Namık Kemal","Şemsettin Sami","Recaizade Mahmut Ekrem","Ahmet Mithat Efendi"],"correct_index":1,"explanation":"Şemsettin Sami 1872'de ilk yerli roman olan Taaşşuk-ı Talat ve Fitnat'ı yazmıştır."},
  {"exam":"AYT","subject":"Türkçe","difficulty":"orta","topic":"Cumhuriyet Dönemi","body":"'Garip (I. Yeni)' akımının kurucuları arasında aşağıdakilerden hangisi yer almaz?","options":["Orhan Veli Kanık","Melih Cevdet Anday","Oktay Rifat Horozcu","Cemal Süreya"],"correct_index":3,"explanation":"Cemal Süreya II. Yeni akımının önde gelen şairidir; Garip üçlüsü Orhan Veli, Melih Cevdet ve Oktay Rifat'tır."},

  {"exam":"TYT","subject":"Matematik","difficulty":"kolay","topic":"Bölünebilme","body":"Dört basamaklı 4a2b sayısı hem 5'e hem 9'a kalansız bölünebildiğine göre, a'nın alabileceği en büyük değer kaçtır?","options":["7","8","9","6"],"correct_index":0,"explanation":"5'e bölünmesi için b=0 veya b=5 olur. b=0 iken 4+a+2+0=6+a -> a=3. b=5 iken 4+a+2+5=11+a -> a=7. En büyük a=7."},
  {"exam":"TYT","subject":"Matematik","difficulty":"kolay","topic":"Temel Kavramlar","body":"Ardışık 5 tek tam sayının toplamı 85 olduğuna göre, bu sayıların en büyüğü kaçtır?","options":["19","21","23","25"],"correct_index":1,"explanation":"Ortanca sayı 85/5 = 17'dir. Tek sayılar: 13, 15, 17, 19, 21. En büyüğü 21'dir."},
  {"exam":"TYT","subject":"Matematik","difficulty":"orta","topic":"EBOB-EKOK","body":"EBOB(24, 36) + EKOK(12, 18) toplamı kaçtır?","options":["42","48","54","60"],"correct_index":1,"explanation":"EBOB(24,36) = 12 ve EKOK(12,18) = 36'dır. Toplam 12 + 36 = 48 olur."},
  {"exam":"TYT","subject":"Matematik","difficulty":"kolay","topic":"Rasyonel Sayılar","body":"0,3 devirli ondalık sayısı (0,333...) ile 0,6 devirli ondalık sayısının (0,666...) toplamı kaçtır?","options":["0,9","1","1,1","9/10"],"correct_index":1,"explanation":"3/9 + 6/9 = 9/9 = 1."},
  {"exam":"TYT","subject":"Matematik","difficulty":"orta","topic":"Mutlak Değer","body":"|2x - 6| = 8 denklemini sağlayan x değerlerinin toplamı kaçtır?","options":["3","6","7","-1"],"correct_index":1,"explanation":"2x - 6 = 8 ise x = 7; 2x - 6 = -8 ise x = -1. Toplamları 7 + (-1) = 6."},
  {"exam":"TYT","subject":"Matematik","difficulty":"orta","topic":"Üslü Sayılar","body":"2^x = 5 olduğuna göre, 8^x + 4^x ifadesinin değeri kaçtır?","options":["125","150","135","100"],"correct_index":1,"explanation":"8^x = (2^x)^3 = 125; 4^x = (2^x)^2 = 25. Toplam 125 + 25 = 150."},
  {"exam":"TYT","subject":"Matematik","difficulty":"kolay","topic":"Köklü Sayılar","body":"√75 + √27 - √12 işleminin sonucu kaçtır?","options":["4√3","5√3","6√3","8√3"],"correct_index":2,"explanation":"5√3 + 3√3 - 2√3 = 6√3."},
  {"exam":"TYT","subject":"Matematik","difficulty":"orta","topic":"Çarpanlara Ayırma","body":"x - y = 5 ve x·y = 6 olduğuna göre, x² + y² kaçtır?","options":["31","37","25","13"],"correct_index":1,"explanation":"(x-y)² = x² - 2xy + y² => 25 = x² + y² - 12 => x² + y² = 37."},
  {"exam":"TYT","subject":"Matematik","difficulty":"orta","topic":"Yüzde Problemleri","body":"%20 kârla 360 TL'ye satılan bir ürünün maliyet fiyatı kaç TL'dir?","options":["280","300","310","320"],"correct_index":1,"explanation":"120/100 · M = 360 => M = 300 TL."},
  {"exam":"TYT","subject":"Matematik","difficulty":"orta","topic":"Hareket Problemleri","body":"Saatteki hızları 70 km ve 90 km olan iki araç aynı noktadan zıt yönlere doğru 3 saat hareket ederse aralarındaki mesafe kaç km olur?","options":["420","450","480","510"],"correct_index":2,"explanation":"Zıt yönde hızlar toplanır: (70 + 90) · 3 = 160 · 3 = 480 km."},
  {"exam":"TYT","subject":"Matematik","difficulty":"orta","topic":"Fonksiyonlar","body":"f(2x - 1) = 4x + 5 olduğuna göre f(3) kaçtır?","options":["11","13","15","17"],"correct_index":1,"explanation":"2x - 1 = 3 için x = 2 olur. f(3) = 4(2) + 5 = 13."},
  {"exam":"TYT","subject":"Matematik","difficulty":"orta","topic":"Permütasyon-Kombinasyon","body":"6 kişilik bir gruptan 2 kişilik bir temsilci heyeti kaç farklı şekilde seçilebilir?","options":["12","15","30","36"],"correct_index":1,"explanation":"C(6,2) = (6·5)/2 = 15 farklı seçim yapılır."},
  {"exam":"TYT","subject":"Matematik","difficulty":"orta","topic":"Olasılık","body":"İki zar birlikte atıldığında üst yüze gelen sayıların toplamının 7 olma olasılığı kaçtır?","options":["1/12","1/9","1/6","1/4"],"correct_index":2,"explanation":"Toplam 36 durumdan (1,6),(2,5),(3,4),(4,3),(5,2),(6,1) olmak üzere 6'sının toplamı 7'dir: 6/36 = 1/6."},
  {"exam":"AYT","subject":"Matematik","difficulty":"orta","topic":"Polinomlar","body":"P(x) = x³ - 2x² + ax + 4 polinomunun (x - 2) ile bölümünden kalan 10 olduğuna göre a kaçtır?","options":["2","3","4","5"],"correct_index":1,"explanation":"P(2) = 8 - 8 + 2a + 4 = 10 => 2a = 6 => a = 3."},
  {"exam":"AYT","subject":"Matematik","difficulty":"orta","topic":"Logaritma","body":"log₂(16) + log₃(27) - log₅(25) işleminin sonucu kaçtır?","options":["4","5","6","7"],"correct_index":1,"explanation":"4 + 3 - 2 = 5."},
  {"exam":"AYT","subject":"Matematik","difficulty":"orta","topic":"Diziler","body":"İlk terimi 3, ortak farkı 4 olan bir aritmetik dizinin 10. terimi kaçtır?","options":["35","39","41","43"],"correct_index":1,"explanation":"a₁₀ = a₁ + 9d = 3 + 9·4 = 39."},
  {"exam":"AYT","subject":"Matematik","difficulty":"orta","topic":"Trigonometri","body":"sin(30°)·cos(60°) + cos(30°)·sin(60°) ifadesinin değeri kaçtır?","options":["1/2","√3/2","1","√2/2"],"correct_index":2,"explanation":"sin(a+b) formülünden sin(30°+60°) = sin(90°) = 1."},
  {"exam":"AYT","subject":"Matematik","difficulty":"zor","topic":"Limit","body":"lim(x → 3) (x² - 9) / (x - 3) limitinin değeri kaçtır?","options":["0","3","6","Tanımsız"],"correct_index":2,"explanation":"(x-3)(x+3)/(x-3) sadeleşir; x→3 için 3 + 3 = 6."},
  {"exam":"AYT","subject":"Matematik","difficulty":"orta","topic":"Türev","body":"f(x) = x³ - 6x² + 9x + 2 fonksiyonunun yerel ekstremum noktalarının apsisleri toplamı kaçtır?","options":["2","3","4","6"],"correct_index":2,"explanation":"f'(x) = 3x² - 12x + 9 = 0 => x² - 4x + 3 = 0 => kökler toplamı = 4."},
  {"exam":"AYT","subject":"Matematik","difficulty":"zor","topic":"İntegral","body":"∫₀² (3x² + 2x) dx belirli integralinin değeri kaçtır?","options":["8","10","12","14"],"correct_index":2,"explanation":"Ters türev [x³ + x²]₀² = (8 + 4) - 0 = 12."},

  {"exam":"TYT","subject":"Geometri","difficulty":"kolay","topic":"Üçgende Açılar","body":"İkizkenar bir üçgenin tepe açısı 40° olduğuna göre, taban açılarından her biri kaç derecedir?","options":["50°","60°","70°","80°"],"correct_index":2,"explanation":"(180 - 40) / 2 = 70°."},
  {"exam":"TYT","subject":"Geometri","difficulty":"kolay","topic":"Dik Üçgen","body":"Dik kenarları 5 cm ve 12 cm olan bir dik üçgenin hipotenüs uzunluğu kaç cm'dir?","options":["13","15","17","14"],"correct_index":0,"explanation":"5-12-13 özel dik üçgenidir (√(25+144)=13)."},
  {"exam":"TYT","subject":"Geometri","difficulty":"orta","topic":"Özel Üçgenler","body":"Bir dik üçgende hipotenüs 10 cm ve bir dar açı 30° ise 30°'lik açının karşısındaki kenar kaç cm'dir?","options":["5","5√2","5√3","10√3"],"correct_index":0,"explanation":"30-60-90 üçgeninde 30° karşısı hipotenüsün yarısıdır: 10/2 = 5 cm."},
  {"exam":"TYT","subject":"Geometri","difficulty":"orta","topic":"Kenarortay","body":"Bir dik üçgende hipotenüse ait kenarortay uzunluğu 6 cm ise hipotenüs kaç cm'dir?","options":["6","9","12","18"],"correct_index":2,"explanation":"Muhteşem üçlü kuralına göre hipotenüs kenarortayın 2 katıdır: 12 cm."},
  {"exam":"TYT","subject":"Geometri","difficulty":"orta","topic":"Benzerlik","body":"Benzer iki üçgenin benzerlik oranı 2/3 ise alanları oranı kaçtır?","options":["2/3","4/9","8/27","1/3"],"correct_index":1,"explanation":"Benzer üçgenlerde alan oranı benzerlik oranının karesine eşittir: (2/3)² = 4/9."},
  {"exam":"TYT","subject":"Geometri","difficulty":"kolay","topic":"Çokgenler","body":"Dış açılarından biri 45° olan düzgün çokgen kaç kenarlıdır?","options":["6","8","9","10"],"correct_index":1,"explanation":"Düzgün çokgende kenar sayısı n = 360° / dış açı = 360 / 45 = 8."},
  {"exam":"TYT","subject":"Geometri","difficulty":"orta","topic":"Çemberde Açı","body":"Aynı yayı gören bir merkez açı 80° ise bu yayı gören çevre açı kaç derecedir?","options":["40°","80°","160°","20°"],"correct_index":0,"explanation":"Çevre açının ölçüsü gördüğü yayın (dolayısıyla merkez açının) yarısıdır: 40°."},
  {"exam":"TYT","subject":"Geometri","difficulty":"orta","topic":"Dairede Alan","body":"Yarıçapı 6 cm olan bir dairenin alanı kaç π cm²'dir?","options":["12π","24π","36π","18π"],"correct_index":2,"explanation":"Alan = π·r² = π·6² = 36π cm²."},
  {"exam":"TYT","subject":"Geometri","difficulty":"orta","topic":"Katı Cisimler","body":"Taban alanı 12 cm² ve yüksekliği 5 cm olan bir dik prizmanın hacmi kaç cm³'tür?","options":["20","30","60","45"],"correct_index":2,"explanation":"Prizma hacmi = Taban Alanı × Yükseklik = 12 × 5 = 60 cm³."},
  {"exam":"AYT","subject":"Geometri","difficulty":"orta","topic":"Noktanın Analitiği","body":"Analitik düzlemde A(1, 2) ve B(4, 6) noktaları arasındaki uzaklık kaç birimdir?","options":["3","4","5","7"],"correct_index":2,"explanation":"√((4-1)² + (6-2)²) = √(9 + 16) = 5 birim."},
  {"exam":"AYT","subject":"Geometri","difficulty":"orta","topic":"Doğrunun Analitiği","body":"2x + 3y - 6 = 0 doğrusuna dik olan bir doğrunun eğimi kaçtır?","options":["-2/3","2/3","3/2","-3/2"],"correct_index":2,"explanation":"Verilen doğrunun eğimi m₁ = -2/3. Dik doğrular için m₁·m₂ = -1 olduğundan m₂ = 3/2."},
  {"exam":"AYT","subject":"Geometri","difficulty":"zor","topic":"Çemberin Analitiği","body":"(x - 3)² + (y + 2)² = 25 denklemi verilen çemberin merkezi ve yarıçapı aşağıdakilerden hangisidir?","options":["M(3, -2), r = 5","M(-3, 2), r = 5","M(3, -2), r = 25","M(-3, -2), r = 5"],"correct_index":0,"explanation":"(x-a)²+(y-b)²=r² formunda merkez (a,b)=(3,-2) ve yarıçap √25=5 olur."},

  {"exam":"TYT","subject":"Fizik","difficulty":"kolay","topic":"Fizik Bilimi","body":"Aşağıdakilerden hangisi SI birim sistemindeki 7 temel büyüklükten biri değildir?","options":["Kütle","Zaman","Kuvvet","Sıcaklık"],"correct_index":2,"explanation":"Kuvvet türetilmiş bir büyüklüktür (F=m·a); temel büyüklükler kütle, uzunluk, zaman, akım, sıcaklık, madde miktarı ve ışık şiddetidir."},
  {"exam":"TYT","subject":"Fizik","difficulty":"kolay","topic":"Madde ve Özellikleri","body":"Kütlesi 200 g ve hacmi 50 cm³ olan homojen bir cismin özkütlesi kaç g/cm³'tür?","options":["2","4","8","0,25"],"correct_index":1,"explanation":"d = m / V = 200 / 50 = 4 g/cm³."},
  {"exam":"TYT","subject":"Fizik","difficulty":"orta","topic":"Doğrusal Hareket","body":"Durgun halden 4 m/s² sabit ivme ile hızlanan bir araç 5 saniye sonra kaç m/s hıza ulaşır?","options":["9","16","20","25"],"correct_index":2,"explanation":"v = v₀ + a·t = 0 + 4·5 = 20 m/s."},
  {"exam":"TYT","subject":"Fizik","difficulty":"orta","topic":"İş, Güç, Enerji","body":"Kütlesi 2 kg olan bir cisim 6 m/s hızla hareket ederken kinetik enerjisi kaç Joule olur?","options":["12","18","36","72"],"correct_index":2,"explanation":"E_k = ½·m·v² = ½ · 2 · 36 = 36 J."},
  {"exam":"TYT","subject":"Fizik","difficulty":"orta","topic":"Basınç","body":"Aynı cins homojen sıvı içinde derinlik 2 katına çıkarılırsa sıvı basıncı nasıl değişir?","options":["Yarıya iner","Değişmez","2 katına çıkar","4 katına çıkar"],"correct_index":2,"explanation":"Sıvı basıncı P = h·d·g olup derinlik (h) ile doğru orantılıdır."},
  {"exam":"TYT","subject":"Fizik","difficulty":"orta","topic":"Kaldırma Kuvveti","body":"Suda yüzen bir cismin özkütlesi için aşağıdakilerden hangisi kesinlikle doğrudur?","options":["Suyunkinden büyüktür","Suyunkine eşittir","Suyunkinden küçüktür","Cismin kütlesine bağlıdır"],"correct_index":2,"explanation":"Sıvıda batan kısmıyla üstte kalarak yüzen cisimlerin özkütlesi sıvının özkütlesinden küçüktür."},
  {"exam":"TYT","subject":"Fizik","difficulty":"kolay","topic":"Elektrik Devreleri","body":"Bir direncin uçları arasındaki potansiyel fark 24 V ve üzerinden geçen akım 4 A ise direnç kaç Ohm'dur?","options":["4","6","20","96"],"correct_index":1,"explanation":"Ohm yasası: R = V / I = 24 / 4 = 6 Ω."},
  {"exam":"TYT","subject":"Fizik","difficulty":"orta","topic":"Optik","body":"Çukur aynanın odağından geçerek aynaya gelen bir ışık ışını nasıl yansır?","options":["Kendi üzerinden geri döner","Asal eksene paralel gider","Tepe noktasından geçer","Merkezden geçer"],"correct_index":1,"explanation":"Odaktan gelen ışın asal eksene paralel yansır."},
  {"exam":"AYT","subject":"Fizik","difficulty":"orta","topic":"Atışlar","body":"Sürtünmesiz ortamda serbest bırakılan bir cisim (g=10 m/s²) 3 saniyede kaç metre düşer?","options":["30","45","60","90"],"correct_index":1,"explanation":"h = ½·g·t² = ½ · 10 · 3² = 45 m."},
  {"exam":"AYT","subject":"Fizik","difficulty":"orta","topic":"Momentum","body":"Kütlesi 3 kg ve hızı 8 m/s olan bir cismin çizgisel momentumunun büyüklüğü kaç kg·m/s'dir?","options":["11","24","32","96"],"correct_index":1,"explanation":"P = m·v = 3 · 8 = 24 kg·m/s."},
  {"exam":"AYT","subject":"Fizik","difficulty":"zor","topic":"Çembersel Hareket","body":"Yarıçapı 2 m olan çembersel yörüngede 4 m/s sabit süratle dönen 3 kg kütleli cisme etkiyen merkezcil kuvvet kaç N'dur?","options":["12","24","36","48"],"correct_index":1,"explanation":"F_m = m·v²/r = 3 · 16 / 2 = 24 N."},
  {"exam":"AYT","subject":"Fizik","difficulty":"orta","topic":"Harmonik Hareket","body":"Basit sarkacın periyodu aşağıdakilerden hangisine bağlıdır?","options":["Sarkaç kütlesine","Sarkaç ipinin uzunluğuna","Genliğin karesine","Hava direnci sabitine"],"correct_index":1,"explanation":"T = 2π√(L/g) olduğundan kütle değil ip boyu (L) ve yer çekimi ivmesi (g) etkilidir."},
  {"exam":"AYT","subject":"Fizik","difficulty":"zor","topic":"Elektromanyetizma","body":"Paralel bağlı 6 Ω ve 3 Ω'luk iki direncin eşdeğer direnci kaç Ohm'dur?","options":["2","4,5","9","18"],"correct_index":0,"explanation":"1/R_eş = 1/6 + 1/3 = 3/6 => R_eş = 2 Ω."},
  {"exam":"AYT","subject":"Fizik","difficulty":"zor","topic":"Fotoelektrik","body":"Fotoelektrik olayda bir metalden elektron koparabilmek için gelen ışığın hangi niceliği metalin eşik değerinden büyük olmalıdır?","options":["Işık şiddeti","Frekansı","Dalga boyu","Hızı"],"correct_index":1,"explanation":"Fotonun enerjisi E = h·f olduğundan frekansı (f) eşik frekansından büyük olmalıdır."},

  {"exam":"TYT","subject":"Kimya","difficulty":"kolay","topic":"Atom Yapısı","body":"Kütle numarası 23 ve nötron sayısı 12 olan nötr bir atomun proton sayısı kaçtır?","options":["11","12","23","35"],"correct_index":0,"explanation":"Kütle numarası = Proton + Nötron => 23 = p + 12 => p = 11."},
  {"exam":"TYT","subject":"Kimya","difficulty":"kolay","topic":"Periyodik Sistem","body":"Elektron dizilimi 2 - 8 - 7 şeklinde olan element periyodik sistemde hangi periyot ve grupta yer alır?","options":["2. periyot 7A","3. periyot 7A","3. periyot 8A","7. periyot 3A"],"correct_index":1,"explanation":"3 katman olduğu için 3. periyot, son katmanda 7 elektron olduğu için 7A grubudur."},
  {"exam":"TYT","subject":"Kimya","difficulty":"orta","topic":"Kimyasal Türler","body":"Aşağıdaki moleküllerden hangisinde molekülleri bir arada tutan baskın etkileşim hidrojen bağıdır?","options":["CH₄","CO₂","H₂O","CCl₄"],"correct_index":2,"explanation":"H atomu F, O veya N atomuna bağlıysa (H₂O gibi) moleküller arası hidrojen bağı oluşur."},
  {"exam":"TYT","subject":"Kimya","difficulty":"orta","topic":"Mol Kavramı","body":"Normal koşullarda (0 °C, 1 atm) 44,8 litre hacim kaplayan N₂ gazı kaç moldür?","options":["0,5","1","2","4"],"correct_index":2,"explanation":"NKA'da 1 mol gaz 22,4 L olduğundan 44,8 / 22,4 = 2 mol."},
  {"exam":"TYT","subject":"Kimya","difficulty":"kolay","topic":"Asit ve Bazlar","body":"25 °C sıcaklıkta pH değeri 11 olan bir sulu çözelti için aşağıdakilerden hangisi doğrudur?","options":["Asidiktir","Nötrdür","Baziktir","Turnusolu kırmızıya çevirir"],"correct_index":2,"explanation":"25 °C'ta pH > 7 olan çözeltiler baziktir."},
  {"exam":"TYT","subject":"Kimya","difficulty":"orta","topic":"Karışımlar","body":"Zeytinyağı - su karışımını bileşenlerine ayırmak için en uygun yöntem hangisidir?","options":["Ayrımsal damıtma","Ayırma hunisi","Süzme","Kristallendirme"],"correct_index":1,"explanation":"Birbiriyle karışmayan farklı özkütleli sıvılar ayırma hunisi ile ayrılır."},
  {"exam":"TYT","subject":"Kimya","difficulty":"orta","topic":"Kimya Kanunları","body":"Bir kimyasal tepkimede tepkimeye girenlerin toplam kütlesinin ürünlerin toplam kütlesine eşit olması hangi kanundur?","options":["Katlı oranlar","Sabit oranlar","Kütlenin korunumu","Birleşen hacimler"],"correct_index":2,"explanation":"Lavoisier tarafından ortaya konan Kütlenin Korunumu Kanunu'dur."},
  {"exam":"AYT","subject":"Kimya","difficulty":"orta","topic":"Gazlar","body":"Sabit sıcaklıkta 2 L hacmindeki 3 atm basınçlı ideal gazın hacmi 6 L yapılırsa basıncı kaç atm olur?","options":["0,5","1","2","9"],"correct_index":1,"explanation":"Boyle yasası: P₁V₁ = P₂V₂ => 3·2 = P₂·6 => P₂ = 1 atm."},
  {"exam":"AYT","subject":"Kimya","difficulty":"orta","topic":"Çözeltiler","body":"400 mL hacmindeki 0,5 M NaCl çözeltisinde kaç mol NaCl çözünmüştür?","options":["0,1","0,2","0,4","2"],"correct_index":1,"explanation":"n = M · V(L) = 0,5 · 0,4 = 0,2 mol."},
  {"exam":"AYT","subject":"Kimya","difficulty":"zor","topic":"Kimyasal Denge","body":"Ekzotermik bir denge tepkimesinde sıcaklık artırılırsa denge hangi yöne kayar ve denge sabiti Kc nasıl değişir?","options":["Ürünlere, Kc artar","Girenlere, Kc azalır","Ürünlere, Kc değişmez","Girenlere, Kc artar"],"correct_index":1,"explanation":"Ekzotermik tepkimede ısı ürünlerdedir; sıcaklık artışı Le Chatelier gereği tepkimeyi girenlere kaydırır ve Kc küçülür."},
  {"exam":"AYT","subject":"Kimya","difficulty":"orta","topic":"Asit-Baz Dengesi","body":"25 °C'ta 0,01 M HCl (kuvvetli asit) sulu çözeltisinin pH değeri kaçtır?","options":["1","2","4","12"],"correct_index":1,"explanation":"[H⁺] = 10⁻² M => pH = -log(10⁻²) = 2."},
  {"exam":"AYT","subject":"Kimya","difficulty":"zor","topic":"Elektrokimya","body":"Galvanik bir pil hücresinde yükseltgenme (elektron verme) olayı hangi elektrotta gerçekleşir?","options":["Katotta","Anotta","Tuz köprüsünde","Voltmetrede"],"correct_index":1,"explanation":"Kimya pillerinde her zaman ANOT'ta yükseltgenme, KATOT'ta indirgenme gerçekleşir."},
  {"exam":"AYT","subject":"Kimya","difficulty":"orta","topic":"Organik Kimya","body":"Alkanların genel formülü aşağıdakilerden hangisidir?","options":["CₙH₂ₙ","CₙH₂ₙ₊₂","CₙH₂ₙ₋₂","CₙHₙ"],"correct_index":1,"explanation":"Doymuş açık zincirli hidrokarbonlar (alkanlar) CₙH₂ₙ₊₂ genel formülüne uyar."},
  {"exam":"AYT","subject":"Kimya","difficulty":"zor","topic":"Hibritleşme","body":"Metan (CH₄) molekülündeki karbon atomunun yaptığı hibritleşme türü nedir?","options":["sp","sp²","sp³","sp³d"],"correct_index":2,"explanation":"Karbon 4 tekli sigma bağı yaptığı için 4 doğrultu → sp³ hibritleşmesi yapar."},

  {"exam":"TYT","subject":"Biyoloji","difficulty":"kolay","topic":"Organik Bileşikler","body":"Proteinlerin yapı taşları aşağıdakilerden hangisidir?","options":["Monosakkaritler","Yağ asitleri","Amino asitler","Nükleotitler"],"correct_index":2,"explanation":"Proteinler peptit bağlarıyla bağlanan amino asitlerden oluşur."},
  {"exam":"TYT","subject":"Biyoloji","difficulty":"kolay","topic":"Hücre Organelleri","body":"Prokaryot ve ökaryot tüm canlı hücrelerde ortak olarak bulunan zarsız organel hangisidir?","options":["Mitokondri","Golgi aygıtı","Ribozom","Lizozom"],"correct_index":2,"explanation":"Protein sentezini sağlayan ribozom, tüm canlı hücrelerde (prokaryot+ökaryot) ortaktır."},
  {"exam":"TYT","subject":"Biyoloji","difficulty":"orta","topic":"Hücre Zarı","body":"Bitki hücresi kendisinden daha derişik (hipertonik) bir ortama konulursa aşağıdakilerden hangisi gerçekleşir?","options":["Su alarak şişer","Plazmolize uğrar (su kaybedip büzülür)","Hemolize uğrayıp patlar","Osmoz durur"],"correct_index":1,"explanation":"Hipertonik ortamda hücre dışarı su verir ve büzülür (plazmoliz)."},
  {"exam":"TYT","subject":"Biyoloji","difficulty":"orta","topic":"Mitoz-Mayoz","body":"Krossing-over (parça değişimi) olayının gerçekleştiği hücre bölünmesi ve evresi aşağıdakilerden hangisidir?","options":["Mitoz - Metafaz","Mayoz I - Profaz I","Mayoz II - Anafaz II","Mitoz - Profaz"],"correct_index":1,"explanation":"Krossing-over, Mayoz I'in Profaz I evresinde homolog kromozomlar arasında olur."},
  {"exam":"TYT","subject":"Biyoloji","difficulty":"orta","topic":"Kalıtım","body":"Heterozigot iki bireyin çaprazlanmasında (Aa × Aa) çekinik fenotipli (aa) birey oluşma olasılığı nedir?","options":["1/2","1/4","3/4","1/8"],"correct_index":1,"explanation":"Aa × Aa -> AA, Aa, Aa, aa (%25 = 1/4 olasılıkla çekinik aa)."},
  {"exam":"TYT","subject":"Biyoloji","difficulty":"kolay","topic":"Ekoloji","body":"Besin piramidinde üreticilerden son tüketicilere doğru gidildikçe biyokütle ve aktarılan enerji nasıl değişir?","options":["İkisi de artar","İkisi de azalır","Biyokütle artar, enerji azalır","Değişmez"],"correct_index":1,"explanation":"Her basamakta enerjinin ~%10'u aktarılır; dolayısıyla yukarı çıktıkça hem enerji hem biyokütle azalır."},
  {"exam":"TYT","subject":"Biyoloji","difficulty":"orta","topic":"Sınıflandırma","body":"İkili adlandırmada 'Pinus nigra' ile 'Pinus sylvestris' türleri için hangisi kesinlikle ortaktır?","options":["Tür adları","Aynı cinse ait olmaları","Çiftleştiklerinde verimli döl vermeleri","Kromozom sayıları"],"correct_index":1,"explanation":"İlk kelime cins adını gösterir; her ikisi de Pinus cinsine aittir."},
  {"exam":"AYT","subject":"Biyoloji","difficulty":"orta","topic":"Sinir Sistemi","body":"İki nöron arasında impuls iletimi kimyasal olarak hangi bölgede nörotransmitter maddelerle gerçekleşir?","options":["Miyelin kılıf","Sinaps boşluğu","Akson gövdesi","Ranvier boğumu"],"correct_index":1,"explanation":"Akson ucundan salgılanan nörotransmitterler sinaps boşluğuna dökülür."},
  {"exam":"AYT","subject":"Biyoloji","difficulty":"orta","topic":"Endokrin Sistem","body":"Kan şekerini düşüren ve pankreasın beta hücrelerinden salgılanan hormon hangisidir?","options":["Glukagon","İnsülin","Adrenalin","Kortizol"],"correct_index":1,"explanation":"İnsülin kandan hücrelere glikoz geçişini artırarak kan şekerini düşürür."},
  {"exam":"AYT","subject":"Biyoloji","difficulty":"orta","topic":"Dolaşım Sistemi","body":"İnsan kalbinde oksijence zengin (temiz) kanı tüm vücuda pompalayan odacık hangisidir?","options":["Sağ kulakçık","Sağ karıncık","Sol kulakçık","Sol karıncık"],"correct_index":3,"explanation":"Sol karıncık aort aracılığıyla temiz kanı büyük kan dolaşımına pompalar."},
  {"exam":"AYT","subject":"Biyoloji","difficulty":"orta","topic":"Solunum Sistemi","body":"Kanda karbondioksitin (CO₂) büyük bölümü hangi formda taşınır?","options":["Hemoglobine bağlı","Plazmada çözünmüş CO₂","Bikarbonat (HCO₃⁻) iyonu şeklinde","Alyuvar zarında"],"correct_index":2,"explanation":"CO₂ yaklaşık %70 oranında plazmada bikarbonat (HCO₃⁻) iyonları halinde taşınır."},
  {"exam":"AYT","subject":"Biyoloji","difficulty":"orta","topic":"Genetik Şifre","body":"DNA'dan mRNA sentezlenmesi olayına ne ad verilir?","options":["Replikasyon","Transkripsiyon","Translasyon","Mutasyon"],"correct_index":1,"explanation":"DNA'daki bilginin mRNA'ya yazılması transkripsiyondur; ribozomda okunması ise translasyondur."},
  {"exam":"AYT","subject":"Biyoloji","difficulty":"orta","topic":"Hücresel Solunum","body":"Oksijenli solunumun evrelerinden hangisi tüm canlılarda sitoplazmada ortak olarak gerçekleşir?","options":["Krebs döngüsü","Glikoliz","Elektron Taşıma Sistemi","Pirüvat oksidasyonu"],"correct_index":1,"explanation":"Glikoliz hem oksijenli hem oksijensiz solunumda hem de fermantasyonda sitoplazmada gerçekleşir."},
  {"exam":"AYT","subject":"Biyoloji","difficulty":"zor","topic":"Fotosentez","body":"Fotosentezin ışığa bağımlı tepkimelerinde suyun fotolizi ile oluşan ve atmosfere verilen gaz hangisidir?","options":["CO₂","O₂","N₂","H₂"],"correct_index":1,"explanation":"Atmosfere verilen O₂'nin kaynağı fotosentezde parçalanan H₂O molekülleridir."},

  {"exam":"TYT","subject":"Tarih","difficulty":"kolay","topic":"İlk Türk Devletleri","body":"Tarihte 'Türk' adını resmî devlet adı olarak kullanan ilk Türk devleti hangisidir?","options":["Asya Hun Devleti","Kök Türk (Göktürk) Devleti","Uygur Devleti","Karahanlılar"],"correct_index":1,"explanation":"Bumin Kağan tarafından 552'de kurulan I. Kök Türk Devleti Türk adıyla kurulan ilk devlettir."},
  {"exam":"TYT","subject":"Tarih","difficulty":"kolay","topic":"Türk-İslam Tarihi","body":"Anadolu'nun kapılarını Türklere açan 1071 Malazgirt Zaferi hangi Büyük Selçuklu hükümdarı döneminde kazanılmıştır?","options":["Tuğrul Bey","Alparslan","Melikşah","Sencer"],"correct_index":1,"explanation":"Sultan Alparslan, 26 Ağustos 1071'de Bizans imparatorunu Malazgirt'te yenmiştir."},
  {"exam":"TYT","subject":"Tarih","difficulty":"orta","topic":"Osmanlı Teşkilatı","body":"Osmanlı Devleti'nde vergi gelirlerinin hizmet karşılığı askerî ve idari görevlilere bırakıldığı toprak sistemi hangisidir?","options":["İltizam","Malikâne","Tımar (Dirlik)","Vakıf"],"correct_index":2,"explanation":"Tımar sistemi hem taşrada güvenliği ve cebelü yetişmesini hem de tarımsal sürekliliği sağlardı."},
  {"exam":"TYT","subject":"Tarih","difficulty":"orta","topic":"Osmanlı Islahatları","body":"Osmanlı Devleti'nde anayasal düzene geçişi sağlayan ilk anayasa (1876) aşağıdakilerden hangisidir?","options":["Sened-i İttifak","Tanzimat Fermanı","Kanun-i Esasi","Mecelle"],"correct_index":2,"explanation":"1876'da I. Meşrutiyet ile ilan edilen Kanun-i Esasi ilk Osmanlı anayasasıdır."},
  {"exam":"TYT","subject":"Tarih","difficulty":"kolay","topic":"Millî Mücadele","body":"'Vatanın bütünlüğü, milletin bağımsızlığı tehlikededir.' maddesiyle Millî Mücadele'nin gerekçesini belirten belge hangisidir?","options":["Havza Genelgesi","Amasya Genelgesi","Erzurum Kongresi","Misak-ı Millî"],"correct_index":1,"explanation":"22 Haziran 1919 tarihli Amasya Genelgesi Millî Mücadele'nin amaç, gerekçe ve yöntemini açıklamıştır."},
  {"exam":"TYT","subject":"Tarih","difficulty":"orta","topic":"Atatürk İlkeleri","body":"Saltanatın kaldırılması ve Cumhuriyet'in ilanı doğrudan aşağıdaki Atatürk ilkelerinden hangisiyle ilişkilidir?","options":["Devletçilik","Cumhuriyetçilik","Laiklik","Milliyetçilik"],"correct_index":1,"explanation":"Egemenliğin millete verilmesi ve yönetim biçimi doğrudan Cumhuriyetçilik ilkesidir."},
  {"exam":"AYT","subject":"Tarih","difficulty":"orta","topic":"Osmanlı Gerileme","body":"Osmanlı Devleti'nin Batı'da büyük ölçüde toprak kaybettiği ilk antlaşma (1699) hangisidir?","options":["Zitvatorok","Karlofça","Küçük Kaynarca","Yaş"],"correct_index":1,"explanation":"1699 Karlofça Antlaşması ile Osmanlı Devleti gerileme dönemine girmiştir."},
  {"exam":"AYT","subject":"Tarih","difficulty":"orta","topic":"I. Dünya Savaşı","body":"I. Dünya Savaşı'nda Osmanlı Devleti'nin tek taarruz olmayan ama başarı kazandığı, İtilaf güçlerinin Boğazları geçemediği cephe hangisidir?","options":["Kafkas","Kanal","Çanakkale","Hicaz-Yemen"],"correct_index":2,"explanation":"Çanakkale Cephesi Mustafa Kemal'in de parladığı büyük savunma zaferidir."},
  {"exam":"AYT","subject":"Tarih","difficulty":"orta","topic":"Dış Politika","body":"1936 yılında imzalanarak Türkiye'nin Boğazlar üzerindeki tam egemenliğini sağlayan antlaşma hangisidir?","options":["Lozan Antlaşması","Ankara Antlaşması","Montrö Boğazlar Sözleşmesi","Balkan Antantı"],"correct_index":2,"explanation":"Montrö Boğazlar Sözleşmesi ile Boğazlar Komisyonu kaldırılmış, egemenlik Türkiye'ye geçmiştir."},
  {"exam":"AYT","subject":"Tarih","difficulty":"zor","topic":"Soğuk Savaş","body":"1949'da ABD öncülüğünde kurulan Kuzey Atlantik Paktı'na karşı SSCB öncülüğünde 1955'te hangi pakt kurulmuştur?","options":["SEATO","Varşova Paktı","CENTO","COMECON"],"correct_index":1,"explanation":"NATO'ya karşı Doğu Bloku'nun askerî ittifakı Varşova Paktı'dır."},

  {"exam":"TYT","subject":"Coğrafya","difficulty":"kolay","topic":"Coğrafi Konum","body":"Türkiye 26°-45° doğu meridyenleri arasındadır. Buna göre en doğu ile en batı ucu arasındaki yerel saat farkı kaç dakikadır?","options":["60 dakika","76 dakika","90 dakika","45 dakika"],"correct_index":1,"explanation":"45 - 26 = 19 meridyen. 19 × 4 dk = 76 dakika yerel saat farkı vardır."},
  {"exam":"TYT","subject":"Coğrafya","difficulty":"kolay","topic":"Özel Tarihler","body":"Türkiye'de yıl içinde en uzun gündüz süresi hangi tarihte yaşanır?","options":["21 Mart","21 Haziran","23 Eylül","21 Aralık"],"correct_index":1,"explanation":"Kuzey Yarım Küre'de yer alan Türkiye'de en uzun gündüz 21 Haziran'dadır."},
  {"exam":"TYT","subject":"Coğrafya","difficulty":"orta","topic":"Türkiye İklimi","body":"Kışları ılık ve yağışlı, yazları sıcak ve kurak geçen ve doğal bitki örtüsü maki olan iklim tipi hangisidir?","options":["Karadeniz iklimi","Karasal iklim","Akdeniz iklimi","Sert karasal iklim"],"correct_index":2,"explanation":"Maki bitki örtüsü Akdeniz ikliminin karakteristik özelliğidir."},
  {"exam":"TYT","subject":"Coğrafya","difficulty":"orta","topic":"Dış Kuvvetler","body":"Kalker, jips ve kaya tuzu gibi kolay eriyebilen kayaçların bulunduğu arazilerde oluşan yer şekillerine ne ad verilir?","options":["Buzul şekilleri","Karstik şekiller","Volkanik şekiller","Rüzgâr şekilleri"],"correct_index":1,"explanation":"Lapya, dolin, obruk, mağara gibi erime şekilleri karstik şekillerdir."},
  {"exam":"TYT","subject":"Coğrafya","difficulty":"orta","topic":"Nüfus","body":"Tabanı geniş, tepesi sivri (üçgen) bir nüfus piramidi aşağıdakilerden hangisinin göstergesidir?","options":["Düşük doğum oranı","Yüksek yaşlı nüfus","Yüksek doğum oranı ve genç nüfus","Gelişmiş sanayi ülkesi"],"correct_index":2,"explanation":"Geniş taban doğum oranının ve 0-14 yaş genç nüfusun yüksek olduğunu gösterir."},
  {"exam":"TYT","subject":"Coğrafya","difficulty":"orta","topic":"Boğazlar","body":"Kızıldeniz ile Akdeniz'i birbirine bağlayan insan yapımı suyolu hangisidir?","options":["Panama Kanalı","Süveyş Kanalı","Cebelitarık Boğazı","Hürmüz Boğazı"],"correct_index":1,"explanation":"Mısır'daki Süveyş Kanalı Akdeniz ile Kızıldeniz'i birleştirir."},
  {"exam":"AYT","subject":"Coğrafya","difficulty":"orta","topic":"Ekonomik Faaliyetler","body":"Türkiye'de aşağıdaki bölge ve başlıca maden eşleştirmelerinden hangisi doğrudur?","options":["Batman - Bor","Elazığ (Guleman) - Krom","Balıkesir - Taşkömürü","Zonguldak - Petrol"],"correct_index":1,"explanation":"Elazığ Guleman ve Muğla Köyceğiz Türkiye'nin en önemli krom çıkarım alanlarıdır."},
  {"exam":"AYT","subject":"Coğrafya","difficulty":"orta","topic":"Bölgesel Projeler","body":"Karadeniz Bölgesi'nin doğusundaki illerde yayla turizmi, ulaşım ve tarımı geliştirmeyi hedefleyen bölgesel kalkınma projesi hangisidir?","options":["GAP","KOP","DOKAP","ZBK"],"correct_index":2,"explanation":"Doğu Karadeniz Projesi (DOKAP) Doğu Karadeniz illerini kapsar."},
  {"exam":"AYT","subject":"Coğrafya","difficulty":"orta","topic":"Uluslararası Örgütler","body":"Petrol ihraç eden ülkelerin petrol fiyat ve üretim politikalarını koordine etmek için kurduğu örgüt hangisidir?","options":["OECD","OPEC","NATO","AGİT"],"correct_index":1,"explanation":"OPEC (Organization of the Petroleum Exporting Countries) petrol ihracatçısı ülkeler örgütüdür."},
  {"exam":"AYT","subject":"Coğrafya","difficulty":"zor","topic":"Ekosistem","body":"Dünyada biyoçeşitliliğin (tür sayısının) en zengin olduğu kara biyomu aşağıdakilerden hangisidir?","options":["Tundra biyomu","Çöl biyomu","Tropikal yağmur ormanları biyomu","İğne yapraklı ormanlar (Tayga)"],"correct_index":2,"explanation":"Yıl boyunca sıcak ve nemli olan ekvatoral tropikal yağmur ormanları en yüksek biyoçeşitliliğe sahiptir."},

  {"exam":"TYT","subject":"Felsefe","difficulty":"kolay","topic":"Bilgi Felsefesi","body":"Doğru bilginin kaynağının yalnızca akıl olduğunu savunan felsefe akımı aşağıdakilerden hangisidir?","options":["Empirizm","Rasyonalizm","Septisizm","Pragmatizm"],"correct_index":1,"explanation":"Rasyonalizm (akılcılık) doğuştan gelen akıl ilkelerini bilginin temeli sayar."},
  {"exam":"TYT","subject":"Felsefe","difficulty":"kolay","topic":"Varlık Felsefesi","body":"Varlığın temelde düşünce (idea) olduğunu savunan filozof ve akım eşleştirmesi hangisidir?","options":["Platon - İdealizm","Demokritos - Materyalizm","Locke - Empirizm","Protagoras - Rölativizm"],"correct_index":0,"explanation":"Platon gerçek varlıkların değişmeyen 'idealar' olduğunu savunan idealizmin kurucusudur."},
  {"exam":"TYT","subject":"Felsefe","difficulty":"orta","topic":"Din Felsefesi","body":"Tanrı'nın evreni yarattığını ancak evrene ve insan yaşamına sonradan müdahale etmediğini savunan görüş hangisidir?","options":["Teizm","Panteizm","Deizm","Agnostisizm"],"correct_index":2,"explanation":"Deizm yaradancılığı kabul edip vahiy ve mucize gibi müdahaleleri reddeder."},
  {"exam":"TYT","subject":"Felsefe","difficulty":"orta","topic":"Ahlak Felsefesi","body":"'Öyle bir ilkeye göre eylemde bulun ki, bu ilke herkes için evrensel bir yasa olabilsin.' sözüyle ödev ahlakını kuran filozof kimdir?","options":["Jeremy Bentham","Immanuel Kant","Friedrich Nietzsche","Epiküros"],"correct_index":1,"explanation":"Kant ahlakı sonuçlara değil iyi niyete ve evrensel ödev yasasına dayandırır."},
  {"exam":"AYT","subject":"Felsefe","difficulty":"orta","topic":"Psikoloji","body":"Bir uyarıcının duyu organlarımız tarafından alınmasına duyum; bu verilerin beyinde anlamlandırılıp yorumlanmasına ne ad verilir?","options":["Güdülenme","Algı","Bellek","Koşullanma"],"correct_index":1,"explanation":"Algı, duyusal verilerin zihinde örgütlenip anlamlandırılması sürecidir."},
  {"exam":"AYT","subject":"Felsefe","difficulty":"orta","topic":"Sosyoloji","body":"Kişinin toplum içinde üstlendiği konumdan doğan hak ve ödevler bütününü gerçekleştirmesi beklenen davranış kalıbına ne denir?","options":["Toplumsal statü","Toplumsal rol","Toplumsal tabaka","Kültürleşme"],"correct_index":1,"explanation":"Statü konumu, toplumsal rol ise o konuma uygun beklenen davranışları ifade eder."},
  {"exam":"AYT","subject":"Felsefe","difficulty":"orta","topic":"Mantık","body":"'Bir şey ne ise odur (A, A'dır)' şeklinde ifade edilen temel akıl ilkesi hangisidir?","options":["Çelişmezlik ilkesi","Özdeşlik ilkesi","Üçüncü hâlin imkânsızlığı","Yeter sebep ilkesi"],"correct_index":1,"explanation":"Her şeyin kendisiyle aynı olduğunu belirten ilke özdeşlik ilkesidir."},
  {"exam":"AYT","subject":"Felsefe","difficulty":"zor","topic":"Sembolik Mantık","body":"Önermeler mantığında p = Doğru (1), q = Yanlış (0) iken 'p → q' koşullu önermesinin doğruluk değeri nedir?","options":["1 (Doğru)","0 (Yanlış)","Belirsiz","p'ye bağlı"],"correct_index":1,"explanation":"Koşullu önerme (ise) yalnızca 1 → 0 durumunda 0 (yanlış) değerini alır."},

  {"exam":"TYT","subject":"Din Kültürü","difficulty":"kolay","topic":"Bilgi ve İnanç","body":"İslam düşüncesinde doğru bilgiye ulaşma yollarından olan 'mütevatir haber' ve 'sadık peygamber haberi' hangi bilgi kaynağı başlığı altındadır?","options":["Salim duyular","Selim akıl","Doğru haber (Haber-i sadık)","Sezgi"],"correct_index":2,"explanation":"İslam'da üç kesin bilgi kaynağı selim akıl, salim duyular ve doğru haberdir."},
  {"exam":"TYT","subject":"Din Kültürü","difficulty":"kolay","topic":"Kavramlar","body":"Allah'ı görüyormuşçasına ibadet etmek, iyiliği ve güzelliği en güzel biçimde yapmak anlamına gelen kavram hangisidir?","options":["İhlas","İhsan","Takva","Tevekkül"],"correct_index":1,"explanation":"Cibril hadisinde de geçtiği üzere ihsan, Allah'ı görür gibi kulluk bilincidir."},
  {"exam":"TYT","subject":"Din Kültürü","difficulty":"orta","topic":"İbadet","body":"Bir kimsenin gerekli çalışmayı ve tedbiri aldıktan sonra sonucunu Allah'tan beklemesine ne ad verilir?","options":["Kader","Tevekkül","İhlas","Hidayet"],"correct_index":1,"explanation":"Çaba ve tedbir sonrası Allah'a güvenip dayanmaya tevekkül denir."},
  {"exam":"TYT","subject":"Din Kültürü","difficulty":"orta","topic":"İtikadi Mezhepler","body":"Türklerin büyük çoğunluğunun itikatta benimsediği, aklı ve iradeyi ön plana çıkaran mezhep hangisidir?","options":["Maturidilik","Şafiilik","Hanbelilik","Zahirilik"],"correct_index":0,"explanation":"İmam Maturidi'nin kurduğu Maturidilik itikadi alanda akıl-nakil dengesini vurgular."},
  {"exam":"AYT","subject":"Din Kültürü","difficulty":"orta","topic":"Ahiret Hayatı","body":"Öldükten sonra kıyamete kadar ruhların beklediği ara âleme ne ad verilir?","options":["Haşir","Berzah","Mizan","Sırat"],"correct_index":1,"explanation":"Kabir hayatı olarak da bilinen ara döneme berzah âlemi denir."},
  {"exam":"AYT","subject":"Din Kültürü","difficulty":"orta","topic":"Hz. Muhammed","body":"Hz. Muhammed'in Kur'an ayetlerini açıklayıp yorumlama görevine ne ad verilir?","options":["Tebliğ","Tebyin","Temsil","Teşri"],"correct_index":1,"explanation":"Tebliğ vahyi bildirme, tebyin açıklama, temsil yaşayarak örnek olma, teşri hüküm koymadır."},
  {"exam":"AYT","subject":"Din Kültürü","difficulty":"orta","topic":"Anadolu'da İslam","body":"'Divan-ı Hikmet' adlı eseriyle Orta Asya'da İslam tasavvufunun yayılmasında büyük rol oynayan Türk mutasavvıfı kimdir?","options":["Yunus Emre","Mevlana","Hoca Ahmet Yesevi","Hacı Bektaş-ı Veli"],"correct_index":2,"explanation":"Pîr-i Türkistan Hoca Ahmet Yesevi, hikmetlerini Divan-ı Hikmet'te toplamıştır."},
  {"exam":"AYT","subject":"Din Kültürü","difficulty":"orta","topic":"Yaşayan Dinler","body":"Kutsal kitabı Tevrat (Tora) olan ve ibadethanesine sinagog (havra) adı verilen ilahi din hangisidir?","options":["Hristiyanlık","Yahudilik","Hinduizm","Budizm"],"correct_index":1,"explanation":"Yahudilikte kutsal metin Tora/Tevrat, ibadet mekânı ise sinagogdur."}
  ]$QUESTIONS$::jsonb;

  for v_q in select * from jsonb_array_elements(v_arr)
  loop
    execute format(
      'select exists(select 1 from public.questions where regexp_replace(lower(btrim(%I)), ''\s+'', '' '', ''g'') = regexp_replace(lower(btrim($1)), ''\s+'', '' '', ''g''))',
      v_body_col
    ) into v_exists using (v_q->>'body');

    if v_exists then
      continue;
    end if;

    v_cols := array[quote_ident(v_body_col), quote_ident(v_opts_col), quote_ident(v_ans_col)];
    v_vals := array[quote_literal(v_q->>'body')];

    if v_opts_type = 'ARRAY' then
      select array_agg(val) into v_opts_txt from jsonb_array_elements_text(v_q->'options') as val;
      v_vals := array_append(v_vals, format('%L::text[]', v_opts_txt));
    else
      v_vals := array_append(v_vals, format('%L::jsonb', (v_q->'options')::text));
    end if;

    if v_ans_type in ('integer','smallint','bigint','numeric') then
      v_vals := array_append(v_vals, ((v_q->>'correct_index')::int)::text);
    else
      v_vals := array_append(v_vals, quote_literal(v_q->>'correct_index'));
    end if;

    if v_has_exam then
      v_cols := array_append(v_cols, 'exam');
      v_vals := array_append(v_vals, quote_literal(v_q->>'exam'));
    end if;
    if v_has_subj then
      v_cols := array_append(v_cols, 'subject');
      v_vals := array_append(v_vals, quote_literal(v_q->>'subject'));
    end if;
    if v_diff_type is not null then
      v_cols := array_append(v_cols, 'difficulty');
      if v_diff_type in ('integer','smallint','bigint','numeric') then
        v_vals := array_append(v_vals, case v_q->>'difficulty' when 'kolay' then '1' when 'orta' then '2' when 'zor' then '3' else '2' end);
      else
        v_vals := array_append(v_vals, quote_literal(v_q->>'difficulty'));
      end if;
    end if;
    if v_has_expl then
      v_cols := array_append(v_cols, 'explanation');
      v_vals := array_append(v_vals, quote_literal(v_q->>'explanation'));
    end if;
    if v_has_topic then
      v_cols := array_append(v_cols, 'topic');
      v_vals := array_append(v_vals, quote_literal(v_q->>'topic'));
    end if;
    if v_has_active then
      v_cols := array_append(v_cols, 'is_active');
      v_vals := array_append(v_vals, 'true');
    end if;

    execute format(
      'insert into public.questions (%s) values (%s)',
      array_to_string(v_cols, ','),
      array_to_string(v_vals, ',')
    );
    v_inserted := v_inserted + 1;
  end loop;

  raise notice 'YKS Arena fix53: % yeni yarışma sorusu eklendi.', v_inserted;
end $$;

select 'fix53 tamam' as sonuc;
