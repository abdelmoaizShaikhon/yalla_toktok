-- Yalla Toktok initial schema (run in Supabase SQL Editor)
-- IMPORTANT: Configure Supabase Auth and Row Level Security policies before production use.
create extension if not exists pgcrypto;
create table if not exists public.users (
 id uuid primary key default gen_random_uuid(), full_name text not null,
 phone text unique not null, role text not null check(role in ('customer','driver','admin','developer')),
 blocked boolean not null default false, created_at timestamptz not null default now()
);
create table if not exists public.drivers (
 user_id uuid primary key references public.users(id) on delete cascade,
 vehicle_type text, vehicle_body text check(vehicle_body in ('open','box')),
 has_loaders boolean not null default false, approved boolean not null default false
);
create table if not exists public.requests (
 id uuid primary key default gen_random_uuid(), customer_id uuid references public.users(id),
 driver_id uuid references public.users(id), service text not null, pickup text not null, dropoff text not null,
 details text, price numeric(12,2) not null default 0, delivery_price numeric(12,2) not null default 0,
 porter_price numeric(12,2) not null default 0, toktok_type text, workers integer not null default 0,
 status text not null default 'searching', created_at timestamptz not null default now()
);
create table if not exists public.offers (
 id uuid primary key default gen_random_uuid(), request_id uuid not null references public.requests(id) on delete cascade,
 driver_id uuid references public.users(id), price numeric(12,2) not null, note text,
 has_rope boolean not null default false, has_cover boolean not null default false,
 status text not null default 'pending', created_at timestamptz not null default now()
);
create table if not exists public.trips (
 id uuid primary key default gen_random_uuid(), request_id uuid unique references public.requests(id),
 started_at timestamptz, completed_at timestamptz
);
create table if not exists public.payments (
 id uuid primary key default gen_random_uuid(), request_id uuid references public.requests(id),
 amount numeric(12,2) not null, commission numeric(12,2) not null default 0, created_at timestamptz default now()
);
create table if not exists public.wallets (
 id uuid primary key default gen_random_uuid(), user_id uuid unique references public.users(id), balance numeric(12,2) not null default 0
);
create table if not exists public.ratings (
 id uuid primary key default gen_random_uuid(), request_id uuid references public.requests(id),
 from_user uuid references public.users(id), to_user uuid references public.users(id),
 score integer not null check(score between 1 and 5), note text, created_at timestamptz default now()
);
create table if not exists public.notifications (
 id uuid primary key default gen_random_uuid(), user_id uuid references public.users(id),
 title text, body text, is_read boolean not null default false, created_at timestamptz default now()
);
create table if not exists public.complaints (
 id uuid primary key default gen_random_uuid(), user_id uuid references public.users(id),
 request_id uuid references public.requests(id), body text not null, status text not null default 'new', created_at timestamptz default now()
);
create table if not exists public.settings (key text primary key, value jsonb not null default '{}'::jsonb);
create table if not exists public.delivery_photos (
 id uuid primary key default gen_random_uuid(), request_id uuid references public.requests(id) on delete cascade,
 photo_type text not null check(photo_type in ('before','after')), storage_path text not null, created_at timestamptz default now()
);
