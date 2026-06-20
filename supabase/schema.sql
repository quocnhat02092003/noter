create table if not exists public.tasks (
  id text primary key,
  user_id uuid not null references auth.users(id) on delete cascade,
  title text not null,
  note text,
  context integer not null,
  status integer not null default 0,
  priority integer not null default 1,
  due_at timestamptz,
  remind_at timestamptz,
  created_at timestamptz not null,
  updated_at timestamptz not null,
  is_deleted boolean not null default false
);

create table if not exists public.notes (
  id text primary key,
  user_id uuid not null references auth.users(id) on delete cascade,
  title text not null default '',
  type integer not null,
  content_text text,
  content_preview text,
  ocr_text text,
  context integer not null,
  created_at timestamptz not null,
  updated_at timestamptz not null,
  is_deleted boolean not null default false
);

create table if not exists public.ink_strokes (
  id text primary key,
  user_id uuid not null references auth.users(id) on delete cascade,
  note_id text not null references public.notes(id) on delete cascade,
  page_index integer not null default 0,
  points_json text not null,
  color integer not null,
  stroke_width double precision not null default 4,
  created_at timestamptz not null,
  updated_at timestamptz not null,
  is_deleted boolean not null default false
);

create table if not exists public.task_note_links (
  id text primary key,
  user_id uuid not null references auth.users(id) on delete cascade,
  task_id text not null references public.tasks(id) on delete cascade,
  note_id text not null references public.notes(id) on delete cascade,
  created_at timestamptz not null,
  updated_at timestamptz not null,
  is_deleted boolean not null default false,
  unique (user_id, task_id, note_id)
);

alter table public.tasks enable row level security;
alter table public.notes enable row level security;
alter table public.ink_strokes enable row level security;
alter table public.task_note_links enable row level security;

create policy "tasks_owner_all" on public.tasks
  for all using (auth.uid() = user_id)
  with check (auth.uid() = user_id);

create policy "notes_owner_all" on public.notes
  for all using (auth.uid() = user_id)
  with check (auth.uid() = user_id);

create policy "ink_strokes_owner_all" on public.ink_strokes
  for all using (auth.uid() = user_id)
  with check (auth.uid() = user_id);

create policy "task_note_links_owner_all" on public.task_note_links
  for all using (auth.uid() = user_id)
  with check (auth.uid() = user_id);

create index if not exists tasks_user_updated_idx
  on public.tasks (user_id, updated_at desc);

create index if not exists notes_user_updated_idx
  on public.notes (user_id, updated_at desc);

create index if not exists ink_strokes_user_updated_idx
  on public.ink_strokes (user_id, updated_at desc);

create index if not exists task_note_links_user_updated_idx
  on public.task_note_links (user_id, updated_at desc);
