import { createClient } from "npm:@supabase/supabase-js@2";
import { cert, getApps, initializeApp } from "npm:firebase-admin@13/app";
import { getMessaging } from "npm:firebase-admin@13/messaging";

type Job = {
  job_id: string;
  notification_id: string;
  token: string;
  attempt: number;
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
  const { data, error } = await db.rpc("claim_review_jobs");
  if (error) return new Response("Claim failed", { status: 500 });

  const results = await Promise.allSettled((data as Job[]).map(async (job) => {
    let result = "accepted";
    try {
      await messaging.send({
        token: job.token,
        notification: {
          title: "College Buddy",
          body: "Your submission has an update.",
        },
        data: { notification_id: job.notification_id },
        android: {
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
  }));
  const failed = results.filter((r) => r.status === "rejected").length;
  return Response.json({
    claimed: results.length,
    failed,
    accepted: results.filter((r) =>
      r.status === "fulfilled" && r.value === "accepted"
    ).length,
  }, { status: failed ? 500 : 200 });
});
