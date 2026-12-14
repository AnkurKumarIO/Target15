import { createClient } from "npm:@supabase/supabase-js@2";
import { cert, getApps, initializeApp } from "npm:firebase-admin@13/app";
import { getMessaging } from "npm:firebase-admin@13/messaging";

type Job = {
  job_id: string;
  notification_id: string;
  token: string;
  attempt: number;
  title: string;
  body: string;
};

Deno.serve(async (request) => {
  const secret = Deno.env.get("REVIEW_PUSH_SECRET");
  if (
    request.method !== "POST" || !secret ||
    request.headers.get("x-review-secret") !== secret
  ) {
    return new Response(null, { status: 403 });
  }
  if (Deno.env.get("REVIEW_PUSH_ENABLED") !== "true") {
    return Response.json({ paused: true });
  }

  const db = createClient(
    Deno.env.get("SUPABASE_URL")!,
    Deno.env.get("SUPABASE_SERVICE_ROLE_KEY")!,
  );
  const app = getApps()[0] ?? initializeApp({
    credential: cert(JSON.parse(Deno.env.get("FIREBASE_SERVICE_ACCOUNT")!)),
  });
  const messaging = getMessaging(app);
  // Drain campus broadcasts in bounded groups without leasing more than we can send.
  let claimed = 0, accepted = 0, failed = 0;
  const deadline = Date.now() + 40000;
  for (let batch = 0; batch < 10 && Date.now() < deadline; batch++) {
    const { data, error } = await db.rpc("claim_inbox_jobs");
    if (error) return new Response("Claim failed", { status: 500 });

    const results = await Promise.allSettled(
      (data as Job[]).map(async (job) => {
        let result = "accepted";
        try {
          await messaging.send({
            token: job.token,
            notification: {
              title: job.title,
              body: job.body,
            },
            data: { notification_id: job.notification_id },
            android: {
              priority: "high",
              ttl: 3600000,
              notification: { channelId: "reviews", tag: job.notification_id },
            },
          });
        } catch (e) {
          const code = (e as { code?: string }).code;
          result = code === "messaging/registration-token-not-registered"
            ? "unregistered"
            : code === "messaging/invalid-argument"
            ? "failed"
            : "retry";
        }
        const { error } = await db.rpc("finish_review_job", {
          p_id: job.job_id,
          p_attempt: job.attempt,
          p_result: result,
        });
        if (error) throw new Error("Acknowledgment failed");
        return result;
      }),
    );
    claimed += results.length;
    failed += results.filter((r) => r.status === "rejected").length;
    accepted += results.filter((r) =>
      r.status === "fulfilled" && r.value === "accepted"
    ).length;
    if (results.length < 50 || failed > 0) break;
  }
  return Response.json({ claimed, failed, accepted }, {
    status: failed ? 500 : 200,
  });
});
