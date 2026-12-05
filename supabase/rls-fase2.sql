-- ============================================================
-- RH DIGITAL — RLS Fase 2 (correção da auditoria 2026-12-05)
-- Projeto Supabase: licita-facil-ia
-- COMO APLICAR: Supabase Dashboard > SQL Editor > cole este
-- arquivo inteiro > Run.
-- NÃO apaga dados: só troca as políticas de acesso (RLS) e amplia
-- os status permitidos em rh_solicitacoes.
-- Depois de aplicar, teste: o login da Mah (admin) continua
-- funcionando e uma empresa não vê dados de outra empresa.
-- ATENÇÃO: enquanto este arquivo não for aplicado, continuam
-- valendo as políticas permissivas da Fase 1 (qualquer usuário
-- logado consegue ler/alterar dados de outras empresas por
-- chamada direta à API). Não divulgue o site para empresas
-- reais antes de aplicar.
-- ============================================================

-- ---------- 0. Status de solicitação: pendente / aprovado / recusado ----------
-- A restrição antiga só aceitava nova/em_andamento/concluida/cancelada,
-- então pedidos de assinatura com status "pendente" seriam rejeitados.
DO $$
DECLARE
  cname text;
BEGIN
  SELECT conname INTO cname
  FROM pg_constraint
  WHERE conrelid = 'public.rh_solicitacoes'::regclass
    AND contype = 'c'
    AND pg_get_constraintdef(oid) ILIKE '%status%';
  IF cname IS NOT NULL THEN
    EXECUTE 'ALTER TABLE public.rh_solicitacoes DROP CONSTRAINT ' || quote_ident(cname);
  END IF;
END $$;
ALTER TABLE public.rh_solicitacoes
  ADD CONSTRAINT rh_solicitacoes_status_check
  CHECK (status IN ('nova','em_andamento','concluida','cancelada','pendente','aprovado','recusado'));

-- ---------- 1. Funções auxiliares ----------
-- SECURITY DEFINER: leem rh_perfis sem passar pelo RLS (evita recursão
-- nas políticas). auth.uid() continua sendo o usuário da requisição.
CREATE OR REPLACE FUNCTION public.rh_is_admin()
RETURNS boolean
LANGUAGE sql
SECURITY DEFINER
STABLE
SET search_path = public
AS $$
  SELECT EXISTS (
    SELECT 1 FROM public.rh_perfis
    WHERE user_id = auth.uid() AND papel = 'admin'
  );
$$;

CREATE OR REPLACE FUNCTION public.rh_my_empresa_id()
RETURNS uuid
LANGUAGE sql
SECURITY DEFINER
STABLE
SET search_path = public
AS $$
  SELECT empresa_id FROM public.rh_perfis WHERE user_id = auth.uid() LIMIT 1;
$$;

-- ---------- 2. Remove as políticas permissivas da Fase 1 ----------
DROP POLICY IF EXISTS "rh_perfis_proprio" ON public.rh_perfis;
DROP POLICY IF EXISTS "rh_empresas_auth" ON public.rh_empresas;
DROP POLICY IF EXISTS "rh_clientes_auth" ON public.rh_clientes;
DROP POLICY IF EXISTS "rh_contratos_auth" ON public.rh_contratos;
DROP POLICY IF EXISTS "rh_assinaturas_auth" ON public.rh_assinaturas;
DROP POLICY IF EXISTS "rh_pagamentos_auth" ON public.rh_pagamentos;
DROP POLICY IF EXISTS "rh_vagas_select_publico" ON public.rh_vagas;
DROP POLICY IF EXISTS "rh_vagas_auth" ON public.rh_vagas;
DROP POLICY IF EXISTS "rh_candidatos_auth" ON public.rh_candidatos;
DROP POLICY IF EXISTS "rh_entrevistas_auth" ON public.rh_entrevistas;
DROP POLICY IF EXISTS "rh_atendimentos_auth" ON public.rh_atendimentos;
DROP POLICY IF EXISTS "rh_solicitacoes_insert_publico" ON public.rh_solicitacoes;
DROP POLICY IF EXISTS "rh_solicitacoes_auth" ON public.rh_solicitacoes;
DROP POLICY IF EXISTS "rh_funcionarios_auth" ON public.rh_funcionarios;

-- ---------- 3. rh_perfis ----------
-- Cada usuário vê e edita só o próprio perfil; admin vê todos.
-- Ninguém pode se promover a admin nem trocar de empresa ou de plano
-- sozinho: empresa_id e plano só mudam pela administradora.
CREATE POLICY "rh_perfis_select" ON public.rh_perfis
  FOR SELECT TO authenticated
  USING (user_id = auth.uid() OR public.rh_is_admin());
CREATE POLICY "rh_perfis_insert" ON public.rh_perfis
  FOR INSERT TO authenticated
  WITH CHECK (user_id = auth.uid() OR public.rh_is_admin());
CREATE POLICY "rh_perfis_update" ON public.rh_perfis
  FOR UPDATE TO authenticated
  USING (user_id = auth.uid() OR public.rh_is_admin())
  WITH CHECK (
    public.rh_is_admin()
    OR (
      user_id = auth.uid()
      AND papel = 'cliente'
      AND empresa_id IS NOT DISTINCT FROM public.rh_my_empresa_id()
      AND plano IS NOT DISTINCT FROM (SELECT plano FROM public.rh_perfis WHERE user_id = auth.uid())
    )
  );
CREATE POLICY "rh_perfis_delete" ON public.rh_perfis
  FOR DELETE TO authenticated
  USING (public.rh_is_admin());

-- ---------- 4. rh_empresas ----------
-- Ver: admin ou a própria empresa. Criar/alterar/excluir: só admin.
-- (A empresa é criada pela administradora; depois ela vincula o
-- usuário à empresa em rh_perfis.empresa_id.)
CREATE POLICY "rh_empresas_select" ON public.rh_empresas
  FOR SELECT TO authenticated
  USING (public.rh_is_admin() OR id = public.rh_my_empresa_id());
CREATE POLICY "rh_empresas_insert" ON public.rh_empresas
  FOR INSERT TO authenticated
  WITH CHECK (public.rh_is_admin());
CREATE POLICY "rh_empresas_update" ON public.rh_empresas
  FOR UPDATE TO authenticated
  USING (public.rh_is_admin())
  WITH CHECK (public.rh_is_admin());
CREATE POLICY "rh_empresas_delete" ON public.rh_empresas
  FOR DELETE TO authenticated
  USING (public.rh_is_admin());

-- ---------- 5. Tabelas da empresa (empresa_id) ----------
-- rh_clientes, rh_contratos, rh_assinaturas, rh_pagamentos,
-- rh_atendimentos e rh_funcionarios: admin vê tudo; cada empresa
-- só vê e altera os próprios registros (empresa_id = minha empresa).
CREATE POLICY "rh_clientes_select" ON public.rh_clientes
  FOR SELECT TO authenticated
  USING (public.rh_is_admin() OR empresa_id = public.rh_my_empresa_id());
CREATE POLICY "rh_clientes_insert" ON public.rh_clientes
  FOR INSERT TO authenticated
  WITH CHECK (public.rh_is_admin() OR empresa_id = public.rh_my_empresa_id());
CREATE POLICY "rh_clientes_update" ON public.rh_clientes
  FOR UPDATE TO authenticated
  USING (public.rh_is_admin() OR empresa_id = public.rh_my_empresa_id())
  WITH CHECK (public.rh_is_admin() OR empresa_id = public.rh_my_empresa_id());
CREATE POLICY "rh_clientes_delete" ON public.rh_clientes
  FOR DELETE TO authenticated
  USING (public.rh_is_admin() OR empresa_id = public.rh_my_empresa_id());

CREATE POLICY "rh_contratos_select" ON public.rh_contratos
  FOR SELECT TO authenticated
  USING (public.rh_is_admin() OR empresa_id = public.rh_my_empresa_id());
CREATE POLICY "rh_contratos_insert" ON public.rh_contratos
  FOR INSERT TO authenticated
  WITH CHECK (public.rh_is_admin() OR empresa_id = public.rh_my_empresa_id());
CREATE POLICY "rh_contratos_update" ON public.rh_contratos
  FOR UPDATE TO authenticated
  USING (public.rh_is_admin() OR empresa_id = public.rh_my_empresa_id())
  WITH CHECK (public.rh_is_admin() OR empresa_id = public.rh_my_empresa_id());
CREATE POLICY "rh_contratos_delete" ON public.rh_contratos
  FOR DELETE TO authenticated
  USING (public.rh_is_admin() OR empresa_id = public.rh_my_empresa_id());

CREATE POLICY "rh_assinaturas_select" ON public.rh_assinaturas
  FOR SELECT TO authenticated
  USING (public.rh_is_admin() OR empresa_id = public.rh_my_empresa_id());
CREATE POLICY "rh_assinaturas_insert" ON public.rh_assinaturas
  FOR INSERT TO authenticated
  WITH CHECK (public.rh_is_admin() OR empresa_id = public.rh_my_empresa_id());
CREATE POLICY "rh_assinaturas_update" ON public.rh_assinaturas
  FOR UPDATE TO authenticated
  USING (public.rh_is_admin() OR empresa_id = public.rh_my_empresa_id())
  WITH CHECK (public.rh_is_admin() OR empresa_id = public.rh_my_empresa_id());
CREATE POLICY "rh_assinaturas_delete" ON public.rh_assinaturas
  FOR DELETE TO authenticated
  USING (public.rh_is_admin() OR empresa_id = public.rh_my_empresa_id());

CREATE POLICY "rh_pagamentos_select" ON public.rh_pagamentos
  FOR SELECT TO authenticated
  USING (public.rh_is_admin() OR empresa_id = public.rh_my_empresa_id());
CREATE POLICY "rh_pagamentos_insert" ON public.rh_pagamentos
  FOR INSERT TO authenticated
  WITH CHECK (public.rh_is_admin() OR empresa_id = public.rh_my_empresa_id());
CREATE POLICY "rh_pagamentos_update" ON public.rh_pagamentos
  FOR UPDATE TO authenticated
  USING (public.rh_is_admin() OR empresa_id = public.rh_my_empresa_id())
  WITH CHECK (public.rh_is_admin() OR empresa_id = public.rh_my_empresa_id());
CREATE POLICY "rh_pagamentos_delete" ON public.rh_pagamentos
  FOR DELETE TO authenticated
  USING (public.rh_is_admin() OR empresa_id = public.rh_my_empresa_id());

CREATE POLICY "rh_atendimentos_select" ON public.rh_atendimentos
  FOR SELECT TO authenticated
  USING (public.rh_is_admin() OR empresa_id = public.rh_my_empresa_id());
CREATE POLICY "rh_atendimentos_insert" ON public.rh_atendimentos
  FOR INSERT TO authenticated
  WITH CHECK (public.rh_is_admin() OR empresa_id = public.rh_my_empresa_id());
CREATE POLICY "rh_atendimentos_update" ON public.rh_atendimentos
  FOR UPDATE TO authenticated
  USING (public.rh_is_admin() OR empresa_id = public.rh_my_empresa_id())
  WITH CHECK (public.rh_is_admin() OR empresa_id = public.rh_my_empresa_id());
CREATE POLICY "rh_atendimentos_delete" ON public.rh_atendimentos
  FOR DELETE TO authenticated
  USING (public.rh_is_admin() OR empresa_id = public.rh_my_empresa_id());

CREATE POLICY "rh_funcionarios_select" ON public.rh_funcionarios
  FOR SELECT TO authenticated
  USING (public.rh_is_admin() OR empresa_id = public.rh_my_empresa_id());
CREATE POLICY "rh_funcionarios_insert" ON public.rh_funcionarios
  FOR INSERT TO authenticated
  WITH CHECK (public.rh_is_admin() OR empresa_id = public.rh_my_empresa_id());
CREATE POLICY "rh_funcionarios_update" ON public.rh_funcionarios
  FOR UPDATE TO authenticated
  USING (public.rh_is_admin() OR empresa_id = public.rh_my_empresa_id())
  WITH CHECK (public.rh_is_admin() OR empresa_id = public.rh_my_empresa_id());
CREATE POLICY "rh_funcionarios_delete" ON public.rh_funcionarios
  FOR DELETE TO authenticated
  USING (public.rh_is_admin() OR empresa_id = public.rh_my_empresa_id());

-- ---------- 6. rh_vagas ----------
-- Vagas abertas continuam públicas (qualquer visitante vê). Vagas
-- fechadas e gestão: só admin ou a empresa dona da vaga.
CREATE POLICY "rh_vagas_select" ON public.rh_vagas
  FOR SELECT TO anon, authenticated
  USING (status = 'aberta' OR public.rh_is_admin() OR empresa_id = public.rh_my_empresa_id());
CREATE POLICY "rh_vagas_insert" ON public.rh_vagas
  FOR INSERT TO authenticated
  WITH CHECK (public.rh_is_admin() OR empresa_id = public.rh_my_empresa_id());
CREATE POLICY "rh_vagas_update" ON public.rh_vagas
  FOR UPDATE TO authenticated
  USING (public.rh_is_admin() OR empresa_id = public.rh_my_empresa_id())
  WITH CHECK (public.rh_is_admin() OR empresa_id = public.rh_my_empresa_id());
CREATE POLICY "rh_vagas_delete" ON public.rh_vagas
  FOR DELETE TO authenticated
  USING (public.rh_is_admin() OR empresa_id = public.rh_my_empresa_id());

-- ---------- 7. rh_candidatos ----------
-- O candidato pertence a uma vaga; quem vê a vaga vê o candidato.
-- Sem vaga vinculada, só a administradora gerencia o currículo.
CREATE POLICY "rh_candidatos_select" ON public.rh_candidatos
  FOR SELECT TO authenticated
  USING (
    public.rh_is_admin()
    OR EXISTS (SELECT 1 FROM public.rh_vagas v WHERE v.id = rh_candidatos.vaga_id AND v.empresa_id = public.rh_my_empresa_id())
  );
CREATE POLICY "rh_candidatos_insert" ON public.rh_candidatos
  FOR INSERT TO authenticated
  WITH CHECK (
    public.rh_is_admin()
    OR EXISTS (SELECT 1 FROM public.rh_vagas v WHERE v.id = vaga_id AND v.empresa_id = public.rh_my_empresa_id())
  );
CREATE POLICY "rh_candidatos_update" ON public.rh_candidatos
  FOR UPDATE TO authenticated
  USING (
    public.rh_is_admin()
    OR EXISTS (SELECT 1 FROM public.rh_vagas v WHERE v.id = rh_candidatos.vaga_id AND v.empresa_id = public.rh_my_empresa_id())
  )
  WITH CHECK (
    public.rh_is_admin()
    OR EXISTS (SELECT 1 FROM public.rh_vagas v WHERE v.id = vaga_id AND v.empresa_id = public.rh_my_empresa_id())
  );
CREATE POLICY "rh_candidatos_delete" ON public.rh_candidatos
  FOR DELETE TO authenticated
  USING (
    public.rh_is_admin()
    OR EXISTS (SELECT 1 FROM public.rh_vagas v WHERE v.id = rh_candidatos.vaga_id AND v.empresa_id = public.rh_my_empresa_id())
  );

-- ---------- 8. rh_entrevistas ----------
-- Visível para admin ou para a empresa dona da vaga (direta ou
-- através do candidato entrevistado).
CREATE POLICY "rh_entrevistas_select" ON public.rh_entrevistas
  FOR SELECT TO authenticated
  USING (
    public.rh_is_admin()
    OR EXISTS (SELECT 1 FROM public.rh_vagas v WHERE v.id = rh_entrevistas.vaga_id AND v.empresa_id = public.rh_my_empresa_id())
    OR EXISTS (SELECT 1 FROM public.rh_candidatos c JOIN public.rh_vagas v ON v.id = c.vaga_id WHERE c.id = rh_entrevistas.candidato_id AND v.empresa_id = public.rh_my_empresa_id())
  );
CREATE POLICY "rh_entrevistas_insert" ON public.rh_entrevistas
  FOR INSERT TO authenticated
  WITH CHECK (
    public.rh_is_admin()
    OR EXISTS (SELECT 1 FROM public.rh_vagas v WHERE v.id = vaga_id AND v.empresa_id = public.rh_my_empresa_id())
    OR EXISTS (SELECT 1 FROM public.rh_candidatos c JOIN public.rh_vagas v ON v.id = c.vaga_id WHERE c.id = candidato_id AND v.empresa_id = public.rh_my_empresa_id())
  );
CREATE POLICY "rh_entrevistas_update" ON public.rh_entrevistas
  FOR UPDATE TO authenticated
  USING (
    public.rh_is_admin()
    OR EXISTS (SELECT 1 FROM public.rh_vagas v WHERE v.id = rh_entrevistas.vaga_id AND v.empresa_id = public.rh_my_empresa_id())
    OR EXISTS (SELECT 1 FROM public.rh_candidatos c JOIN public.rh_vagas v ON v.id = c.vaga_id WHERE c.id = rh_entrevistas.candidato_id AND v.empresa_id = public.rh_my_empresa_id())
  )
  WITH CHECK (
    public.rh_is_admin()
    OR EXISTS (SELECT 1 FROM public.rh_vagas v WHERE v.id = vaga_id AND v.empresa_id = public.rh_my_empresa_id())
    OR EXISTS (SELECT 1 FROM public.rh_candidatos c JOIN public.rh_vagas v ON v.id = c.vaga_id WHERE c.id = candidato_id AND v.empresa_id = public.rh_my_empresa_id())
  );
CREATE POLICY "rh_entrevistas_delete" ON public.rh_entrevistas
  FOR DELETE TO authenticated
  USING (
    public.rh_is_admin()
    OR EXISTS (SELECT 1 FROM public.rh_vagas v WHERE v.id = rh_entrevistas.vaga_id AND v.empresa_id = public.rh_my_empresa_id())
    OR EXISTS (SELECT 1 FROM public.rh_candidatos c JOIN public.rh_vagas v ON v.id = c.vaga_id WHERE c.id = rh_entrevistas.candidato_id AND v.empresa_id = public.rh_my_empresa_id())
  );

-- ---------- 9. rh_solicitacoes ----------
-- Leitura: admin, a empresa dona ou quem pediu (pelo próprio e-mail).
-- Criação: qualquer visitante (pedido de plano/serviço sem login) ou
-- usuário logado pedindo para si; o status inicial só pode ser
-- "pendente" ou "nova" e a empresa informada tem que ser a própria.
-- Alteração: admin pode tudo; empresa/solicitante só pode editar o
-- próprio pedido sem aprová-lo (status final só pendente/nova/cancelada).
-- Exclusão: só admin.
CREATE POLICY "rh_solicitacoes_select" ON public.rh_solicitacoes
  FOR SELECT TO authenticated
  USING (
    public.rh_is_admin()
    OR empresa_id = public.rh_my_empresa_id()
    OR solicitante_email = auth.email()
  );
CREATE POLICY "rh_solicitacoes_insert" ON public.rh_solicitacoes
  FOR INSERT TO anon, authenticated
  WITH CHECK (
    status IN ('pendente','nova')
    AND (empresa_id IS NULL OR empresa_id = public.rh_my_empresa_id() OR public.rh_is_admin())
    AND (auth.uid() IS NULL OR solicitante_email = auth.email() OR public.rh_is_admin())
  );
CREATE POLICY "rh_solicitacoes_update" ON public.rh_solicitacoes
  FOR UPDATE TO authenticated
  USING (
    public.rh_is_admin()
    OR empresa_id = public.rh_my_empresa_id()
    OR solicitante_email = auth.email()
  )
  WITH CHECK (
    public.rh_is_admin()
    OR (
      (empresa_id = public.rh_my_empresa_id() OR solicitante_email = auth.email())
      AND status IN ('pendente','nova','cancelada')
    )
  );
CREATE POLICY "rh_solicitacoes_delete" ON public.rh_solicitacoes
  FOR DELETE TO authenticated
  USING (public.rh_is_admin());

-- ---------- 10. Permissões explícitas (idempotentes) ----------
GRANT SELECT, INSERT, UPDATE, DELETE ON
  public.rh_perfis, public.rh_empresas, public.rh_clientes,
  public.rh_contratos, public.rh_assinaturas, public.rh_pagamentos,
  public.rh_vagas, public.rh_candidatos, public.rh_entrevistas,
  public.rh_atendimentos, public.rh_solicitacoes, public.rh_funcionarios
TO authenticated;
GRANT SELECT ON public.rh_vagas TO anon;
GRANT INSERT ON public.rh_solicitacoes TO anon;

-- ---------- Verificação (rode depois, uma por vez) ----------
-- SELECT count(*) FROM pg_policies WHERE schemaname = 'public' AND tablename LIKE 'rh\_%';
-- SELECT tablename, policyname FROM pg_policies WHERE schemaname = 'public' AND tablename LIKE 'rh\_%' ORDER BY tablename, policyname;
-- SELECT conname FROM pg_constraint WHERE conrelid = 'public.rh_solicitacoes'::regclass AND contype = 'c';
