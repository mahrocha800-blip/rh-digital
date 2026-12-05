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
  status text default 'nova' check (status in ('nova','em_andamento','concluida','cancelada','pendente','aprovado','recusado')),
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
-- RLS (Row Level Security) — Fase 2 (corrigido na auditoria 2026-12-05)
-- Cada empresa só vê e altera os PRÓPRIOS dados (empresa_id do
-- perfil). A administradora (papel='admin') vê tudo. Vagas abertas
-- continuam públicas e visitantes sem login podem enviar solicitações.
-- Para bancos já criados com a Fase 1, aplique supabase/rls-fase2.sql
-- (que remove as políticas antigas e amplia os status).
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

-- Funções auxiliares (SECURITY DEFINER: leem rh_perfis sem passar
-- pelo RLS, evitando recursão nas políticas).
create or replace function public.rh_is_admin()
returns boolean language sql security definer stable set search_path = public
as $$ select exists (select 1 from public.rh_perfis where user_id = auth.uid() and papel = 'admin'); $$;

create or replace function public.rh_my_empresa_id()
returns uuid language sql security definer stable set search_path = public
as $$ select empresa_id from public.rh_perfis where user_id = auth.uid() limit 1; $$;

-- rh_perfis: cada usuário vê/edita só o próprio perfil; admin vê todos.
-- Ninguém se promove a admin nem troca de empresa/plano sozinho.
create policy "rh_perfis_select" on public.rh_perfis
  for select to authenticated
  using (user_id = auth.uid() or public.rh_is_admin());
create policy "rh_perfis_insert" on public.rh_perfis
  for insert to authenticated
  with check (user_id = auth.uid() or public.rh_is_admin());
create policy "rh_perfis_update" on public.rh_perfis
  for update to authenticated
  using (user_id = auth.uid() or public.rh_is_admin())
  with check (
    public.rh_is_admin()
    or (
      user_id = auth.uid()
      and papel = 'cliente'
      and empresa_id is not distinct from public.rh_my_empresa_id()
      and plano is not distinct from (select plano from public.rh_perfis where user_id = auth.uid())
    )
  );
create policy "rh_perfis_delete" on public.rh_perfis
  for delete to authenticated
  using (public.rh_is_admin());

-- rh_empresas: ver a própria ou como admin; criar/alterar/excluir: só admin.
create policy "rh_empresas_select" on public.rh_empresas
  for select to authenticated
  using (public.rh_is_admin() or id = public.rh_my_empresa_id());
create policy "rh_empresas_insert" on public.rh_empresas
  for insert to authenticated
  with check (public.rh_is_admin());
create policy "rh_empresas_update" on public.rh_empresas
  for update to authenticated
  using (public.rh_is_admin())
  with check (public.rh_is_admin());
create policy "rh_empresas_delete" on public.rh_empresas
  for delete to authenticated
  using (public.rh_is_admin());

-- Tabelas da empresa (empresa_id): admin vê tudo; cada empresa só os próprios.
create policy "rh_clientes_select" on public.rh_clientes
  for select to authenticated using (public.rh_is_admin() or empresa_id = public.rh_my_empresa_id());
create policy "rh_clientes_insert" on public.rh_clientes
  for insert to authenticated with check (public.rh_is_admin() or empresa_id = public.rh_my_empresa_id());
create policy "rh_clientes_update" on public.rh_clientes
  for update to authenticated using (public.rh_is_admin() or empresa_id = public.rh_my_empresa_id()) with check (public.rh_is_admin() or empresa_id = public.rh_my_empresa_id());
create policy "rh_clientes_delete" on public.rh_clientes
  for delete to authenticated using (public.rh_is_admin() or empresa_id = public.rh_my_empresa_id());

create policy "rh_contratos_select" on public.rh_contratos
  for select to authenticated using (public.rh_is_admin() or empresa_id = public.rh_my_empresa_id());
create policy "rh_contratos_insert" on public.rh_contratos
  for insert to authenticated with check (public.rh_is_admin() or empresa_id = public.rh_my_empresa_id());
create policy "rh_contratos_update" on public.rh_contratos
  for update to authenticated using (public.rh_is_admin() or empresa_id = public.rh_my_empresa_id()) with check (public.rh_is_admin() or empresa_id = public.rh_my_empresa_id());
create policy "rh_contratos_delete" on public.rh_contratos
  for delete to authenticated using (public.rh_is_admin() or empresa_id = public.rh_my_empresa_id());

create policy "rh_assinaturas_select" on public.rh_assinaturas
  for select to authenticated using (public.rh_is_admin() or empresa_id = public.rh_my_empresa_id());
create policy "rh_assinaturas_insert" on public.rh_assinaturas
  for insert to authenticated with check (public.rh_is_admin() or empresa_id = public.rh_my_empresa_id());
create policy "rh_assinaturas_update" on public.rh_assinaturas
  for update to authenticated using (public.rh_is_admin() or empresa_id = public.rh_my_empresa_id()) with check (public.rh_is_admin() or empresa_id = public.rh_my_empresa_id());
create policy "rh_assinaturas_delete" on public.rh_assinaturas
  for delete to authenticated using (public.rh_is_admin() or empresa_id = public.rh_my_empresa_id());

create policy "rh_pagamentos_select" on public.rh_pagamentos
  for select to authenticated using (public.rh_is_admin() or empresa_id = public.rh_my_empresa_id());
create policy "rh_pagamentos_insert" on public.rh_pagamentos
  for insert to authenticated with check (public.rh_is_admin() or empresa_id = public.rh_my_empresa_id());
create policy "rh_pagamentos_update" on public.rh_pagamentos
  for update to authenticated using (public.rh_is_admin() or empresa_id = public.rh_my_empresa_id()) with check (public.rh_is_admin() or empresa_id = public.rh_my_empresa_id());
create policy "rh_pagamentos_delete" on public.rh_pagamentos
  for delete to authenticated using (public.rh_is_admin() or empresa_id = public.rh_my_empresa_id());

create policy "rh_atendimentos_select" on public.rh_atendimentos
  for select to authenticated using (public.rh_is_admin() or empresa_id = public.rh_my_empresa_id());
create policy "rh_atendimentos_insert" on public.rh_atendimentos
  for insert to authenticated with check (public.rh_is_admin() or empresa_id = public.rh_my_empresa_id());
create policy "rh_atendimentos_update" on public.rh_atendimentos
  for update to authenticated using (public.rh_is_admin() or empresa_id = public.rh_my_empresa_id()) with check (public.rh_is_admin() or empresa_id = public.rh_my_empresa_id());
create policy "rh_atendimentos_delete" on public.rh_atendimentos
  for delete to authenticated
  using (public.rh_is_admin() or empresa_id = public.rh_my_empresa_id());

create policy "rh_funcionarios_select" on public.rh_funcionarios
  for select to authenticated using (public.rh_is_admin() or empresa_id = public.rh_my_empresa_id());
create policy "rh_funcionarios_insert" on public.rh_funcionarios
  for insert to authenticated with check (public.rh_is_admin() or empresa_id = public.rh_my_empresa_id());
create policy "rh_funcionarios_update" on public.rh_funcionarios
  for update to authenticated using (public.rh_is_admin() or empresa_id = public.rh_my_empresa_id()) with check (public.rh_is_admin() or empresa_id = public.rh_my_empresa_id());
create policy "rh_funcionarios_delete" on public.rh_funcionarios
  for delete to authenticated using (public.rh_is_admin() or empresa_id = public.rh_my_empresa_id());

-- rh_vagas: vagas abertas são públicas; gestão só admin ou empresa dona.
create policy "rh_vagas_select" on public.rh_vagas
  for select to anon, authenticated
  using (status = 'aberta' or public.rh_is_admin() or empresa_id = public.rh_my_empresa_id());
create policy "rh_vagas_insert" on public.rh_vagas
  for insert to authenticated
  with check (public.rh_is_admin() or empresa_id = public.rh_my_empresa_id());
create policy "rh_vagas_update" on public.rh_vagas
  for update to authenticated
  using (public.rh_is_admin() or empresa_id = public.rh_my_empresa_id())
  with check (public.rh_is_admin() or empresa_id = public.rh_my_empresa_id());
create policy "rh_vagas_delete" on public.rh_vagas
  for delete to authenticated
  using (public.rh_is_admin() or empresa_id = public.rh_my_empresa_id());

-- rh_candidatos: quem vê a vaga vê o candidato; sem vaga, só admin.
create policy "rh_candidatos_select" on public.rh_candidatos
  for select to authenticated
  using (public.rh_is_admin() or exists (select 1 from public.rh_vagas v where v.id = rh_candidatos.vaga_id and v.empresa_id = public.rh_my_empresa_id()));
create policy "rh_candidatos_insert" on public.rh_candidatos
  for insert to authenticated
  with check (public.rh_is_admin() or exists (select 1 from public.rh_vagas v where v.id = vaga_id and v.empresa_id = public.rh_my_empresa_id()));
create policy "rh_candidatos_update" on public.rh_candidatos
  for update to authenticated
  using (public.rh_is_admin() or exists (select 1 from public.rh_vagas v where v.id = rh_candidatos.vaga_id and v.empresa_id = public.rh_my_empresa_id()))
  with check (public.rh_is_admin() or exists (select 1 from public.rh_vagas v where v.id = vaga_id and v.empresa_id = public.rh_my_empresa_id()));
create policy "rh_candidatos_delete" on public.rh_candidatos
  for delete to authenticated
  using (public.rh_is_admin() or exists (select 1 from public.rh_vagas v where v.id = rh_candidatos.vaga_id and v.empresa_id = public.rh_my_empresa_id()));

-- rh_entrevistas: admin ou empresa dona da vaga (direta ou via candidato).
create policy "rh_entrevistas_select" on public.rh_entrevistas
  for select to authenticated
  using (
    public.rh_is_admin()
    or exists (select 1 from public.rh_vagas v where v.id = rh_entrevistas.vaga_id and v.empresa_id = public.rh_my_empresa_id())
    or exists (select 1 from public.rh_candidatos c join public.rh_vagas v on v.id = c.vaga_id where c.id = rh_entrevistas.candidato_id and v.empresa_id = public.rh_my_empresa_id())
  );
create policy "rh_entrevistas_insert" on public.rh_entrevistas
  for insert to authenticated
  with check (
    public.rh_is_admin()
    or exists (select 1 from public.rh_vagas v where v.id = vaga_id and v.empresa_id = public.rh_my_empresa_id())
    or exists (select 1 from public.rh_candidatos c join public.rh_vagas v on v.id = c.vaga_id where c.id = candidato_id and v.empresa_id = public.rh_my_empresa_id())
  );
create policy "rh_entrevistas_update" on public.rh_entrevistas
  for update to authenticated
  using (
    public.rh_is_admin()
    or exists (select 1 from public.rh_vagas v where v.id = rh_entrevistas.vaga_id and v.empresa_id = public.rh_my_empresa_id())
    or exists (select 1 from public.rh_candidatos c join public.rh_vagas v on v.id = c.vaga_id where c.id = rh_entrevistas.candidato_id and v.empresa_id = public.rh_my_empresa_id())
  )
  with check (
    public.rh_is_admin()
    or exists (select 1 from public.rh_vagas v where v.id = vaga_id and v.empresa_id = public.rh_my_empresa_id())
    or exists (select 1 from public.rh_candidatos c join public.rh_vagas v on v.id = c.vaga_id where c.id = candidato_id and v.empresa_id = public.rh_my_empresa_id())
  );
create policy "rh_entrevistas_delete" on public.rh_entrevistas
  for delete to authenticated
  using (
    public.rh_is_admin()
    or exists (select 1 from public.rh_vagas v where v.id = rh_entrevistas.vaga_id and v.empresa_id = public.rh_my_empresa_id())
    or exists (select 1 from public.rh_candidatos c join public.rh_vagas v on v.id = c.vaga_id where c.id = rh_entrevistas.candidato_id and v.empresa_id = public.rh_my_empresa_id())
  );

-- rh_solicitacoes: leitura para admin, empresa dona ou quem pediu;
-- criação aberta (visitante ou logado pedindo para si), status inicial
-- só "pendente" ou "nova"; aprovar/recusar só a administradora.
create policy "rh_solicitacoes_select" on public.rh_solicitacoes
  for select to authenticated
  using (public.rh_is_admin() or empresa_id = public.rh_my_empresa_id() or solicitante_email = auth.email());
create policy "rh_solicitacoes_insert" on public.rh_solicitacoes
  for insert to anon, authenticated
  with check (
    status in ('pendente','nova')
    and (empresa_id is null or empresa_id = public.rh_my_empresa_id() or public.rh_is_admin())
    and (auth.uid() is null or solicitante_email = auth.email() or public.rh_is_admin())
  );
create policy "rh_solicitacoes_update" on public.rh_solicitacoes
  for update to authenticated
  using (public.rh_is_admin() or empresa_id = public.rh_my_empresa_id() or solicitante_email = auth.email())
  with check (
    public.rh_is_admin()
    or ((empresa_id = public.rh_my_empresa_id() or solicitante_email = auth.email()) and status in ('pendente','nova','cancelada'))
  );
create policy "rh_solicitacoes_delete" on public.rh_solicitacoes
  for delete to authenticated
  using (public.rh_is_admin());

grant select, insert, update, delete on
  public.rh_perfis, public.rh_empresas, public.rh_clientes,
  public.rh_contratos, public.rh_assinaturas, public.rh_pagamentos,
  public.rh_vagas, public.rh_candidatos, public.rh_entrevistas,
  public.rh_atendimentos, public.rh_solicitacoes, public.rh_funcionarios
to authenticated;
grant select on public.rh_vagas to anon;
grant insert on public.rh_solicitacoes to anon;
