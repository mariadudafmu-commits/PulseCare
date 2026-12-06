-- PulseCare Database Schema (PostgreSQL + RLS on Supabase Free/Pro)
-- Idempotent script: safe to paste and run in Supabase SQL Editor.

create extension if not exists "pgcrypto";

-- 1. User profiles
create table if not exists public.profiles (
  id uuid primary key references auth.users (id) on delete cascade,
  display_name text,
  routine_profile text not null default 'estudante'
    check (routine_profile in ('estudante', 'jovem_profissional', 'ambos')),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

alter table public.profiles enable row level security;

drop policy if exists "Users can view own profile" on public.profiles;
create policy "Users can view own profile"
  on public.profiles for select
  using (auth.uid() = id);

drop policy if exists "Users can insert own profile" on public.profiles;
create policy "Users can insert own profile"
  on public.profiles for insert
  with check (auth.uid() = id);

drop policy if exists "Users can update own profile" on public.profiles;
create policy "Users can update own profile"
  on public.profiles for update
  using (auth.uid() = id);

-- 2. Daily emotional check-ins (< 2 minutes/day)
create table if not exists public.check_ins (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references auth.users (id) on delete cascade,
  mood smallint not null check (mood between 1 and 5),
  sleep_hours numeric(3,1) not null default 7.0 check (sleep_hours between 0 and 24),
  sleep_quality text not null default 'Boa'
    check (sleep_quality in ('Ruim', 'Regular', 'Boa', 'Reparadora')),
  stress_level smallint not null check (stress_level between 1 and 10),
  anxiety_level smallint not null default 4 check (anxiety_level between 1 and 10),
  sleep_logged boolean not null default true,
  note text,
  tags jsonb not null default '[]'::jsonb,
  created_at timestamptz not null default now()
);

alter table public.check_ins
  add column if not exists anxiety_level smallint not null default 4
    check (anxiety_level between 1 and 10),
  add column if not exists sleep_logged boolean not null default true;

create index if not exists idx_check_ins_user_created
  on public.check_ins (user_id, created_at desc);

alter table public.check_ins enable row level security;

drop policy if exists "Users can view own check-ins" on public.check_ins;
create policy "Users can view own check-ins"
  on public.check_ins for select
  using (auth.uid() = user_id);

drop policy if exists "Users can create own check-ins" on public.check_ins;
create policy "Users can create own check-ins"
  on public.check_ins for insert
  with check (auth.uid() = user_id);

drop policy if exists "Users can delete own check-ins" on public.check_ins;
create policy "Users can delete own check-ins"
  on public.check_ins for delete
  using (auth.uid() = user_id);

-- 3. AI behavioral analysis & preventive recommendations (JSONB replaces MongoDB)
create table if not exists public.ai_insights (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references auth.users (id) on delete cascade,
  check_in_id uuid references public.check_ins (id) on delete set null,
  risk_level text not null check (risk_level in ('low', 'moderate', 'high')),
  risk_score smallint not null default 30 check (risk_score between 0 and 100),
  headline text not null,
  summary text not null,
  detected_patterns jsonb not null default '[]'::jsonb,
  recommendations jsonb not null default '[]'::jsonb,
  seek_professional_help boolean not null default false,
  model text not null default 'gemini-4-hydrogen',
  created_at timestamptz not null default now()
);

create index if not exists idx_ai_insights_user_created
  on public.ai_insights (user_id, created_at desc);

alter table public.ai_insights enable row level security;

drop policy if exists "Users can view own insights" on public.ai_insights;
create policy "Users can view own insights"
  on public.ai_insights for select
  using (auth.uid() = user_id);

drop policy if exists "Users can create own insights" on public.ai_insights;
create policy "Users can create own insights"
  on public.ai_insights for insert
  with check (auth.uid() = user_id);

-- 4. Automatic profile creation on signup
create or replace function public.handle_new_user()
returns trigger
language plpgsql
security definer
set search_path = public
as $$
begin
  insert into public.profiles (id, display_name)
  values (
    new.id,
    coalesce(new.raw_user_meta_data ->> 'display_name', split_part(new.email, '@', 1))
  )
  on conflict (id) do nothing;
  return new;
end;
$$;

drop trigger if exists on_auth_user_created on auth.users;
create trigger on_auth_user_created
  after insert on auth.users
  for each row execute procedure public.handle_new_user();
