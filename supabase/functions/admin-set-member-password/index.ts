import "jsr:@supabase/functions-js/edge-runtime.d.ts";
import { createClient } from "npm:@supabase/supabase-js@2";

const corsHeaders = {
  "Access-Control-Allow-Origin": "*",
  "Access-Control-Allow-Headers":
    "authorization, x-client-info, apikey, content-type",
};

function jsonResponse(body: Record<string, unknown>, status = 200) {
  return new Response(JSON.stringify(body), {
    status,
    headers: { ...corsHeaders, "Content-Type": "application/json" },
  });
}

Deno.serve(async (req: Request) => {
  if (req.method === "OPTIONS") {
    return new Response("ok", { headers: corsHeaders });
  }

  try {
    const authHeader = req.headers.get("Authorization");
    if (!authHeader) {
      return jsonResponse({ error: "Missing Authorization header" }, 401);
    }

    const supabaseUrl = Deno.env.get("SUPABASE_URL") ?? "";
    const anonKey = Deno.env.get("SUPABASE_ANON_KEY") ?? "";
    const serviceRoleKey = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY") ?? "";

    const userClient = createClient(supabaseUrl, anonKey, {
      global: { headers: { Authorization: authHeader } },
    });

    const {
      data: { user },
      error: userErr,
    } = await userClient.auth.getUser();

    if (userErr || !user) {
      return jsonResponse({ error: "Unauthorized" }, 401);
    }

    const body = await req.json();
    const memberId = String(body?.memberId ?? "").trim();
    const newPassword =
      typeof body?.newPassword === "string" ? body.newPassword : "";

    if (!memberId) {
      return jsonResponse({ error: "memberId is required" }, 400);
    }
    if (newPassword.length < 6) {
      return jsonResponse(
        { error: "Le mot de passe doit contenir au moins 6 caractères." },
        400,
      );
    }

    const adminClient = createClient(supabaseUrl, serviceRoleKey, {
      auth: { autoRefreshToken: false, persistSession: false },
    });

    const { data: target, error: targetErr } = await adminClient
      .from("organization_members")
      .select("id, organization_id, user_id, role")
      .eq("id", memberId)
      .maybeSingle();

    if (targetErr || !target) {
      return jsonResponse({ error: "Membre introuvable." }, 404);
    }

    const { data: callerMember } = await adminClient
      .from("organization_members")
      .select("role, is_active")
      .eq("organization_id", target.organization_id)
      .eq("user_id", user.id)
      .maybeSingle();

    if (
      !callerMember ||
      !callerMember.is_active ||
      (callerMember.role !== "owner" && callerMember.role !== "admin")
    ) {
      return jsonResponse({ error: "Droits admin requis." }, 403);
    }

    if (target.role === "owner" && callerMember.role !== "owner") {
      return jsonResponse(
        { error: "Seul un propriétaire peut modifier un autre propriétaire." },
        403,
      );
    }

    const { count: otherOrgCount } = await adminClient
      .from("organization_members")
      .select("id", { count: "exact", head: true })
      .eq("user_id", target.user_id)
      .neq("organization_id", target.organization_id);

    if ((otherOrgCount ?? 0) > 0 && target.user_id !== user.id) {
      return jsonResponse(
        {
          error:
            "Cet utilisateur appartient à plusieurs organisations ; il doit modifier son mot de passe depuis son compte.",
        },
        403,
      );
    }

    const { data: existingAuth } = await adminClient.auth.admin.getUserById(
      target.user_id,
    );

    const { error: updErr } = await adminClient.auth.admin.updateUserById(
      target.user_id,
      {
        password: newPassword,
        email_confirm: true,
        user_metadata: {
          ...(existingAuth?.user?.user_metadata ?? {}),
          needs_password_setup: false,
        },
      },
    );

    if (updErr) {
      return jsonResponse({ error: updErr.message }, 502);
    }

    return jsonResponse({ updated: true });
  } catch (err) {
    return jsonResponse({ error: (err as Error).message }, 500);
  }
});
