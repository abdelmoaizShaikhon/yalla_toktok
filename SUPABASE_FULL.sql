-- ============================================================
-- Yalla Toktok — Full Supabase Schema (v2)
-- انسخ الملف كله والصقه في: Supabase Dashboard > SQL Editor > New query > Run
-- ============================================================
create extension if not exists pgcrypto;

-- ---------- 1) المستخدمون والصلاحيات ----------
create table if not exists public.users (
  id uuid primary key default gen_random_uuid(),
  full_name text not null,
  phone text unique not null,
  role text not null check (role in ('customer','driver','admin','developer')),
  blocked boolean not null default false,
  balance numeric(12,2) not null default 0,
  total_recharged numeric(12,2) not null default 0,
  created_at timestamptz not null default now()
);
create table if not exists public.permissions (
  id uuid primary key default gen_random_uuid(),
  role text not null,
  permission text not null,
  unique(role, permission)
);
insert into public.permissions (role, permission) values
 ('customer','طلب خدمة'),('customer','متابعة طلبه'),('customer','تقييم السائق'),
 ('driver','استقبال الطلبات'),('driver','إرسال عروض'),('driver','مشاركة الموقع'),('driver','طلب شحن الرصيد (بموافقة الأدمن)'),
 ('admin','إدارة المستخدمين'),('admin','توزيع الأوردرات'),('admin','الحسابات المالية'),('admin','حسابات السائقين'),('admin','حظر الحسابات'),
 ('developer','كل صلاحيات الأدمن'),('developer','إعدادات قاعدة البيانات'),('developer','إعدادات المطور')
on conflict (role, permission) do nothing;

-- ---------- 2) السائقون ----------
create table if not exists public.drivers (
  user_id uuid primary key references public.users(id) on delete cascade,
  vehicle_type text,
  vehicle_body text check (vehicle_body in ('open','box')),
  has_loaders boolean not null default false,
  has_rope boolean not null default false,
  has_cover boolean not null default false,
  approved boolean not null default false,
  level text not null default 'عادي' check (level in ('عادي','محترف','أسطوري')),
  total_trips integer not null default 0
);

-- ---------- 3) الطلبات ----------
create table if not exists public.requests (
  id uuid primary key default gen_random_uuid(),
  customer_id uuid references public.users(id),
  driver_id uuid references public.users(id),
  service text not null check (service in ('goods','furniture','cargo','delivery','workers')),
  pickup text not null, dropoff text not null, details text,
  price numeric(12,2) not null default 0,
  delivery_price numeric(12,2) not null default 0,
  porter_price numeric(12,2) not null default 0,
  accepted_price numeric(12,2),
  weight numeric(10,2), surcharge numeric(12,2) not null default 0,
  painted text, appliance text,
  need_workers boolean not null default false,
  need_cartons boolean not null default false,
  need_blanket boolean not null default false,
  need_rope boolean not null default false,
  toktok_type text, workers integer not null default 0,
  pickup_lat double precision, pickup_lon double precision,
  drop_lat double precision, drop_lon double precision,
  driver_lat double precision, driver_lon double precision,
  driver_location_at timestamptz,
  status text not null default 'searching'
    check (status in ('searching','accepted','in_progress','completed','cancelled')),
  created_at timestamptz not null default now()
);

-- ---------- 4) عروض السائقين ----------
create table if not exists public.offers (
  id uuid primary key default gen_random_uuid(),
  request_id uuid not null references public.requests(id) on delete cascade,
  driver_id uuid references public.users(id),
  driver_name text, price numeric(12,2) not null, note text,
  has_rope boolean not null default false, has_cover boolean not null default false,
  status text not null default 'pending',
  created_at timestamptz not null default now()
);

-- ---------- 5) الرحلات + الصور ----------
create table if not exists public.trips (
  id uuid primary key default gen_random_uuid(),
  request_id uuid unique references public.requests(id),
  started_at timestamptz, completed_at timestamptz
);
create table if not exists public.delivery_photos (
  id uuid primary key default gen_random_uuid(),
  request_id uuid references public.requests(id),
  kind text check (kind in ('before','after')),
  url text, created_at timestamptz default now()
);

-- ---------- 6) المحافظ والمدفوعات والمصروفات ----------
create table if not exists public.wallets (
  id uuid primary key default gen_random_uuid(),
  user_id uuid unique references public.users(id),
  balance numeric(12,2) not null default 0,
  total_recharged numeric(12,2) not null default 0
);
create table if not exists public.payments (
  id uuid primary key default gen_random_uuid(),
  request_id uuid references public.requests(id),
  user_id uuid references public.users(id),
  kind text not null default 'commission' check (kind in ('commission','recharge','payout')),
  amount numeric(12,2) not null, commission numeric(12,2) not null default 0,
  created_at timestamptz default now()
);
create table if not exists public.expenses (
  id uuid primary key default gen_random_uuid(),
  title text not null, amount numeric(12,2) not null,
  created_at timestamptz not null default now()
);

-- ---------- 7) التقييمات والإشعارات والشكاوى ----------
create table if not exists public.ratings (
  id uuid primary key default gen_random_uuid(),
  request_id uuid references public.requests(id),
  from_user uuid references public.users(id),
  to_user uuid references public.users(id),
  score integer not null check (score between 1 and 5),
  note text, created_at timestamptz default now()
);
create table if not exists public.notifications (
  id uuid primary key default gen_random_uuid(),
  user_id uuid references public.users(id),
  title text, body text, is_read boolean not null default false,
  created_at timestamptz default now()
);
create table if not exists public.complaints (
  id uuid primary key default gen_random_uuid(),
  request_id uuid references public.requests(id),
  user_id uuid references public.users(id),
  text text not null, status text not null default 'open',
  created_at timestamptz default now()
);
create table if not exists public.settings (
  id integer primary key default 1,
  commission numeric(5,2) not null default 0,
  emergency text not null default '123',
  police_emergency text not null default '122',
  updated_at timestamptz not null default now()
);
insert into public.settings (id) values (1) on conflict (id) do nothing;

-- ---------- 8) فهارس للأداء ----------
create index if not exists idx_requests_status on public.requests(status);
create index if not exists idx_requests_driver on public.requests(driver_id);
create index if not exists idx_requests_customer on public.requests(customer_id);
create index if not exists idx_offers_request on public.offers(request_id);
create index if not exists idx_payments_user on public.payments(user_id);

-- ---------- 9) الأمان: RLS (فعّلها بعد إعداد Supabase Auth) ----------
-- ملاحظة: لا تفعّل RLS قبل ضبط سياسات Auth، وإلا لن يرى التطبيق أي بيانات.
-- alter table public.users enable row level security;
-- alter table public.requests enable row level security;
-- alter table public.offers enable row level security;
-- alter table public.wallets enable row level security;
-- alter table public.payments enable row level security;
-- alter table public.expenses enable row level security;
-- alter table public.ratings enable row level security;
-- alter table public.notifications enable row level security;
-- alter table public.complaints enable row level security;
-- alter table public.settings enable row level security;
-- alter table public.drivers enable row level security;
-- alter table public.trips enable row level security;
-- alter table public.delivery_photos enable row level security;
-- alter table public.permissions enable row level security;
-- (أضف سياساتك هنا حسب طريقة المصادقة التي ستستخدمها)

-- ---------- 10) أعمدة المزامنة التلقائية (مهمة — شغّلها حتى لو أنشأت الجداول قبل كده) ----------
alter table public.users add column if not exists local_id text unique;
alter table public.requests add column if not exists local_id text unique;
alter table public.offers add column if not exists local_id text unique;
alter table public.offers add column if not exists request_local_id text;
alter table public.offers add column if not exists driver_local_id text;
alter table public.expenses add column if not exists local_id text unique;
create unique index if not exists idx_users_local_id on public.users(local_id);
create unique index if not exists idx_requests_local_id on public.requests(local_id);
create unique index if not exists idx_offers_local_id on public.offers(local_id);
create unique index if not exists idx_expenses_local_id on public.expenses(local_id);

-- ---------- 11) مثال: حساب أدمن أول (غيّر البيانات قبل التشغيل) ----------
-- insert into public.users (full_name, phone, role) values ('مدير التطبيق','01xxxxxxxxx','admin');

-- ---------- 13) طلبات شحن الرصيد (سائق -> مراجعة أدمن -> موافقة) ----------
create table if not exists public.topups (
  id uuid primary key default gen_random_uuid(),
  local_id text unique,
  driver_local_id text,
  driver_id uuid references public.users(id),
  driver_name text,
  amount numeric(12,2) not null check (amount > 0),
  method text not null check (method in ('vodafone','instapay','orange','etisalat','bank')),
  target_number text,
  ussd text,
  fee numeric(12,2) not null default 0,
  net numeric(12,2) not null default 0,
  status text not null default 'pending' check (status in ('pending','approved','rejected')),
  reject_reason text,
  created_at timestamptz not null default now(),
  reviewed_at timestamptz
);
create index if not exists topups_status_idx on public.topups(status);
create index if not exists topups_driver_idx on public.topups(driver_local_id);
alter table public.topups enable row level security;
create policy if not exists "topups_select" on public.topups for select using (true);
create policy if not exists "topups_insert" on public.topups for insert with check (true);
create policy if not exists "topups_update" on public.topups for update using (true);

-- ---------- 14) إعدادات الشحن (نسبة التطبيق + أرقام المحافظ) ----------
create table if not exists public.app_settings (
  key text primary key,
  value text not null default '',
  updated_at timestamptz not null default now()
);
insert into public.app_settings (key, value) values
 ('topup_fee_pct','0'),('wallet_vodafone',''),('wallet_instapay',''),('wallet_orange',''),('wallet_etisalat',''),('wallet_bank','')
on conflict (key) do nothing;
alter table public.app_settings enable row level security;
create policy if not exists "app_settings_select" on public.app_settings for select using (true);
create policy if not exists "app_settings_write" on public.app_settings for insert with check (true);
create policy if not exists "app_settings_update" on public.app_settings for update using (true);
