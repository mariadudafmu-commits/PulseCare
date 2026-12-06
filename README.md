# PulseCare: Bem-Estar ao Seu Ritmo

O **PulseCare** é uma aplicação móvel para Android voltada para o acompanhamento preventivo do bem-estar emocional, criada especialmente para estudantes universitários e jovens profissionais.

---

## O Problema

O aumento do estresse, da ansiedade e da exaustão emocional tornou-se uma realidade alarmante entre estudantes e jovens profissionais.
* **Rotinas aceleradas:** A pressão acadêmica e profissional constante reduz o tempo disponível para o autocuidado.
* **Sinais ignorados:** Os primeiros sintomas (como alterações no sono, fadiga leve e oscilações de humor) são frequentemente negligenciados até evoluírem para quadros graves, como o *burnout*.
* **A Oportunidade:** Falta uma ferramenta diária, rápida e acessível que ajude a identificar padrões invisíveis de sobrecarga antes que afetem a saúde mental de forma crítica.

---

## A Solução

O **PulseCare** funciona como um assistente de monitorização diária e preventiva.
* **Check-ins Rápidos:** Em menos de dois minutos por dia, o utilizador regista o seu humor, qualidade do sono, níveis de stresse, tags de rotina e observações.
* **Análise Comportamental:** O sistema avalia os dados ao longo do tempo e usa a Gemini API para identificar padrões, detetar tendências negativas e sinais de exaustão.
* **Recomendações Personalizadas:** Oferece estratégias preventivas de autocuidado (como micro-meditações, pausas ativas e exercícios de respiração) ou incentiva a procura de apoio profissional quando necessário.
* **Histórico:** acompanhamento contínuo dos registros anteriores.

---

## Tecnologias Utilizadas

A arquitetura do projeto foi desenhada para garantir escalabilidade, performance e capacidade analítica:

* **Front-end Mobile:** Flutter.
* **Back-end & Base de Dados:** **Supabase**
  * *PostgreSQL + Row-Level Security (RLS):* perfis, check-ins diários e histórico de insights.
  * *JSONB:* tags de rotina, padrões detectados e recomendações estruturadas (dispensando banco NoSQL separado).
  * *Supabase Auth & Edge Functions (Deno/TypeScript):* autenticação e execução segura da análise de IA no servidor.
* **Inteligência Artificial:** **Google Gemini API** (`gemini-4-hydrogen` com fallback automático para `gemini-3.5-flash-lite`) usando **Interactions API** com *Structured Output* (JSON Schema).

---

<p align="center">
  <img src="assets/images/pulsecare_banner.jpg" alt="PulseCare — Bem-Estar ao Seu Ritmo" width="420" />
</p>
