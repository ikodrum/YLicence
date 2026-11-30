import "jsr:@supabase/functions-js/edge-runtime.d.ts";
import { createClient } from "npm:@supabase/supabase-js@2";

const corsHeaders = {
  "Access-Control-Allow-Origin": "*",
  "Access-Control-Allow-Headers":
    "authorization, x-client-info, apikey, content-type",
};

const REDIRECT_URL = "com.fouassi.ylicence://login-callback";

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
    const invitationId = String(body?.invitationId ?? "").trim();
    const initialPassword =
      typeof body?.password === "string" ? body.password : "";
    const fullName =
      typeof body?.fullName === "string" ? body.fullName.trim() : "";

    if (!invitationId) {
      return jsonResponse({ error: "invitationId is required" }, 400);
    }
    if (initialPassword.length > 0 && initialPassword.length < 6) {
      return jsonResponse(
        { error: "Le mot de passe doit contenir au moins 6 caractères." },
        400,
      );
    }

    const { data: inv, error: invErr } = await userClient
      .from("organization_invitations")
      .select("id, organization_id, email, role, status, organizations(name)")
      .eq("id", invitationId)
      .maybeSingle();

    if (invErr || !inv) {
      return jsonResponse(
        { error: "Invitation introuvable ou accès refusé" },
        403,
      );
    }

    const { data: membership } = await userClient
      .from("organization_members")
      .select("role, is_active")
      .eq("organization_id", inv.organization_id)
      .eq("user_id", user.id)
      .maybeSingle();

    if (
      !membership ||
      !membership.is_active ||
      (membership.role !== "owner" && membership.role !== "admin")
    ) {
      return jsonResponse({ error: "Droits admin requis" }, 403);
    }

    const adminClient = createClient(supabaseUrl, serviceRoleKey, {
      auth: { autoRefreshToken: false, persistSession: false },
    });

    const orgObj = Array.isArray(inv.organizations)
      ? inv.organizations[0]
      : inv.organizations;
    const orgName = orgObj?.name ?? "YLicence";

    if (initialPassword.length >= 6) {
      const metadata: Record<string, unknown> = {
        organization_id: inv.organization_id,
        organization_name: orgName,
        invited_role: inv.role,
        needs_password_setup: false,
      };
      if (fullName) metadata.full_name = fullName;

      const { data: created, error: createErr } =
        await adminClient.auth.admin.createUser({
          email: inv.email,
          password: initialPassword,
          email_confirm: true,
          user_metadata: metadata,
        });

      if (!createErr && created?.user) {
        return jsonResponse({
          sent: true,
          activated: true,
          mode: "created_with_password",
          email: inv.email,
        });
      }

      const msg = (createErr?.message ?? "").toLowerCase();
      if (msg.includes("already") || msg.includes("registered")) {
        const { data: existingProfile } = await adminClient
          .from("profiles")
          .select("id")
          .ilike("email", inv.email)
          .maybeSingle();

        if (!existingProfile?.id) {
          return jsonResponse(
            {
              error:
                createErr?.message ?? "Utilisateur existant introuvable.",
            },
            409,
          );
        }

        const { count: otherOrgCount } = await adminClient
          .from("organization_members")
          .select("id", { count: "exact", head: true })
          .eq("user_id", existingProfile.id)
          .neq("organization_id", inv.organization_id);

        if ((otherOrgCount ?? 0) > 0) {
          return jsonResponse(
            {
              error:
                "Cet utilisateur appartient déjà à une autre organisation. Laissez le mot de passe vide pour l'inviter par e-mail.",
            },
            409,
          );
        }

        const { data: existingAuth } =
          await adminClient.auth.admin.getUserById(existingProfile.id);

        const mergedMeta = {
          ...(existingAuth?.user?.user_metadata ?? {}),
          ...metadata,
          needs_password_setup: false,
        };

        const { error: updErr } = await adminClient.auth.admin.updateUserById(
          existingProfile.id,
          {
            password: initialPassword,
            email_confirm: true,
            user_metadata: mergedMeta,
          },
        );
        if (updErr) {
          return jsonResponse({ error: updErr.message }, 502);
        }

        if (fullName) {
          await adminClient
            .from("profiles")
            .update({ full_name: fullName })
            .eq("id", existingProfile.id);
        }

        await adminClient.from("organization_members").upsert(
          {
            organization_id: inv.organization_id,
            user_id: existingProfile.id,
            role: inv.role,
            invited_by: user.id,
            is_active: true,
          },
          { onConflict: "organization_id,user_id" },
        );

        await adminClient
          .from("organization_invitations")
          .update({ status: "accepted" })
          .eq("id", inv.id);

        return jsonResponse({
          sent: true,
          activated: true,
          mode: "updated_with_password",
          email: inv.email,
        });
      }

      return jsonResponse(
        { error: createErr?.message ?? "Erreur création utilisateur" },
        502,
      );
    }

    const inviteMeta: Record<string, unknown> = {
      organization_id: inv.organization_id,
      organization_name: orgName,
      invited_role: inv.role,
      needs_password_setup: true,
    };
    if (fullName) inviteMeta.full_name = fullName;

    const { error: inviteErr } = await adminClient.auth.admin.inviteUserByEmail(
      inv.email,
      {
        redirectTo: REDIRECT_URL,
        data: inviteMeta,
      },
    );

    if (!inviteErr) {
      return jsonResponse({ sent: true, mode: "invited", email: inv.email });
    }

    const msg = inviteErr.message.toLowerCase();
    if (msg.includes("already") || msg.includes("registered")) {
      const { error: otpErr } = await adminClient.auth.signInWithOtp({
        email: inv.email,
        options: {
          shouldCreateUser: false,
          emailRedirectTo: REDIRECT_URL,
        },
      });
      if (!otpErr) {
        return jsonResponse({
          sent: true,
          mode: "magic_link_existing_user",
          email: inv.email,
        });
      }
      return jsonResponse({ error: otpErr.message }, 502);
    }

    return jsonResponse({ error: inviteErr.message }, 502);
  } catch (err) {
    return jsonResponse({ error: (err as Error).message }, 500);
  }
});
