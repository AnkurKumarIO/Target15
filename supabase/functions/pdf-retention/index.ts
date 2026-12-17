import { createClient } from "npm:@supabase/supabase-js@2";

// Separate from push credentials. Destruction requires two explicit opt-ins.
Deno.serve(async (request) => {
  const secret = Deno.env.get("PDF_RETENTION_SECRET");
  if (!secret || request.method !== "POST" ||
      request.headers.get("x-retention-secret") !== secret) {
    return new Response(null, { status: 403 });
  }
  const db = createClient(Deno.env.get("SUPABASE_URL")!,
    Deno.env.get("SUPABASE_SERVICE_ROLE_KEY")!);
  const { data, error } = await db.rpc("expired_campus_pdfs");
  if (error || !Array.isArray(data)) return new Response("Lookup failed", { status: 500 });
  const keys = data.map((row) => row.object_key);
  const apply = Deno.env.get("PDF_RETENTION_ENABLED") === "true" &&
    request.headers.get("x-retention-action") === "delete";
  if (!apply || keys.length === 0) return Response.json({ apply, eligible: keys.length, removed: 0 });
  const result = await db.storage.from("attachments").remove(keys);
  if (result.error) return new Response("Removal failed", { status: 500 });
  return Response.json({ apply, eligible: keys.length, removed: result.data.length });
});
