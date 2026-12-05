import { createClient } from "jsr:@supabase/supabase-js@2";
import { GoogleGenAI } from "npm:@google/genai@^3.5.0";

const corsHeaders = {
  "Access-Control-Allow-Origin": "*",
  "Access-Control-Allow-Headers":
    "authorization, x-client-info, apikey, content-type",
};

interface CheckInRow {
  id: string;
  mood: number;
  sleep_hours: number;
  sleep_quality: string;
  stress_level: number;
  note: string | null;
  tags: string[] | null;
  created_at: string;
}

const insightJsonSchema = {
  type: "object",
  properties: {
    risk_level: {
      type: "string",
      enum: ["low", "moderate", "high"],
      description:
        "Nível preventivo de sobrecarga emocional (low <42%, moderate 42-64%, high >=65%).",
    },
    risk_score: {
      type: "integer",
      description: "Índice preventivo de sobrecarga entre 8 e 100.",
    },
    headline: {
      type: "string",
      description:
        "Título curto e acolhedor (máximo 8 palavras) em português do Brasil.",
    },
    summary: {
      type: "string",
      description:
        "Resumo empático de 2 a 3 frases explicando a tendência observada no sono, humor e estresse.",
    },
    detected_patterns: {
      type: "array",
      items: { type: "string" },
      description:
        "De 2 a 3 padrões objetivos percebidos nos dados recentes (ex.: correlação sono x estresse).",
    },
    recommendations: {
      type: "array",
      items: {
        type: "object",
        properties: {
          title: { type: "string" },
          description: { type: "string" },
          category: {
            type: "string",
            enum: ["breathing", "pause", "sleep", "reflection", "support"],
          },
          duration_minutes: { type: "integer" },
        },
        required: ["title", "description", "category", "duration_minutes"],
      },
      description:
        "De 2 a 3 micro-ações preventivas práticas de 1 a 10 minutos.",
    },
    seek_professional_help: {
      type: "boolean",
      description:
        "Verdadeiro quando houver persistência de estresse alto, sono curto ou desgaste prolongado.",
    },
  },
  required: [
    "risk_level",
    "risk_score",
    "headline",
    "summary",
    "detected_patterns",
    "recommendations",
    "seek_professional_help",
  ],
};

function computeTrends(checkIns: CheckInRow[]) {
  const recent = checkIns.slice(0, 7);
  const count = recent.length;
  if (count === 0) {
    return { count: 0, avgMood: 0, avgSleep: 0, avgStress: 0, riskScore: 8 };
  }

  let moodSum = 0;
  let sleepSum = 0;
  let stressSum = 0;

  for (const row of recent) {
    moodSum += Number(row.mood);
    sleepSum += Number(row.sleep_hours);
    stressSum += Number(row.stress_level);
  }

  const avgMood = moodSum / count;
  const avgSleep = sleepSum / count;
  const avgStress = stressSum / count;

  const stressFactor = (avgStress / 10) * 45;
  const moodFactor = ((5 - avgMood) / 4) * 30;
  const sleepDeficit = Math.max(0, (7.5 - avgSleep) / 4.5) * 25;
  const riskScore = Math.min(
    100,
    Math.max(8, Math.round(stressFactor + moodFactor + sleepDeficit)),
  );

  return {
    count,
    avgMood: Number(avgMood.toFixed(1)),
    avgSleep: Number(avgSleep.toFixed(1)),
    avgStress: Number(avgStress.toFixed(1)),
    riskScore,
  };
}

Deno.serve(async (req: Request) => {
  if (req.method === "OPTIONS") {
    return new Response("ok", { headers: corsHeaders });
  }

  try {
    const authHeader = req.headers.get("Authorization");
    if (!authHeader) {
      return new Response(
        JSON.stringify({ error: "Cabeçalho Authorization ausente." }),
        {
          status: 401,
          headers: { ...corsHeaders, "Content-Type": "application/json" },
        },
      );
    }

    const supabaseUrl = Deno.env.get("SUPABASE_URL") ?? "";
    const supabaseKey =
      Deno.env.get("SUPABASE_ANON_KEY") ??
      Deno.env.get("SUPABASE_PUBLISHABLE_KEY") ??
      "";
    const geminiApiKey = Deno.env.get("GEMINI_API_KEY");
    const model = Deno.env.get("GEMINI_MODEL") ?? "gemini-4-hydrogen";

    if (!geminiApiKey) {
      return new Response(
        JSON.stringify({
          error: "GEMINI_API_KEY não configurada nos secrets do Supabase.",
        }),
        {
          status: 500,
          headers: { ...corsHeaders, "Content-Type": "application/json" },
        },
      );
    }

    const supabase = createClient(supabaseUrl, supabaseKey, {
      global: { headers: { Authorization: authHeader } },
    });

    const {
      data: { user },
      error: authError,
    } = await supabase.auth.getUser();

    if (authError || !user) {
      return new Response(
        JSON.stringify({ error: "Usuário não autenticado." }),
        {
          status: 401,
          headers: { ...corsHeaders, "Content-Type": "application/json" },
        },
      );
    }

    const body = await req.json().catch(() => ({}));
    const latestCheckInId: string | null = body?.check_in_id ?? null;

    const { data: recentRows, error: queryError } = await supabase
      .from("check_ins")
      .select(
        "id, mood, sleep_hours, sleep_quality, stress_level, note, tags, created_at",
      )
      .eq("user_id", user.id)
      .order("created_at", { ascending: false })
      .limit(14);

    if (queryError) {
      throw queryError;
    }

    const checkIns = (recentRows ?? []) as CheckInRow[];
    if (checkIns.length === 0) {
      return new Response(
        JSON.stringify({ error: "Nenhum check-in encontrado para análise." }),
        {
          status: 400,
          headers: { ...corsHeaders, "Content-Type": "application/json" },
        },
      );
    }

    const trends = computeTrends(checkIns);
    const ai = new GoogleGenAI({ apiKey: geminiApiKey });

    const prompt = JSON.stringify({
      escala:
        "humor 1..5 (5 melhor), sono em horas (3.0..10.0) + qualidade (Ruim/Regular/Boa/Reparadora), estresse 1..10 (10 pior)",
      resumo_estatistico_7_dias: trends,
      check_ins_mais_recentes: checkIns.map((c) => ({
        data: c.created_at,
        humor: c.mood,
        sono_horas: c.sleep_hours,
        sono_qualidade: c.sleep_quality,
        estresse: c.stress_level,
        tags: c.tags ?? [],
        nota: c.note ?? "",
      })),
    });

    const interaction = await ai.interactions.create({
      model,
      store: false,
      system_instruction:
        "Você é o assistente preventivo de bem-estar emocional do app PulseCare (Android), voltado para estudantes universitários e jovens profissionais no Brasil. " +
        "Analise tendências de humor, sono (horas e qualidade), estresse (1 a 10) e notas curtas de forma acolhedora, prática e objetiva, sem fazer diagnósticos clínicos ou médicos. " +
        "Alinhe risk_score com o índice base calculado e sugira micro-ações de autocuidado que caibam em rotinas corridas (1 a 10 minutos, como respiração 4-4-4, 4-7-8 ou pausa ativa de 2 min). " +
        "Se detectar estresse alto recorrente, sono curto persistente ou exaustão intensa (risk_score >= 65), defina seek_professional_help=true e inclua orientação gentil para apoio profissional ou CVV 188.",
      input: `Analise o histórico recente do usuário e gere recomendações personalizadas:\n${prompt}`,
      response_format: {
        type: "text",
        mime_type: "application/json",
        schema: insightJsonSchema,
      },
    });

    const rawText = interaction.output_text ?? "{}";
    const parsed = JSON.parse(rawText);
    const normalizedScore = Math.min(
      100,
      Math.max(8, Math.round(Number(parsed.risk_score ?? trends.riskScore))),
    );
    const normalizedLevel =
      parsed.risk_level === "high" ||
      parsed.risk_level === "moderate" ||
      parsed.risk_level === "low"
        ? parsed.risk_level
        : normalizedScore >= 65
        ? "high"
        : normalizedScore >= 42
        ? "moderate"
        : "low";

    const { data: savedInsight, error: insertError } = await supabase
      .from("ai_insights")
      .insert({
        user_id: user.id,
        check_in_id: latestCheckInId ?? checkIns[0].id,
        risk_level: normalizedLevel,
        risk_score: normalizedScore,
        headline: String(parsed.headline ?? "Análise preventiva"),
        summary: String(parsed.summary ?? ""),
        detected_patterns: Array.isArray(parsed.detected_patterns)
          ? parsed.detected_patterns
          : [],
        recommendations: Array.isArray(parsed.recommendations)
          ? parsed.recommendations
          : [],
        seek_professional_help: Boolean(parsed.seek_professional_help),
        model,
      })
      .select()
      .single();

    if (insertError) {
      throw insertError;
    }

    return new Response(JSON.stringify(savedInsight), {
      headers: { ...corsHeaders, "Content-Type": "application/json" },
      status: 200,
    });
  } catch (err) {
    const message = err instanceof Error ? err.message : "Erro interno";
    return new Response(JSON.stringify({ error: message }), {
      status: 500,
      headers: { ...corsHeaders, "Content-Type": "application/json" },
    });
  }
});
