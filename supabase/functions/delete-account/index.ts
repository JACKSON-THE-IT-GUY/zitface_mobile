import { createClient } from "https://esm.sh/@supabase/supabase-js@2";

const corsHeaders = {
  "Access-Control-Allow-Origin": "*",
  "Access-Control-Allow-Headers": "authorization, apikey, content-type, x-client-info",
  "Access-Control-Allow-Methods": "POST, OPTIONS",
};

function jsonResponse(body: unknown, status: number): Response {
  return new Response(JSON.stringify(body), {
    status,
    headers: { ...corsHeaders, "Content-Type": "application/json" },
  });
}

Deno.serve(async (request: Request) => {
  if (request.method === "OPTIONS") {
    return new Response("ok", { headers: corsHeaders });
  }
  if (request.method !== "POST") {
    return jsonResponse({ error: "Method not allowed." }, 405);
  }

  const authorization = request.headers.get("Authorization");
  const token = authorization?.match(/^Bearer\s+(.+)$/i)?.[1];
  const projectUrl = Deno.env.get("SUPABASE_URL");
  const anonKey = Deno.env.get("SUPABASE_ANON_KEY");
  const serviceRoleKey = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY");
  if (!token || !projectUrl || !anonKey || !serviceRoleKey) {
    return jsonResponse({ error: "Missing authorization or server configuration." }, 401);
  }

  let password: unknown;
  try {
    password = (await request.json())?.password;
  } catch {
    return jsonResponse({ error: "A password is required to confirm deletion." }, 400);
  }
  if (typeof password !== "string" || password.length === 0) {
    return jsonResponse({ error: "A password is required to confirm deletion." }, 400);
  }

  const userClient = createClient(projectUrl, anonKey, {
    auth: { autoRefreshToken: false, persistSession: false },
  });
  const { data: userData, error: userError } = await userClient.auth.getUser(token);
  if (userError || !userData.user) {
    return jsonResponse({ error: "A valid signed-in session is required." }, 401);
  }
  const userEmail = userData.user.email;
  if (!userEmail) {
    return jsonResponse({ error: "An email-based account is required." }, 403);
  }
  const { data: confirmation, error: confirmationError } =
    await userClient.auth.signInWithPassword({
      email: userEmail,
      password,
    });
  if (confirmationError || confirmation.user?.id !== userData.user.id) {
    return jsonResponse({ error: "Password confirmation failed." }, 403);
  }

  const admin = createClient(projectUrl, serviceRoleKey, {
    auth: { autoRefreshToken: false, persistSession: false },
  });

  try {
    const ownerId = userData.user.id;
    const { data: deletionRequests, error: requestError } = await admin.rpc(
      "schedule_account_deletion",
      { target_user_id: ownerId },
    );
    if (requestError) throw requestError;
    const deletionRequest = deletionRequests?.[0];
    if (!deletionRequest) throw new Error("Deletion schedule was not created.");

    const { error: privacyError } = await admin
      .from("profiles")
      .update({ is_private: true })
      .eq("id", ownerId);
    if (privacyError) throw privacyError;

    const { error: banError } = await admin.auth.admin.updateUserById(ownerId, {
      ban_duration: "720h",
    });
    if (banError) throw banError;

    const { error: signOutError } = await admin.auth.admin.signOut(token, "global");
    if (signOutError) {
      console.warn("Account deletion was scheduled, but session revocation failed", signOutError);
    }
    return jsonResponse({
      scheduled: true,
      requestedAt: deletionRequest.requested_at,
      deleteAfter: deletionRequest.delete_after,
    }, 200);
  } catch (error) {
    console.error("Account deletion scheduling failed", error);
    return jsonResponse({
      error: "Account deletion could not be scheduled. Contact privacy support.",
    }, 500);
  }
});