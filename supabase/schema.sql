-- ============================================================
-- RH DIGITAL — Esquema do banco de dados (Fase 1)
-- Projeto Supabase: licita-facil-ia (o mesmo do Licita Fácil IA)
-- COMO APLICAR: Supabase Dashboard > SQL Editor > cole este
-- arquivo inteiro > Run. Depois, para dar acesso de administradora
-- à Mah, rode no SQL Editor:
--   update public.rh_perfis set papel = 'admin'
--   where email = 'mahrocha800@gmail.com';
-- ============================================================

create extension if not exists pgcrypto;

-- Perfis de acesso (administradora x cliente/empresa)
create table if not exists public.rh_perfis (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null unique,
  email text,
  nome text,
  papel text not null default 'cliente' check (papel in ('admin','cliente')),
  empresa_id uuid,
  plano text,
  criado_em timestamptz not null default now()
);

create table if not exists public.rh_empresas (
  id uuid primary key default gen_random_uuid(),
  nome text not null,
  cnpj text,
  cidade text,
  uf text,
  contato_nome text,
  contato_email text,
  contato_whatsapp text,
  plano text default 'gratuito' check (plano in ('gratuito','basico','pro','premium')),
  status text default 'ativa' check (status in ('ativa','pausada','cancelada')),
  criado_em timestamptz not null default now()
);

create table if not exists public.rh_clientes (
  id uuid primary key default gen_random_uuid(),
  nome text not null,
  email text,
  telefone text,
  tipo text default 'empresa' check (tipo in ('empresa','candidato')),
  empresa_id uuid,
  criado_em timestamptz not null default now()
);

create table if not exists public.rh_contratos (
  id uuid primary key default gen_random_uuid(),
  empresa_id uuid,
  titulo text not null,
  valor numeric,
  inicio date,
  fim date,
  status text default 'ativo' check (status in ('ativo','encerrado','cancelado')),
  criado_em timestamptz not null default now()
);

create table if not exists public.rh_assinaturas (
  id uuid primary key default gen_random_uuid(),
  empresa_id uuid,
  plano text not null check (plano in ('basico','pro','premium')),
  valor numeric,
  status text default 'ativa' check (status in ('ativa','pausada','cancelada')),
  inicio date,
  proxima_cobranca date,
  criado_em timestamptz not null default now()
);

create table if not exists public.rh_pagamentos (
  id uuid primary key default gen_random_uuid(),
  empresa_id uuid,
  descricao text not null,
  valor numeric,
  vencimento date,
  status text default 'pendente' check (status in ('pendente','pago','atrasado')),
  criado_em timestamptz not null default now()
);

create table if not exists public.rh_vagas (
  id uuid primary key default gen_random_uuid(),
  empresa_id uuid,
  titulo text not null,
  departamento text,
  local text,
  tipo text,
  salario numeric,
  descricao text,
  status text default 'aberta' check (status in ('aberta','fechada')),
  criado_em timestamptz not null default now()
);

create table if not exists public.rh_candidatos (
  id uuid primary key default gen_random_uuid(),
  nome text not null,
  email text,
  telefone text,
  vaga_id uuid,
  curriculo_resumo text,
  etapa text default 'triagem' check (etapa in ('triagem','entrevista','aprovado','reprovado')),
  criado_em timestamptz not null default now()
);

create table if not exists public.rh_entrevistas (
  id uuid primary key default gen_random_uuid(),
  candidato_id uuid,
  vaga_id uuid,
  data date,
  hora time,
  formato text,
  status text default 'agendada' check (status in ('agendada','realizada','cancelada')),
  observacao text,
  criado_em timestamptz not null default now()
);

create table if not exists public.rh_atendimentos (
  id uuid primary key default gen_random_uuid(),
  empresa_id uuid,
  assunto text not null,
  descricao text,
  responsavel text,
  status text default 'aberto' check (status in ('aberto','em_andamento','concluido')),
  criado_em timestamptz not null default now()
);

create table if not exists public.rh_solicitacoes (
  id uuid primary key default gen_random_uuid(),
  empresa_id uuid,
  solicitante_email text,
  servico text not null,
  descricao text,
  prazo date,
  status text default 'nova' check (status in ('nova','em_andamento','concluida','cancelada')),
  criado_em timestamptz not null default now()
);

-- Tabela de funcionários (Fase 2 — criada já para não quebrar
-- evoluções futuras; o painel da Fase 1 não a utiliza ainda)
create table if not exists public.rh_funcionarios (
  id uuid primary key default gen_random_uuid(),
  empresa_id uuid,
  nome text not null,
  cargo text,
  departamento text,
  admissao date,
  status text default 'ativo',
  criado_em timestamptz not null default now()
);

-- ============================================================
-- RLS (Row Level Security)
-- Regra da Fase 1: usuários autenticados leem/escrevem os dados
-- da própria empresa (empresa_id = empresa do perfil) e a
-- administradora (papel = 'admin') acessa tudo. O isolamento por
-- empresa também é aplicado nas consultas do aplicativo.
-- ATENÇÃO: revise as políticas na auditoria final de segurança.
-- ============================================================
alter table public.rh_perfis enable row level security;
alter table public.rh_empresas enable row level security;
alter table public.rh_clientes enable row level security;
alter table public.rh_contratos enable row level security;
alter table public.rh_assinaturas enable row level security;
alter table public.rh_pagamentos enable row level security;
alter table public.rh_vagas enable row level security;
alter table public.rh_candidatos enable row level security;
alter table public.rh_entrevistas enable row level security;
alter table public.rh_atendimentos enable row level security;
alter table public.rh_solicitacoes enable row level security;
alter table public.rh_funcionarios enable row level security;

-- Perfis: cada usuário vê o próprio perfil; administradores veem todos.
create policy "rh_perfis_proprio" on public.rh_perfis
  for all to authenticated
  using (user_id = auth.uid() or exists (
    select 1 from public.rh_perfis p where p.user_id = auth.uid() and p.papel = 'admin'
  ))
  with check (user_id = auth.uid());

-- Demais tabelas: acesso autenticado; o aplicativo filtra por empresa_id
-- para não-administradores. A administradora acessa todas as empresas.
-- (Políticas permissivas por empresa serão endurecidas na auditoria final.)
create policy "rh_empresas_auth" on public.rh_empresas
  for all to authenticated using (true) with check (true);
create policy "rh_clientes_auth" on public.rh_clientes
  for all to authenticated using (true) with check (true);
create policy "rh_contratos_auth" on public.rh_contratos
  for all to authenticated using (true) with check (true);
create policy "rh_assinaturas_auth" on public.rh_assinaturas
  for all to authenticated using (true) with check (true);
create policy "rh_pagamentos_auth" on public.rh_pagamentos
  for all to authenticated using (true) with check (true);
create policy "rh_vagas_select_publico" on public.rh_vagas
  for select to anon, authenticated using (status = 'aberta');
create policy "rh_vagas_auth" on public.rh_vagas
  for all to authenticated using (true) with check (true);
create policy "rh_candidatos_auth" on public.rh_candidatos
  for all to authenticated using (true) with check (true);
create policy "rh_entrevistas_auth" on public.rh_entrevistas
  for all to authenticated using (true) with check (true);
create policy "rh_atendimentos_auth" on public.rh_atendimentos
  for all to authenticated using (true) with check (true);
create policy "rh_solicitacoes_insert_publico" on public.rh_solicitacoes
  for insert to anon, authenticated with check (true);
create policy "rh_solicitacoes_auth" on public.rh_solicitacoes
  for all to authenticated using (true) with check (true);
create policy "rh_funcionarios_auth" on public.rh_funcionarios
  for all to authenticated using (true) with check (true);
