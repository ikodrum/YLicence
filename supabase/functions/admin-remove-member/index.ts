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
    if (!memberId) {
      return jsonResponse({ error: "memberId is required" }, 400);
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

    if (target.user_id === user.id) {
      return jsonResponse(
        { error: "Vous ne pouvez pas vous retirer vous-même." },
        400,
      );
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
        { error: "Seul un propriétaire peut supprimer un autre propriétaire." },
        403,
      );
    }

    const { data: targetProfile } = await adminClient
      .from("profiles")
      .select("email")
      .eq("id", target.user_id)
      .maybeSingle();

    const { error: delMemErr } = await adminClient
      .from("organization_members")
      .delete()
      .eq("id", target.id);

    if (delMemErr) {
      return jsonResponse({ error: delMemErr.message }, 502);
    }

    if (targetProfile?.email) {
      await adminClient
        .from("organization_invitations")
        .delete()
        .eq("organization_id", target.organization_id)
        .ilike("email", targetProfile.email);
    }

    const { count: remainingMemberships } = await adminClient
      .from("organization_members")
      .select("id", { count: "exact", head: true })
      .eq("user_id", target.user_id);

    let accountDeleted = false;
    if ((remainingMemberships ?? 0) === 0) {
      const { error: delUserErr } = await adminClient.auth.admin.deleteUser(
        target.user_id,
      );
      if (delUserErr) {
        return jsonResponse({ error: delUserErr.message }, 502);
      }
      accountDeleted = true;
    }

    return jsonResponse({ removed: true, accountDeleted });
  } catch (err) {
    return jsonResponse({ error: (err as Error).message }, 500);
  }
});
