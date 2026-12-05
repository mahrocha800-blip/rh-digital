# RH DIGITAL — Recursos Humanos e Gestão de Pessoas

Plataforma de RH e consultoria online da Mah Rocha: site institucional, área do cliente e painel administrativo para prestar serviços de RH remotamente e vender gestão de pessoas por assinatura.

- **Site:** https://rh-digital-rai-c8f0.vercel.app/
- **Cores:** azul-marinho, branco e dourado. Logotipo com as iniciais **RH**.
- **Idioma:** português brasileiro. Responsivo e mobile-first.

## O que está pronto (Fase 1)

- Site institucional: Início, Sobre, Serviços (9 serviços), Soluções para empresas, Planos e preços, Área do cliente e Contato pelo WhatsApp.
- Planos: Básico R$ 49,90/mês, Pro R$ 99,90/mês, Premium R$ 199,90/mês — **sem cobrança real nesta fase**. Ao escolher um plano, a assinatura é registrada como solicitação e ativada após contato e confirmação.
- Login real com Supabase Auth (e-mail/senha), com perfil de administradora separado de cliente/empresa.
- Painel administrativo: empresas, clientes, contratos, assinaturas, financeiro, pagamentos, vagas, currículos (candidatos), entrevistas, atendimentos, solicitações e relatórios.
- Área do cliente/empresa: minhas solicitações, vagas abertas e meus dados.
- Banco de dados: projeto Supabase `licita-facil-ia` (o mesmo do Licita Fácil IA), tabelas novas prefixadas `rh_` (ver `supabase/schema.sql`). Os dados de cada empresa são separados por `empresa_id` nas consultas.

## Banco de dados — passo obrigatório

As tabelas ainda **não** foram criadas no Supabase. Para ativar o banco compartilhado:

1. Abra o Supabase Dashboard → projeto **licita-facil-ia** → SQL Editor.
2. Cole o conteúdo de `supabase/schema.sql` e clique em **Run**.
3. Para dar acesso de administradora à Mah, rode:
   ```sql
   update public.rh_perfis set papel = 'admin' where email = 'mahrocha800@gmail.com';
   ```
4. Recarregue o site.

Enquanto as tabelas não existirem, o painel funciona em **modo local** (dados salvos apenas no navegador) e mostra um aviso. O login (Supabase Auth) funciona independentemente das tabelas.

## Tecnologia (tudo gratuito)

- Site estático em HTML/CSS/JS puro, hospedado na Vercel.
- Autenticação e banco: Supabase (projeto existente `licita-facil-ia`, plano Free, região São Paulo).
- A chave anon do Supabase é pública por projeto e vai no frontend — nenhuma chave secreta está no código.

## Limitações conhecidas (Fase 1)

- Sem cobrança real (Pix/cartão) — prevista para a Fase 4, somente com autorização.
- Sem automações (notificações, lembretes, WhatsApp automático) — Fase 4.
- As políticas RLS das tabelas `rh_*` são permissivas para usuários autenticados e devem ser endurecidas na auditoria final de segurança.
- O isolamento entre empresas é feito por `empresa_id` nas consultas do aplicativo.
- PWA: manifesto incluído; instalação como aplicativo é validada na Fase 5.

## Próximas fases

- **Fase 2:** Portal das empresas, cadastro de funcionários e recrutamento completo.
- **Fase 3:** Solicitação e gestão de serviços de RH.
- **Fase 4:** Assinaturas, pagamentos (Pix/cartão, ambiente de testes) e automações.
- **Fase 5:** Testes completos, segurança e publicação definitiva.

## Desenvolvimento

- Repositório GitHub: `mahrocha800-blip/rh-digital` (a criar — o GitHub App não tem permissão para criar repositórios; criar pelo navegador e enviar os arquivos de `~/workspace/rh-digital/`).
- Projeto Vercel: `rh-digital`.
- Não alterar, excluir ou sobrescrever os projetos existentes (Licita Fácil IA, loja de e-books, modelo de site).
