-- 1) Pastdagi maxmudjon.y@icloud.com ni o'z emailingizga almashtiring, keyin RUN bosing.
create table students(id uuid primary key default gen_random_uuid(), name text not null, code text not null unique, last_seen timestamptz, created_at timestamptz default now());
create table words(id bigserial primary key, tr text not null, uz text not null, level text default 'A1', topic text default '', created_at timestamptz default now());
create table progress(student_id uuid references students on delete cascade, word_id bigint references words on delete cascade, seen int default 0, interval int default 0, due bigint default 0, hard int default 0, updated_at timestamptz default now(), primary key(student_id,word_id));
create table quiz_results(id bigserial primary key, student_id uuid references students on delete cascade, score int, total int, created_at timestamptz default now());

create function is_admin() returns boolean language sql stable as $$ select coalesce(auth.jwt()->>'email','')='maxmudjon.y@icloud.com' $$;
alter table students enable row level security; alter table words enable row level security;
alter table progress enable row level security; alter table quiz_results enable row level security;
create policy a on students for all to authenticated using(is_admin()) with check(is_admin());
create policy a on words for all to authenticated using(is_admin()) with check(is_admin());
create policy a on progress for all to authenticated using(is_admin()) with check(is_admin());
create policy a on quiz_results for all to authenticated using(is_admin()) with check(is_admin());

-- O'quvchi funksiyalari (jadvallarga to'g'ridan-to'g'ri kirish yo'q)
create function _sid(p_code text) returns uuid language sql security definer set search_path=public as $$ select id from students where lower(code)=lower(trim(p_code)) $$;
revoke all on function _sid(text) from public, anon, authenticated;
create function student_login(p_code text,p_name text) returns json language plpgsql security definer set search_path=public as $$
declare s students;
begin
 select * into s from students where lower(code)=lower(trim(p_code)) and lower(trim(name))=lower(trim(p_name));
 if not found then return null; end if;
 update students set last_seen=now() where id=s.id;
 return json_build_object('name',s.name);
end $$;
create function get_words(p_code text) returns setof words language plpgsql security definer set search_path=public as $$
begin if _sid(p_code) is null then return; end if; return query select * from words order by id; end $$;
create function get_progress(p_code text) returns setof progress language plpgsql security definer set search_path=public as $$
begin return query select * from progress where student_id=_sid(p_code); end $$;
create function save_progress(p_code text,p_rows jsonb) returns void language plpgsql security definer set search_path=public as $$
declare sid uuid:=_sid(p_code);
begin
 if sid is null then return; end if;
 insert into progress(student_id,word_id,seen,interval,due,hard,updated_at)
 select sid,(r->>'word_id')::bigint,(r->>'seen')::int,(r->>'interval')::int,(r->>'due')::bigint,(r->>'hard')::int,now()
 from jsonb_array_elements(p_rows) r where exists(select 1 from words where id=(r->>'word_id')::bigint)
 on conflict(student_id,word_id) do update set seen=excluded.seen,interval=excluded.interval,due=excluded.due,hard=excluded.hard,updated_at=now();
 update students set last_seen=now() where id=sid;
end $$;
create function save_quiz(p_code text,p_score int,p_total int) returns void language plpgsql security definer set search_path=public as $$
declare sid uuid:=_sid(p_code);
begin if sid is null then return; end if; insert into quiz_results(student_id,score,total) values(sid,p_score,p_total); end $$;
grant execute on function student_login(text,text), get_words(text), get_progress(text), save_progress(text,jsonb), save_quiz(text,int,int) to anon;

insert into words(tr,uz) values ('Yarın','Ertaga'),('Dönmek','Qaytmoq'),('Etmek','Qilmoq'),('Kitap','Kitob'),('Yemek','Ovqat / yemoq'),('Nehir','Daryo'),('Mağaza','Do‘kon'),('Yolculuk','Sayohat'),('Yaz','Yoz'),('Öğrenmek','O‘rganmoq'),('Bugün','Bugun'),('Arkadaş','Do‘st'),('Güzel','Chiroyli'),('Su','Suv'),('Ev','Uy');
