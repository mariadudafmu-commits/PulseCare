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
  anxiety_level: number | null;
  sleep_logged: boolean | null;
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
    return {
      count: 0,
      avgMood: 0,
      avgSleep: 0,
      avgStress: 0,
      avgAnxiety: 0,
      riskScore: 8,
    };
  }

  let moodSum = 0;
  let stressSum = 0;
  let anxietySum = 0;

  for (const row of recent) {
    moodSum += Number(row.mood);
    stressSum += Number(row.stress_level);
    anxietySum += Number(row.anxiety_level ?? 4);
  }

  const sleepRows = recent.filter((row) => row.sleep_logged !== false);
  const sleepSource = sleepRows.length > 0 ? sleepRows : recent;
  let sleepSum = 0;
  for (const row of sleepSource) {
    sleepSum += Number(row.sleep_hours);
  }

  const avgMood = moodSum / count;
  const avgSleep = sleepSum / sleepSource.length;
  const avgStress = stressSum / count;
  const avgAnxiety = anxietySum / count;

  const stressFactor = (avgStress / 10) * 28;
  const anxietyFactor = (avgAnxiety / 10) * 22;
  const moodFactor = ((5 - avgMood) / 4) * 25;
  const sleepDeficit = Math.max(0, (7.5 - avgSleep) / 4.5) * 25;
  let riskScore = Math.min(
    100,
    Math.max(
      8,
      Math.round(stressFactor + anxietyFactor + moodFactor + sleepDeficit),
    ),
  );

  const latest = recent[0];
  const latestAnxiety = Number(latest.anxiety_level ?? 4);
  const latestStress = Number(latest.stress_level);
  if (latestAnxiety >= 9 && latestStress >= 9) {
    riskScore = Math.max(riskScore, 68);
  } else if (latestAnxiety >= 8 || latestStress >= 8) {
    riskScore = Math.max(riskScore, 45);
  }

  return {
    count,
    avgMood: Number(avgMood.toFixed(1)),
    avgSleep: Number(avgSleep.toFixed(1)),
    avgStress: Number(avgStress.toFixed(1)),
    avgAnxiety: Number(avgAnxiety.toFixed(1)),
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
    const primaryModel = Deno.env.get("GEMINI_MODEL") ?? "gemini-3.5-flash-lite";
    const fallbackModel =
      primaryModel === "gemini-3.5-flash-lite"
        ? "gemini-4-hydrogen"
        : "gemini-3.5-flash-lite";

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
        "id, mood, sleep_hours, sleep_quality, stress_level, anxiety_level, sleep_logged, note, tags, created_at",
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
        "humor 1..5 (5 melhor), sono em horas (3.0..12.0) + qualidade (Ruim/Regular/Boa/Reparadora), estresse 1..10 (10 pior), ansiedade 1..10 (10 pior), sleep_logged indica se o sono foi informado neste turno",
      resumo_estatistico_7_dias: trends,
      check_ins_mais_recentes: checkIns.map((c) => ({
        data: c.created_at,
        humor: c.mood,
        sono_horas: c.sleep_hours,
        sono_qualidade: c.sleep_quality,
        sono_registrado_no_turno: c.sleep_logged !== false,
        estresse: c.stress_level,
        ansiedade: c.anxiety_level ?? 4,
        tags: c.tags ?? [],
        nota: c.note ?? "",
      })),
    });

    const systemInstruction =
      "Você é o assistente preventivo de bem-estar emocional do app PulseCare, voltado para estudantes universitários e jovens profissionais no Brasil. " +
      "Analise combinações de humor, sono (horas 3..12 e qualidade), estresse (1 a 10), ansiedade (1 a 10), tags e notas curtas de forma acolhedora, prática e objetiva, sem fazer diagnósticos clínicos ou médicos. " +
      "Diferencie explicitamente combinações importantes: " +
      "(1) Ansiedade alta com estresse baixo/moderado (ex.: ansiedade antecipatória matinal antes de reunião, prova ou apresentação); " +
      "(2) Estresse alto + ansiedade alta (sobrecarga dupla cognitiva e física); " +
      "(3) Privação de sono (< 6h) amplificando ansiedade ou estresse no dia seguinte; " +
      "(4) Humor baixo persistente mesmo com estresse moderado (desgaste emocional silencioso). " +
      "Alinhe risk_score com o índice base calculado e sugira micro-ações preventivas práticas de 1 a 10 minutos adequadas ao perfil detectado. " +
      "O app possui estas ferramentas na aba Autocuidado e as micro-ações devem preferir citá-las pelo nome: Suspiro Cíclico (2 min, ideal para ansiedade aguda ou antes de reuniões/provas), Ancoragem 5-4-3-2-1 (2–3 min, ideal para mente acelerada), Respiração 4-4-4 / 4-7-8 e Pausa Ativa de 2 minutos. " +
      "Se detectar sobrecarga persistente, sono curto recorrente ou exaustão intensa (risk_score >= 65), defina seek_professional_help=true e inclua orientação gentil para apoio profissional ou CVV 188.";

    const callModelWithTimeout = async (
      candidateModel: string,
      timeoutMs: number,
    ) => {
      const timeoutPromise = new Promise<never>((_, reject) =>
        setTimeout(
          () => reject(new Error(`Timeout ao consultar ${candidateModel}`)),
          timeoutMs,
        )
      );
      const reqPromise = ai.interactions.create({
        model: candidateModel,
        store: false,
        system_instruction: systemInstruction,
        input: `Analise o histórico recente do usuário e gere recomendações personalizadas:\n${prompt}`,
        generation_config: {
          thinking_level: "minimal",
          max_output_tokens: 800,
        },
        response_format: {
          type: "text",
          mime_type: "application/json",
          schema: insightJsonSchema,
        },
      });
      return await Promise.race([reqPromise, timeoutPromise]);
    };

    let usedModel = primaryModel;
    let interaction;
    try {
      interaction = await callModelWithTimeout(primaryModel, 12000);
    } catch (primaryErr) {
      console.warn(
        `[analyze-checkin] ${primaryModel} falhou/timeout, tentando ${fallbackModel}:`,
        primaryErr,
      );
      usedModel = fallbackModel;
      interaction = await callModelWithTimeout(fallbackModel, 10000);
    }

    const model = usedModel;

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
