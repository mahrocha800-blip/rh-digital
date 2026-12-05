# RH DIGITAL — Recursos Humanos e Gestão de Pessoas

Plataforma de RH e consultoria online da Mah Rocha: site institucional, área do cliente e painel administrativo para prestar serviços de RH remotamente e vender gestão de pessoas por assinatura.

- **Site:** https://rh-digital-rai-c8f0.vercel.app/
- **Cores:** azul-marinho, branco e dourado. Logotipo com as iniciais **RH**.
- **Idioma:** português brasileiro. Responsivo e mobile-first.

## O que está pronto (Fase 1)

- Site institucional: Início, Sobre, Serviços (9 serviços), Soluções para empresas, Planos e preços, Área do cliente e Contato pelo WhatsApp.
- Planos: Básico R$ 49,90/mês, Pro R$ 99,90/mês, Premium R$ 199,90/mês — **sem cobrança real nesta fase**. Ao escolher um plano, a assinatura é registrada como solicitação e ativada após contato e confirmação.
- Login real com Supabase Auth (e-mail/senha e Google — ver nota abaixo), com perfil de administradora separado de cliente/empresa. Recuperação de senha por e-mail ("Esqueci minha senha").
- Pedidos de plano sempre salvos em `rh_solicitacoes` (status pendente/aprovado/recusado) e visíveis no painel administrativo — inclusive para quem já está logado. O perfil é criado automaticamente no primeiro login.
- Painel administrativo: empresas, clientes, contratos, assinaturas, financeiro, pagamentos, vagas, currículos (candidatos), entrevistas, atendimentos, solicitações e relatórios.
- Área do cliente/empresa: minhas solicitações, vagas abertas e meus dados.
- Banco de dados: projeto Supabase `licita-facil-ia` (o mesmo do Licita Fácil IA), tabelas novas prefixadas `rh_` (ver `supabase/schema.sql`). Isolamento por empresa garantido pelas políticas RLS (ver `supabase/rls-fase2.sql`): cada empresa só vê e altera os próprios dados; a administradora vê tudo.

> **Google:** o botão "Entrar com o Google" existe no site, mas o provedor Google precisa estar habilitado no Supabase (Authentication → Providers → Google, com Client ID e Secret do Google Cloud). Enquanto não estiver habilitado, o login por e-mail/senha continua funcionando normalmente.

## Banco de dados — estado atual

As 12 tabelas `rh_*` já foram criadas no Supabase (projeto **licita-facil-ia**) e o perfil de administradora da Mah já existe (`mahrocha800@gmail.com`, papel `admin`).

Falta aplicar a correção das políticas de segurança (RLS Fase 2), que está pronta em `supabase/rls-fase2.sql`:

1. Abra o Supabase Dashboard → projeto **licita-facil-ia** → SQL Editor.
2. Cole o conteúdo de `supabase/rls-fase2.sql` e clique em **Run**.
3. Confirme com: `select count(*) from pg_policies where schemaname = 'public' and tablename like 'rh\_%';` — deve retornar 48 políticas.

Enquanto esse arquivo não for aplicado, continuam valendo as políticas permissivas da Fase 1. Não divulgue o site para empresas reais antes de aplicar.

O Site URL e os Redirect URLs do Supabase já apontam para https://rh-digital-rai-c8f0.vercel.app/ (os links de confirmação e de recuperação de senha voltam para o site, não para localhost).

## Tecnologia (tudo gratuito)

- Site estático em HTML/CSS/JS puro, hospedado na Vercel.
- Autenticação e banco: Supabase (projeto existente `licita-facil-ia`, plano Free, região São Paulo).
- A chave anon do Supabase é pública por projeto e vai no frontend — nenhuma chave secreta está no código.

## Limitações conhecidas

- Sem cobrança real (Pix/cartão) — prevista para a Fase 4, somente com autorização. Os pedidos de plano chegam como solicitações no painel; a ativação da assinatura é manual, pela administradora.
- Sem automações (notificações, lembretes, WhatsApp automático) — Fase 4.
- Para vincular um usuário a uma empresa, a administradora cria a empresa no painel e depois vincula o perfil em `rh_perfis.empresa_id` (SQL ou painel do Supabase) — ainda não há tela para isso no painel.
- PWA: manifesto incluído; instalação como aplicativo é validada na Fase 5.

## Próximas fases

- **Fase 2:** Portal das empresas, cadastro de funcionários e recrutamento completo.
- **Fase 3:** Solicitação e gestão de serviços de RH.
- **Fase 4:** Assinaturas, pagamentos (Pix/cartão, ambiente de testes) e automações.
- **Fase 5:** Testes completos, segurança e publicação definitiva.

## Desenvolvimento

- Repositório GitHub: `mahrocha800-blip/rh-digital` (público, branch `main`).
- Projeto Vercel: `rh-digital`, ligado ao GitHub (deploy automático a cada push na `main`).
- Não alterar, excluir ou sobrescrever os projetos existentes (Licita Fácil IA, loja de e-books, modelo de site).
