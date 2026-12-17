// Read-only smoke check. Expects a short-lived STAGING student JWT.
const ref = Deno.env.get("STAGING_REF") ?? "";
const key = Deno.env.get("STAGING_PUBLIC_KEY");
const jwt = Deno.env.get("STAGING_USER_JWT");
if (!/^[a-z]{20}$/.test(ref) || ref === "qpsvyugozurpvqmlancj" ||
    !key || !jwt || Deno.env.get("CONFIRM_STAGING") !== ref) {
  throw Error("Set staging ref, matching confirmation, publishable key and student JWT.");
}
const headers = { apikey: key, Authorization: "Bearer " + jwt };
const base = "https://" + ref + ".supabase.co";
const user = await fetch(base + "/auth/v1/user", { headers, redirect: "error" });
if (!user.ok) throw Error("Staging account check failed");
const uid = (await user.json()).id;
if (!uid) throw Error("Missing staging account");
const feed = "posts?select=*,clubs(name),profiles!posts_author_id_fkey(full_name),totals:rsvps(count),mine:rsvps(user_id)&mine.user_id=eq." + uid +
  "&status=eq.approved&audience=in.(everyone)&order=created_at.desc,id.desc&limit=20";
const queries = [feed, "notifications?select=*&user_id=eq." + uid +
  "&order=created_at.desc&limit=40", "posts?select=id,starts_at&kind=eq.event&status=eq.approved&starts_at=gt." +
  new Date().toISOString() + "&order=starts_at.asc&limit=100"];
for (const concurrency of [1, 3, 5]) {
  const times = await Promise.all(Array.from({length:concurrency},async () => {
    const t = performance.now();
    await Promise.all(queries.map(async q => {
      const r = await fetch(base + "/rest/v1/" + q, {headers, redirect:"error", signal:AbortSignal.timeout(15000)});
      if (!r.ok || !Array.isArray(await r.json())) throw Error("Staging read failed, HTTP " + r.status);
    }));
    return Math.round(performance.now()-t);
  }));
  console.log({concurrency, slowestMs: Math.max(...times)});
}
