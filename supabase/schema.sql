-- Jalankan script ini di Supabase Dashboard -> SQL Editor -> New Query

create table if not exists public.operators (
  employee_id text primary key,
  name text not null,
  password text not null,
  jalur text not null default '',
  default_shift text not null default 'Shift 1',
  updated_at timestamptz not null default now()
);

create table if not exists public.admins (
  employee_id text primary key,
  name text not null,
  password text not null,
  role text not null default 'Foreman',
  approval_pin text not null default '1234',
  updated_at timestamptz not null default now()
);

create table if not exists public.daily_logs (
  id text primary key,
  date_key text not null,
  created_at timestamptz not null,
  operator_name text not null,
  employee_id text not null default '',
  jalur text not null default '',
  shift text not null default 'Shift 1',
  items jsonb not null default '[]'::jsonb,
  notes text not null default '',
  foreman_name text not null default '',
  approval jsonb
);

-- Index untuk query riwayat terbaru lebih cepat
create index if not exists idx_daily_logs_created_at
  on public.daily_logs (created_at desc);

-- Beri hak akses tabel ke role anon & authenticated
grant usage on schema public to anon, authenticated;
grant select, insert, update, delete on table public.operators to anon, authenticated;
grant select, insert, update, delete on table public.admins to anon, authenticated;
grant select, insert, update, delete on table public.daily_logs to anon, authenticated;

-- Izinkan akses REST API untuk aplikasi KerjaIn (anon key)
alter table public.operators enable row level security;
alter table public.admins enable row level security;
alter table public.daily_logs enable row level security;

drop policy if exists "Allow all on operators" on public.operators;
create policy "Allow all on operators"
  on public.operators for all
  using (true) with check (true);

drop policy if exists "Allow all on admins" on public.admins;
create policy "Allow all on admins"
  on public.admins for all
  using (true) with check (true);

drop policy if exists "Allow all on daily_logs" on public.daily_logs;
create policy "Allow all on daily_logs"
  on public.daily_logs for all
  using (true) with check (true);
