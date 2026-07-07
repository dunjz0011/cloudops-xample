create table if not exists healthcheck_events (
  id bigserial primary key,
  message text not null,
  created_at timestamptz not null default now()
);

insert into healthcheck_events (message)
values ('cloudops-learning migration initialized');
