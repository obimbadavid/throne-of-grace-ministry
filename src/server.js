import express from "express";
import cors from "cors";
import helmet from "helmet";
import rateLimit from "express-rate-limit";
import { createClient } from "@supabase/supabase-js";
import { z } from "zod";

const app = express();
const PORT = Number(process.env.PORT || 10000);
const SERVICE_NAME = "throne-of-grace-api";
const SUPABASE_URL = process.env.SUPABASE_URL;
const SUPABASE_ANON_KEY = process.env.SUPABASE_ANON_KEY;
const configured = Boolean(SUPABASE_URL && SUPABASE_ANON_KEY);

const origins = (process.env.FRONTEND_ORIGINS || "*")
  .split(",").map((value) => value.trim()).filter(Boolean);

app.disable("x-powered-by");
app.use(helmet());
app.use(cors({
  origin(origin, callback) {
    if (!origin || origins.includes("*") || origins.includes(origin)) return callback(null, true);
    return callback(new Error("Origin not allowed by CORS"));
  },
  methods: ["GET", "POST", "OPTIONS"],
  allowedHeaders: ["Content-Type", "Authorization"]
}));
app.use(express.json({ limit: "32kb" }));
app.use(rateLimit({ windowMs: 60_000, limit: 120, standardHeaders: "draft-8", legacyHeaders: false }));

const paginationSchema = z.object({
  limit: z.coerce.number().int().min(1).max(50).default(20),
  offset: z.coerce.number().int().min(0).max(10_000).default(0)
});

function supabaseFor(token) {
  if (!configured) throw new Error("Backend database is not configured");
  return createClient(SUPABASE_URL, SUPABASE_ANON_KEY, {
    auth: { persistSession: false, autoRefreshToken: false },
    ...(token ? { global: { headers: { Authorization: `Bearer ${token}` } } } : {})
  });
}

function asyncRoute(handler) {
  return (req, res, next) => Promise.resolve(handler(req, res, next)).catch(next);
}

app.get("/healthz", (_req, res) => res.json({ status: "ok", service: SERVICE_NAME }));
app.get("/readyz", (_req, res) => {
  if (!configured) return res.status(503).json({ status: "not_ready", reason: "Supabase server configuration is missing" });
  return res.json({ status: "ready", service: SERVICE_NAME });
});

app.get("/api/v1/auth/me", asyncRoute(async (req, res) => {
  const header = req.get("authorization") || "";
  const token = header.startsWith("Bearer ") ? header.slice(7) : "";
  if (!token) return res.status(401).json({ error: "Bearer token required" });
  const { data, error } = await supabaseFor().auth.getUser(token);
  if (error || !data.user) return res.status(401).json({ error: "Invalid or expired access token" });
  return res.json({ user: { id: data.user.id, email: data.user.email ?? null } });
}));

app.get("/api/v1/public/sermons", asyncRoute(async (req, res) => {
  const parsed = paginationSchema.safeParse(req.query);
  if (!parsed.success) return res.status(400).json({ error: "Invalid pagination parameters" });
  const { limit, offset } = parsed.data;
  const { data, error } = await supabaseFor().from("sermons")
    .select("id,title,slug,description,scripture_reference,media_url,speaker,published_at")
    .eq("published", true).order("published_at", { ascending: false })
    .range(offset, offset + limit - 1);
  if (error) throw error;
  return res.json({ data, limit, offset });
}));

app.get("/api/v1/public/events", asyncRoute(async (req, res) => {
  const parsed = paginationSchema.safeParse(req.query);
  if (!parsed.success) return res.status(400).json({ error: "Invalid pagination parameters" });
  const { limit, offset } = parsed.data;
  const { data, error } = await supabaseFor().from("events")
    .select("id,title,description,starts_at,ends_at,location,livestream_url")
    .eq("published", true).order("starts_at", { ascending: true })
    .range(offset, offset + limit - 1);
  if (error) throw error;
  return res.json({ data, limit, offset });
}));

app.get("/api/v1/public/testimonies", asyncRoute(async (req, res) => {
  const parsed = paginationSchema.safeParse(req.query);
  if (!parsed.success) return res.status(400).json({ error: "Invalid pagination parameters" });
  const { limit, offset } = parsed.data;
  const { data, error } = await supabaseFor().from("testimonies")
    .select("id,display_name,testimony_text,created_at")
    .eq("publication_status", "published").eq("consent_to_publish", true)
    .order("created_at", { ascending: false }).range(offset, offset + limit - 1);
  if (error) throw error;
  return res.json({ data, limit, offset });
}));

app.use((err, _req, res, _next) => {
  console.error("[api-error]", err?.message || "Unknown error");
  if (res.headersSent) return;
  const status = err?.message === "Origin not allowed by CORS" ? 403 : 500;
  return res.status(status).json({ error: status === 403 ? "Origin not allowed" : "Request could not be completed" });
});

app.listen(PORT, "0.0.0.0", () => {
  console.log(`${SERVICE_NAME} listening on port ${PORT}`);
});
