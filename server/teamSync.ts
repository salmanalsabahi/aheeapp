import crypto from 'crypto';
import type { Express, Request, Response } from 'express';
import fs from 'fs';
import path from 'path';

export type TeamRole = 'owner' | 'cashier' | 'rep' | 'secretary';

export type TeamEventType =
  | 'merchant_product'
  | 'merchant_sale'
  | 'merchant_party_payment'
  | 'pharmacy_drug'
  | 'pharmacy_rep_drop'
  | 'clinic_patient'
  | 'clinic_plan'
  | 'team_snapshot';

interface StoredMember {
  id: string;
  name: string;
  phone: string;
  role: TeamRole;
  tokenHash: string;
  createdAt: string;
  lastSeenAt: string;
  revoked: boolean;
}

interface StoredInvite {
  id: string;
  code: string;
  memberName: string;
  phone: string;
  role: Exclude<TeamRole, 'owner'>;
  createdAt: string;
  expiresAt: string;
  usedByMemberId: string | null;
  revoked: boolean;
}

interface StoredEvent {
  seq: number;
  id: string;
  type: TeamEventType;
  actorId: string;
  actorName: string;
  actorRole: TeamRole;
  createdAt: string;
  payload: Record<string, unknown>;
}

interface TeamSnapshot {
  merchantProducts: Array<Record<string, unknown>>;
  merchantParties: Array<Record<string, unknown>>;
  pharmacyDrugs: Array<Record<string, unknown>>;
  pharmacyRepDrops: Array<Record<string, unknown>>;
  clinicPatients: Array<Record<string, unknown>>;
  clinicPlans: Array<Record<string, unknown>>;
}

interface StoredTeam {
  id: string;
  businessName: string;
  ownerName: string;
  createdAt: string;
  nextSeq: number;
  members: StoredMember[];
  invites: StoredInvite[];
  events: StoredEvent[];
  snapshot: TeamSnapshot;
}

interface TeamStoreFile {
  teams: Record<string, StoredTeam>;
}

interface SseClient {
  res: Response;
  memberId: string;
  role: TeamRole;
}

const VALID_EMPLOYEE_ROLES = new Set<Exclude<TeamRole, 'owner'>>([
  'cashier',
  'rep',
  'secretary',
]);

const ROLE_ALLOWED_WRITE_EVENTS: Record<TeamRole, Set<TeamEventType>> = {
  owner: new Set<TeamEventType>([
    'merchant_product',
    'merchant_sale',
    'merchant_party_payment',
    'pharmacy_drug',
    'pharmacy_rep_drop',
    'clinic_patient',
    'clinic_plan',
    'team_snapshot',
  ]),
  cashier: new Set<TeamEventType>(['merchant_sale', 'merchant_party_payment']),
  rep: new Set<TeamEventType>(['pharmacy_rep_drop']),
  secretary: new Set<TeamEventType>(['clinic_patient', 'clinic_plan']),
};

const ROLE_ALLOWED_READ_EVENTS: Record<TeamRole, Set<TeamEventType>> = {
  owner: ROLE_ALLOWED_WRITE_EVENTS.owner,
  cashier: new Set<TeamEventType>([
    'merchant_product',
    'merchant_sale',
    'merchant_party_payment',
    'team_snapshot',
  ]),
  rep: new Set<TeamEventType>([
    'pharmacy_drug',
    'pharmacy_rep_drop',
    'team_snapshot',
  ]),
  secretary: new Set<TeamEventType>([
    'clinic_patient',
    'clinic_plan',
    'team_snapshot',
  ]),
};

const MAX_EVENTS_PER_TEAM = 600;
const INVITE_TTL_MS = 72 * 60 * 60 * 1000;

function sha256Hex(value: string): string {
  return crypto.createHash('sha256').update(value).digest('hex');
}

function constantTimeHexEqual(a: string, b: string): boolean {
  if (a.length !== b.length) return false;
  try {
    return crypto.timingSafeEqual(Buffer.from(a, 'hex'), Buffer.from(b, 'hex'));
  } catch {
    return false;
  }
}

function generateBearerToken(): string {
  return `mnz_${crypto.randomBytes(24).toString('base64url')}`;
}

function generateInviteCode(): string {
  const alphabet = 'ABCDEFGHJKLMNPQRSTUVWXYZ23456789';
  const bytes = crypto.randomBytes(6);
  let suffix = '';
  for (let i = 0; i < 6; i++) {
    suffix += alphabet[bytes[i] % alphabet.length];
  }
  return `MNZ-${suffix}`;
}

function cleanStr(val: unknown, maxLen = 200): string {
  if (typeof val !== 'string') return '';
  return val.trim().slice(0, maxLen);
}

function emptySnapshot(): TeamSnapshot {
  return {
    merchantProducts: [],
    merchantParties: [],
    pharmacyDrugs: [],
    pharmacyRepDrops: [],
    clinicPatients: [],
    clinicPlans: [],
  };
}

function redactPayloadForRole(
  role: TeamRole,
  eventType: TeamEventType,
  payload: Record<string, unknown>
): Record<string, unknown> {
  if (role === 'owner') return payload;
  if (role === 'cashier') {
    const clone: Record<string, unknown> = { ...payload };
    delete clone.costPrice;
    delete clone.totalCost;
    delete clone.profitAmount;
    delete clone.netMonthProfit;
    delete clone.todayProfitTotal;
    if (Array.isArray(clone.items)) {
      clone.items = clone.items.map((item) => {
        if (item && typeof item === 'object') {
          const itemClone = { ...(item as Record<string, unknown>) };
          delete itemClone.costPrice;
          return itemClone;
        }
        return item;
      });
    }
    if (eventType === 'team_snapshot') {
      if (Array.isArray(clone.merchantProducts)) {
        clone.merchantProducts = clone.merchantProducts.map((p) => {
          if (p && typeof p === 'object') {
            const pClone = { ...(p as Record<string, unknown>) };
            delete pClone.costPrice;
            return pClone;
          }
          return p;
        });
      }
      delete clone.pharmacyDrugs;
      delete clone.pharmacyRepDrops;
      delete clone.clinicPatients;
      delete clone.clinicPlans;
    }
    return clone;
  }
  if (role === 'rep' && eventType === 'team_snapshot') {
    return {
      pharmacyDrugs: Array.isArray(payload.pharmacyDrugs) ? payload.pharmacyDrugs : [],
      pharmacyRepDrops: Array.isArray(payload.pharmacyRepDrops)
        ? payload.pharmacyRepDrops
        : [],
    };
  }
  if (role === 'secretary' && eventType === 'team_snapshot') {
    return {
      clinicPatients: Array.isArray(payload.clinicPatients) ? payload.clinicPatients : [],
      clinicPlans: Array.isArray(payload.clinicPlans) ? payload.clinicPlans : [],
    };
  }
  return payload;
}

function redactSnapshotForRole(role: TeamRole, snap: TeamSnapshot): Partial<TeamSnapshot> {
  if (role === 'owner') return snap;
  if (role === 'cashier') {
    return {
      merchantProducts: snap.merchantProducts.map((p) => {
        const clone = { ...p };
        delete clone.costPrice;
        return clone;
      }),
      merchantParties: snap.merchantParties,
    };
  }
  if (role === 'rep') {
    return {
      pharmacyDrugs: snap.pharmacyDrugs,
      pharmacyRepDrops: snap.pharmacyRepDrops,
    };
  }
  return {
    clinicPatients: snap.clinicPatients,
    clinicPlans: snap.clinicPlans,
  };
}

function sanitizeSnapshotSection(
  arr: unknown,
  maxItems = 400
): Array<Record<string, unknown>> {
  if (!Array.isArray(arr)) return [];
  return arr
    .filter((x): x is Record<string, unknown> => Boolean(x && typeof x === 'object' && !Array.isArray(x)))
    .slice(0, maxItems);
}

function upsertById(
  list: Array<Record<string, unknown>>,
  record: Record<string, unknown>,
  maxItems = 500
): Array<Record<string, unknown>> {
  const id = typeof record.id === 'string' ? record.id : '';
  if (!id) return list;
  const idx = list.findIndex((x) => x.id === id);
  if (idx >= 0) {
    const next = [...list];
    next[idx] = record;
    return next;
  }
  return [record, ...list].slice(0, maxItems);
}

export function registerTeamSyncRoutes(app: Express, rootDir: string) {
  const dataDir = path.resolve(rootDir, 'data');
  const storePath = path.resolve(dataDir, 'team-sync.json');
  if (!storePath.startsWith(dataDir + path.sep)) {
    throw new Error('Invalid team sync store path');
  }

  let store: TeamStoreFile = { teams: {} };
  try {
    fs.mkdirSync(dataDir, { recursive: true });
    if (fs.existsSync(storePath)) {
      const raw = fs.readFileSync(storePath, 'utf-8');
      const parsed = JSON.parse(raw) as TeamStoreFile;
      if (parsed && typeof parsed === 'object' && parsed.teams) {
        store = parsed;
      }
    }
  } catch (err) {
    console.warn('[team-sync] Starting with fresh store:', err);
  }

  function persistStore() {
    try {
      fs.mkdirSync(dataDir, { recursive: true });
      const tmpPath = `${storePath}.tmp`;
      fs.writeFileSync(tmpPath, JSON.stringify(store, null, 2), 'utf-8');
      fs.renameSync(tmpPath, storePath);
    } catch (err) {
      console.error('[team-sync] Persist failed:', err);
    }
  }

  const sseClients = new Map<string, Set<SseClient>>();

  function broadcastEvent(team: StoredTeam, event: StoredEvent) {
    const clients = sseClients.get(team.id);
    if (!clients || clients.size === 0) return;

    for (const client of clients) {
      if (!ROLE_ALLOWED_READ_EVENTS[client.role].has(event.type)) {
        continue;
      }
      const redacted = {
        ...event,
        payload: redactPayloadForRole(client.role, event.type, event.payload),
      };
      try {
        client.res.write(`event: team_update\ndata: ${JSON.stringify(redacted)}\n\n`);
      } catch {
        clients.delete(client);
      }
    }
  }

  function authenticateRequest(
    req: Request
  ): { team: StoredTeam; member: StoredMember } | null {
    const authHeader = req.headers.authorization;
    if (!authHeader || !authHeader.startsWith('Bearer ')) {
      return null;
    }
    const rawToken = authHeader.slice(7).trim();
    if (!rawToken || rawToken.length < 16) return null;
    const tokenHash = sha256Hex(rawToken);

    for (const team of Object.values(store.teams)) {
      for (const member of team.members) {
        if (!member.revoked && constantTimeHexEqual(member.tokenHash, tokenHash)) {
          member.lastSeenAt = new Date().toISOString();
          return { team, member };
        }
      }
    }
    return null;
  }

  function applyOriginSafety(req: Request, res: Response, next: () => void) {
    const origin = req.headers.origin;
    if (origin) {
      const forwardedHost = req.headers['x-forwarded-host'];
      const host =
        (typeof forwardedHost === 'string' && forwardedHost.split(',')[0].trim()) ||
        req.headers.host ||
        '';
      try {
        const parsedOrigin = new URL(origin);
        if (host && parsedOrigin.host === host) {
          res.setHeader('Access-Control-Allow-Origin', origin);
          res.setHeader('Vary', 'Origin');
        }
      } catch {
        // Ignore invalid origin
      }
    }
    res.setHeader('Access-Control-Allow-Methods', 'GET, POST, DELETE, OPTIONS');
    res.setHeader('Access-Control-Allow-Headers', 'Content-Type, Authorization');
    if (req.method === 'OPTIONS') {
      return res.sendStatus(204);
    }
    return next();
  }

  app.use('/api/team', applyOriginSafety);

  // 1. Owner creates a multi-user team workspace
  app.post('/api/team/create', (req, res) => {
    const body = req.body as {
      businessName?: unknown;
      ownerName?: unknown;
      phone?: unknown;
    };
    const businessName = cleanStr(body?.businessName, 120) || 'منشأة مُنظّم';
    const ownerName = cleanStr(body?.ownerName, 100) || 'المدير الرئيسي';
    const phone = cleanStr(body?.phone, 32);

    const teamId = `tm_${crypto.randomBytes(6).toString('hex')}`;
    const ownerId = `mem_${crypto.randomBytes(6).toString('hex')}`;
    const ownerToken = generateBearerToken();
    const nowIso = new Date().toISOString();

    const ownerMember: StoredMember = {
      id: ownerId,
      name: ownerName,
      phone,
      role: 'owner',
      tokenHash: sha256Hex(ownerToken),
      createdAt: nowIso,
      lastSeenAt: nowIso,
      revoked: false,
    };

    const team: StoredTeam = {
      id: teamId,
      businessName,
      ownerName,
      createdAt: nowIso,
      nextSeq: 1,
      members: [ownerMember],
      invites: [],
      events: [],
      snapshot: emptySnapshot(),
    };

    store.teams[teamId] = team;
    persistStore();

    return res.status(201).json({
      teamId,
      businessName,
      ownerName,
      memberId: ownerId,
      role: 'owner',
      token: ownerToken,
      latestSeq: 0,
    });
  });

  // 2. Owner generates an invite code / link for a cashier, rep, or secretary
  app.post('/api/team/invites', (req, res) => {
    const auth = authenticateRequest(req);
    if (!auth) {
      return res.status(401).json({ error: 'جلسة الفريق غير صالحة أو منتهية.' });
    }
    if (auth.member.role !== 'owner') {
      return res.status(403).json({ error: 'فقط صاحب الحساب الرئيسي يمكنه دعوة الموظفين.' });
    }

    const body = req.body as {
      memberName?: unknown;
      role?: unknown;
      phone?: unknown;
    };
    const role = cleanStr(body?.role, 24) as Exclude<TeamRole, 'owner'>;
    if (!VALID_EMPLOYEE_ROLES.has(role)) {
      return res.status(400).json({
        error: 'الدور الوظيفي غير صالح. الأدوار المتاحة: cashier أو rep أو secretary.',
      });
    }
    const memberName = cleanStr(body?.memberName, 100);
    if (!memberName) {
      return res.status(400).json({ error: 'يرجى إدخال اسم الموظف أو المندوب.' });
    }
    const phone = cleanStr(body?.phone, 32);

    let code = generateInviteCode();
    const existingCodes = new Set(auth.team.invites.map((i) => i.code));
    while (existingCodes.has(code)) {
      code = generateInviteCode();
    }

    const now = Date.now();
    const invite: StoredInvite = {
      id: `inv_${crypto.randomBytes(5).toString('hex')}`,
      code,
      memberName,
      phone,
      role,
      createdAt: new Date(now).toISOString(),
      expiresAt: new Date(now + INVITE_TTL_MS).toISOString(),
      usedByMemberId: null,
      revoked: false,
    };

    auth.team.invites.unshift(invite);
    if (auth.team.invites.length > 100) {
      auth.team.invites = auth.team.invites.slice(0, 100);
    }
    persistStore();

    const baseAppUrl =
      process.env.APP_URL?.trim().replace(/\/$/, '') ||
      `${req.protocol}://${req.get('host') ?? ''}`;
    const inviteLink = `${baseAppUrl}/join?code=${encodeURIComponent(code)}`;

    return res.status(201).json({
      invite: {
        id: invite.id,
        code: invite.code,
        memberName: invite.memberName,
        phone: invite.phone,
        role: invite.role,
        expiresAt: invite.expiresAt,
        inviteLink,
      },
    });
  });

  // 3. Employee joins via invite code (or extracted link code)
  app.post('/api/team/join', (req, res) => {
    const body = req.body as { code?: unknown; deviceName?: unknown };
    let rawCode = cleanStr(body?.code, 250).toUpperCase();
    const match = rawCode.match(/MNZ-[A-Z0-9]{6}/);
    if (match) {
      rawCode = match[0];
    }
    if (!/^MNZ-[A-Z0-9]{6}$/.test(rawCode)) {
      return res.status(400).json({ error: 'صيغة كود الدعوة غير صحيحة (مثال: MNZ-AB12CD).' });
    }

    let matchedTeam: StoredTeam | null = null;
    let matchedInvite: StoredInvite | null = null;
    for (const team of Object.values(store.teams)) {
      const inv = team.invites.find((i) => i.code === rawCode);
      if (inv) {
        matchedTeam = team;
        matchedInvite = inv;
        break;
      }
    }

    if (!matchedTeam || !matchedInvite) {
      return res.status(404).json({ error: 'كود الدعوة غير موجود. تأكد من الكود مع المدير.' });
    }
    if (matchedInvite.revoked) {
      return res.status(403).json({ error: 'تم إلغاء هذه الدعوة من قِبل المدير.' });
    }
    if (matchedInvite.usedByMemberId) {
      return res.status(409).json({ error: 'تم استخدام كود الدعوة مسبقاً. اطلب كوداً جديداً.' });
    }
    if (Date.now() > Date.parse(matchedInvite.expiresAt)) {
      return res.status(410).json({ error: 'انتهت صلاحية كود الدعوة.' });
    }

    const memberToken = generateBearerToken();
    const memberId = `mem_${crypto.randomBytes(6).toString('hex')}`;
    const nowIso = new Date().toISOString();
    const displayName = cleanStr(body?.deviceName, 80) || matchedInvite.memberName;

    const newMember: StoredMember = {
      id: memberId,
      name: displayName,
      phone: matchedInvite.phone,
      role: matchedInvite.role,
      tokenHash: sha256Hex(memberToken),
      createdAt: nowIso,
      lastSeenAt: nowIso,
      revoked: false,
    };

    matchedInvite.usedByMemberId = memberId;
    matchedTeam.members.push(newMember);
    persistStore();

    return res.status(200).json({
      teamId: matchedTeam.id,
      businessName: matchedTeam.businessName,
      ownerName: matchedTeam.ownerName,
      memberId: newMember.id,
      memberName: newMember.name,
      role: newMember.role,
      token: memberToken,
      latestSeq: matchedTeam.nextSeq - 1,
      snapshot: redactSnapshotForRole(newMember.role, matchedTeam.snapshot),
    });
  });

  // 4. Owner lists members & pending invites
  app.get('/api/team/members', (req, res) => {
    const auth = authenticateRequest(req);
    if (!auth) {
      return res.status(401).json({ error: 'جلسة الفريق غير صالحة.' });
    }
    const isOwner = auth.member.role === 'owner';

    const members = auth.team.members
      .filter((m) => !m.revoked)
      .map((m) => ({
        id: m.id,
        name: m.name,
        phone: m.phone,
        role: m.role,
        createdAt: m.createdAt,
        lastSeenAt: m.lastSeenAt,
      }));

    const invites = isOwner
      ? auth.team.invites
          .filter((i) => !i.revoked && !i.usedByMemberId && Date.now() <= Date.parse(i.expiresAt))
          .map((i) => ({
            id: i.id,
            code: i.code,
            memberName: i.memberName,
            phone: i.phone,
            role: i.role,
            expiresAt: i.expiresAt,
          }))
      : [];

    return res.json({
      teamId: auth.team.id,
      businessName: auth.team.businessName,
      ownerName: auth.team.ownerName,
      selfRole: auth.member.role,
      latestSeq: auth.team.nextSeq - 1,
      members,
      invites,
    });
  });

  // 5. Owner revokes a member
  app.delete('/api/team/members/:memberId', (req, res) => {
    const auth = authenticateRequest(req);
    if (!auth) {
      return res.status(401).json({ error: 'غير مصرح.' });
    }
    if (auth.member.role !== 'owner') {
      return res.status(403).json({ error: 'فقط المدير يمكنه إيقاف الموظفين.' });
    }
    const targetId = cleanStr(req.params.memberId, 64);
    const target = auth.team.members.find((m) => m.id === targetId);
    if (!target || target.role === 'owner') {
      return res.status(404).json({ error: 'الموظف غير موجود.' });
    }
    target.revoked = true;
    persistStore();

    // Disconnect active SSE streams belonging to revoked member
    const clients = sseClients.get(auth.team.id);
    if (clients) {
      for (const c of clients) {
        if (c.memberId === targetId) {
          try {
            c.res.end();
          } catch {
            // Ignore
          }
          clients.delete(c);
        }
      }
    }

    return res.json({ ok: true, revokedMemberId: targetId });
  });

  // 6. Push a live sync event (RBAC-checked & redacted on server)
  app.post('/api/team/events', (req, res) => {
    const auth = authenticateRequest(req);
    if (!auth) {
      return res.status(401).json({ error: 'جلسة الفريق غير صالحة أو تم إيقاف صلاحيتك.' });
    }

    const body = req.body as {
      type?: unknown;
      payload?: unknown;
    };
    const eventType = cleanStr(body?.type, 64) as TeamEventType;
    const allowedWrite = ROLE_ALLOWED_WRITE_EVENTS[auth.member.role];
    if (!allowedWrite.has(eventType)) {
      return res.status(403).json({
        error: `دورك (${auth.member.role}) لا يملك صلاحية تنفيذ هذا الحدث (${eventType}).`,
      });
    }

    if (!body?.payload || typeof body.payload !== 'object' || Array.isArray(body.payload)) {
      return res.status(400).json({ error: 'بيانات الحدث غير صالحة.' });
    }

    const rawPayload = body.payload as Record<string, unknown>;
    const team = auth.team;
    const seq = team.nextSeq++;

    // Update materialized snapshot
    if (eventType === 'team_snapshot' && auth.member.role === 'owner') {
      if (rawPayload.merchantProducts) {
        team.snapshot.merchantProducts = sanitizeSnapshotSection(rawPayload.merchantProducts);
      }
      if (rawPayload.merchantParties) {
        team.snapshot.merchantParties = sanitizeSnapshotSection(rawPayload.merchantParties);
      }
      if (rawPayload.pharmacyDrugs) {
        team.snapshot.pharmacyDrugs = sanitizeSnapshotSection(rawPayload.pharmacyDrugs);
      }
      if (rawPayload.pharmacyRepDrops) {
        team.snapshot.pharmacyRepDrops = sanitizeSnapshotSection(rawPayload.pharmacyRepDrops);
      }
      if (rawPayload.clinicPatients) {
        team.snapshot.clinicPatients = sanitizeSnapshotSection(rawPayload.clinicPatients);
      }
      if (rawPayload.clinicPlans) {
        team.snapshot.clinicPlans = sanitizeSnapshotSection(rawPayload.clinicPlans);
      }
    } else if (eventType === 'merchant_product') {
      team.snapshot.merchantProducts = upsertById(team.snapshot.merchantProducts, rawPayload);
    } else if (eventType === 'pharmacy_drug') {
      team.snapshot.pharmacyDrugs = upsertById(team.snapshot.pharmacyDrugs, rawPayload);
    } else if (eventType === 'pharmacy_rep_drop') {
      team.snapshot.pharmacyRepDrops = upsertById(team.snapshot.pharmacyRepDrops, rawPayload);
    } else if (eventType === 'clinic_patient') {
      team.snapshot.clinicPatients = upsertById(team.snapshot.clinicPatients, rawPayload);
    } else if (eventType === 'clinic_plan') {
      team.snapshot.clinicPlans = upsertById(team.snapshot.clinicPlans, rawPayload);
    }

    const event: StoredEvent = {
      seq,
      id: `evt_${crypto.randomBytes(6).toString('hex')}`,
      type: eventType,
      actorId: auth.member.id,
      actorName: auth.member.name,
      actorRole: auth.member.role,
      createdAt: new Date().toISOString(),
      payload: rawPayload,
    };

    team.events.push(event);
    if (team.events.length > MAX_EVENTS_PER_TEAM) {
      team.events = team.events.slice(team.events.length - MAX_EVENTS_PER_TEAM);
    }
    persistStore();
    broadcastEvent(team, event);

    return res.status(201).json({
      ok: true,
      seq: event.seq,
      eventId: event.id,
    });
  });

  // 7. Fetch missed events & redacted snapshot
  app.get('/api/team/events', (req, res) => {
    const auth = authenticateRequest(req);
    if (!auth) {
      return res.status(401).json({ error: 'جلسة الفريق غير صالحة.' });
    }
    const since = Math.max(0, Number.parseInt(String(req.query.since ?? '0'), 10) || 0);
    const allowedRead = ROLE_ALLOWED_READ_EVENTS[auth.member.role];

    const events = auth.team.events
      .filter((e) => e.seq > since && allowedRead.has(e.type))
      .map((e) => ({
        ...e,
        payload: redactPayloadForRole(auth.member.role, e.type, e.payload),
      }));

    return res.json({
      teamId: auth.team.id,
      businessName: auth.team.businessName,
      selfRole: auth.member.role,
      latestSeq: auth.team.nextSeq - 1,
      events,
      snapshot: redactSnapshotForRole(auth.member.role, auth.team.snapshot),
    });
  });

  // 8. Real-time Server-Sent Events (SSE) stream via Authorization Bearer header
  app.get('/api/team/stream', (req, res) => {
    const auth = authenticateRequest(req);
    if (!auth) {
      return res.status(401).json({ error: 'جلسة الفريق غير صالحة.' });
    }

    const since = Math.max(0, Number.parseInt(String(req.query.since ?? '0'), 10) || 0);
    res.setHeader('Content-Type', 'text/event-stream; charset=utf-8');
    res.setHeader('Cache-Control', 'no-cache, no-transform');
    res.setHeader('Connection', 'keep-alive');
    res.setHeader('X-Accel-Buffering', 'no');
    res.flushHeaders?.();
    res.write('retry: 3000\n\n');

    const allowedRead = ROLE_ALLOWED_READ_EVENTS[auth.member.role];
    const missed = auth.team.events.filter((e) => e.seq > since && allowedRead.has(e.type));
    for (const evt of missed) {
      const redacted = {
        ...evt,
        payload: redactPayloadForRole(auth.member.role, evt.type, evt.payload),
      };
      res.write(`event: team_update\ndata: ${JSON.stringify(redacted)}\n\n`);
    }

    let set = sseClients.get(auth.team.id);
    if (!set) {
      set = new Set<SseClient>();
      sseClients.set(auth.team.id, set);
    }
    const client: SseClient = {
      res,
      memberId: auth.member.id,
      role: auth.member.role,
    };
    set.add(client);

    const keepAlive = setInterval(() => {
      try {
        res.write(': keepalive\n\n');
      } catch {
        clearInterval(keepAlive);
      }
    }, 25_000);

    req.on('close', () => {
      clearInterval(keepAlive);
      set?.delete(client);
    });
  });
}
