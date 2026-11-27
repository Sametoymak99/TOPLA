// Supabase Edge Function: push-notification
// Triggered via Database Webhook (e.g., new event_messages, payment VERIFIED, or squad updates)
// Sends push notifications via Firebase Cloud Messaging (FCM HTTP v1 API).

import { serve } from "https://deno.land/std@0.177.0/http/server.ts";
import { createClient } from "https://esm.sh/@supabase/supabase-js@2.39.0";

interface WebhookPayload {
  type: "INSERT" | "UPDATE";
  table: string;
  record: Record<string, unknown>;
  old_record?: Record<string, unknown>;
}

serve(async (req: Request) => {
  try {
    const payload = (await req.json()) as WebhookPayload;
    const supabaseUrl = Deno.env.get("SUPABASE_URL") ?? "";
    const supabaseServiceKey = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY") ?? "";
    const fcmServerKey = Deno.env.get("FCM_SERVER_KEY") ?? "";

    const supabase = createClient(supabaseUrl, supabaseServiceKey);

    let targetUserIds: string[] = [];
    let title = "Toplan & Oyna";
    let body = "Etkinliğinizde yeni bir güncelleme var.";

    if (payload.table === "event_participants" && payload.type === "UPDATE") {
      const newStatus = payload.record.payment_status;
      const oldStatus = payload.old_record?.payment_status;
      if (newStatus === "VERIFIED" && oldStatus !== "VERIFIED" && payload.record.user_id) {
        targetUserIds = [String(payload.record.user_id)];
        title = "Ödemeniz Onaylandı ✅";
        body = "Kaptan dekontunuzu onayladı. Maç saatinde görüşmek üzere!";
      } else if (newStatus === "RECEIPT_UPLOADED" && oldStatus !== "RECEIPT_UPLOADED") {
        const { data: event } = await supabase
          .from("events")
          .select("host_id, title")
          .eq("id", payload.record.event_id)
          .single();
        if (event?.host_id) {
          targetUserIds = [event.host_id];
          title = "Yeni Dekont Yüklendi 🧾";
          body = `${event.title} etkinliği için bir katılımcı ödeme dekontu yükledi.`;
        }
      }
    } else if (payload.table === "event_messages" && payload.type === "INSERT") {
      const { data: participants } = await supabase
        .from("event_participants")
        .select("user_id")
        .eq("event_id", payload.record.event_id)
        .eq("join_status", "CONFIRMED")
        .neq("user_id", payload.record.sender_id);

      targetUserIds = (participants ?? [])
        .map((p: { user_id: string | null }) => p.user_id)
        .filter((id): id is string => Boolean(id));
      title = "Etkinlik Sohbetinde Yeni Mesaj 💬";
      body = String(payload.record.content ?? "").slice(0, 100);
    }

    if (targetUserIds.length === 0) {
      return new Response(JSON.stringify({ sent: 0 }), { status: 200 });
    }

    const { data: profiles } = await supabase
      .from("profiles")
      .select("fcm_token")
      .in("id", targetUserIds)
      .not("fcm_token", "is", null);

    const tokens = (profiles ?? []).map((p: { fcm_token: string }) => p.fcm_token);

    if (fcmServerKey && tokens.length > 0) {
      await fetch("https://fcm.googleapis.com/fcm/send", {
        method: "POST",
        headers: {
          "Content-Type": "application/json",
          Authorization: `key=${fcmServerKey}`,
        },
        body: JSON.stringify({
          registration_ids: tokens,
          notification: { title, body },
          data: { table: payload.table, event_id: payload.record.event_id },
        }),
      });
    }

    return new Response(JSON.stringify({ sent: tokens.length, title }), {
      headers: { "Content-Type": "application/json" },
      status: 200,
    });
  } catch (err) {
    return new Response(JSON.stringify({ error: String(err) }), { status: 500 });
  }
});
