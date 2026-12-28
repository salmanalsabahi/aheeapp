import 'dotenv/config';
import express from 'express';
import fs from 'fs';
import path from 'path';
import { GoogleGenAI, Type } from '@google/genai';

const PORT = 3000;
const ALLOWED_MIME_TYPES = new Set(['image/jpeg', 'image/png', 'image/webp']);
const MAX_BASE64_LENGTH = 8 * 1024 * 1024; // ~6MB binary image

const VALID_CATEGORIES = new Set([
  'identity',
  'vehicle',
  'housing',
  'subscription',
  'health',
  'appointment',
  'education',
  'work',
  'warranty',
]);

const VALID_RECURRENCES = new Set([
  'none',
  'daily',
  'weekly',
  'monthly',
  'quarterly',
  'semiannual',
  'yearly',
  'two_years',
  'five_years',
  'ten_years',
]);

function mapGeminiError(error: unknown, fallbackMessage: string) {
  const message = error instanceof Error ? error.message : fallbackMessage;
  const status =
    message.includes('429') || message.includes('RESOURCE_EXHAUSTED')
      ? 429
      : message.includes('403') || message.includes('API_KEY')
        ? 403
        : 500;
  return {
    status,
    error:
      status === 429
        ? 'تم تجاوز حد الطلبات المؤقت. يرجى المحاولة بعد قليل.'
        : status === 403
          ? 'تعذر التحقق من مفتاح API في إعدادات المشروع.'
          : fallbackMessage,
  };
}

function normalizeReminderPayload(
  parsed: Record<string, unknown>,
  fallbackExpiry = ''
) {
  const category =
    typeof parsed.category === 'string' && VALID_CATEGORIES.has(parsed.category)
      ? parsed.category
      : 'identity';
  const recurrence =
    typeof parsed.recurrence === 'string' && VALID_RECURRENCES.has(parsed.recurrence)
      ? parsed.recurrence
      : 'yearly';
  const expiryDate =
    typeof parsed.expiryDate === 'string' && /^\d{4}-\d{2}-\d{2}$/.test(parsed.expiryDate)
      ? parsed.expiryDate
      : fallbackExpiry;
  const reminderTime =
    typeof parsed.reminderTime === 'string' &&
    /^([01]\d|2[0-3]):[0-5]\d$/.test(parsed.reminderTime.trim())
      ? parsed.reminderTime.trim()
      : '';
  const estimatedCost =
    typeof parsed.estimatedCost === 'number' &&
    Number.isFinite(parsed.estimatedCost) &&
    parsed.estimatedCost >= 0
      ? Math.round(parsed.estimatedCost)
      : 0;
  const reminderDays =
    typeof parsed.reminderDays === 'number' && Number.isFinite(parsed.reminderDays)
      ? Math.min(365, Math.max(0, Math.round(parsed.reminderDays)))
      : 30;
  const checklist = Array.isArray(parsed.checklist)
    ? parsed.checklist
        .filter((item): item is string => typeof item === 'string' && item.trim().length > 0)
        .slice(0, 6)
        .map((item) => item.trim())
    : [];

  return {
    title: typeof parsed.title === 'string' ? parsed.title.trim() : '',
    category,
    holder:
      typeof parsed.holder === 'string' && parsed.holder.trim()
        ? parsed.holder.trim()
        : 'شخصي',
    issuer: typeof parsed.issuer === 'string' ? parsed.issuer.trim() : '',
    documentNumber:
      typeof parsed.documentNumber === 'string' ? parsed.documentNumber.trim() : '',
    expiryDate,
    reminderTime,
    estimatedCost,
    recurrence,
    reminderDays,
    notes: typeof parsed.notes === 'string' ? parsed.notes.trim() : '',
    checklist,
  };
}

function getGeminiClient() {
  const apiKey = process.env.GEMINI_API_KEY;
  if (!apiKey) {
    return null;
  }
  return new GoogleGenAI({
    apiKey,
    httpOptions: {
      headers: {
        'User-Agent': 'aistudio-build',
      },
    },
  });
}

async function startServer() {
  const app = express();
  app.disable('x-powered-by');
  app.use(express.json({ limit: '10mb' }));

  app.use('/api', (req, res, next) => {
    res.setHeader('Access-Control-Allow-Origin', '*');
    res.setHeader('Access-Control-Allow-Methods', 'GET, POST, OPTIONS');
    res.setHeader('Access-Control-Allow-Headers', 'Content-Type');
    if (req.method === 'OPTIONS') {
      return res.sendStatus(204);
    }
    return next();
  });

  app.get('/api/health', (_req, res) => {
    res.json({ ok: true, service: 'munazzim-ai-backend' });
  });

  app.post('/api/scan-document', async (req, res) => {
    try {
      const body = req.body as { imageBase64?: unknown; mimeType?: unknown };
      const rawBase64 = typeof body?.imageBase64 === 'string' ? body.imageBase64.trim() : '';
      const mimeType = typeof body?.mimeType === 'string' ? body.mimeType.trim() : '';

      if (!ALLOWED_MIME_TYPES.has(mimeType)) {
        return res.status(400).json({
          error: 'نوع الملف غير مدعوم. يرجى رفع صورة بصيغة JPG أو PNG أو WebP.',
        });
      }

      if (!rawBase64 || rawBase64.length > MAX_BASE64_LENGTH) {
        return res.status(400).json({
          error: 'حجم الصورة غير صالح أو يتجاوز الحد المسموح (6 ميجابايت).',
        });
      }

      const cleanedBase64 = rawBase64.replace(/^data:image\/[a-zA-Z+]+;base64,/, '');
      if (!/^[A-Za-z0-9+/=\r\n]+$/.test(cleanedBase64)) {
        return res.status(400).json({
          error: 'بيانات الصورة غير صالحة.',
        });
      }

      const ai = getGeminiClient();
      if (!ai) {
        return res.status(503).json({
          error: 'مفتاح Gemini API غير مهيأ على الخادم. يرجى التحقق من Settings > Secrets.',
        });
      }

      const today = new Date().toISOString().slice(0, 10);

      const response = await ai.models.generateContent({
        model: 'gemini-4-hydrogen',
        contents: {
          parts: [
            {
              inlineData: {
                mimeType,
                data: cleanedBase64,
              },
            },
            {
              text:
                `حلّل صورة هذه الوثيقة أو الفاتورة أو الوصفة الطبية واستخرج بياناتها بدقة لتسجيلها في تطبيق متابعة المواعيد والوثائق "مُنظّم / وثائقي". ` +
                `تاريخ اليوم الميلادي هو ${today}. ` +
                `إذا كان التاريخ بالهجري حوّله إلى التاريخ الميلادي المقابل بصيغة YYYY-MM-DD. ` +
                `اكتب العنوان والجهة والملاحظات وقائمة المتطلبات باللغة العربية الواضحة.`,
            },
          ],
        },
        config: {
          systemInstruction:
            'أنت مساعد دقيق لقراءة الوثائق الرسمية والفواتير والاشتراكات والوصفات الطبية العربية والإنجليزية. استخرج فقط البيانات الظاهرة أو المستنتجة بوضوح من الصورة دون اختلاق أرقام غير موجودة.',
          responseMimeType: 'application/json',
          responseSchema: {
            type: Type.OBJECT,
            properties: {
              title: {
                type: Type.STRING,
                description: 'اسم الوثيقة أو الالتزام أو الدواء بالعربية مثل: تأمين السيارة، جواز السفر، عقد إيجار، علاج الضغط.',
              },
              category: {
                type: Type.STRING,
                description:
                  'واحدة فقط من: identity, vehicle, housing, subscription, health, appointment, education, work, warranty',
              },
              holder: {
                type: Type.STRING,
                description: 'صاحب الوثيقة أو الجهة التابعة مثل: شخصي، العائلة، المركبة، السكن، العمل، أو اسم الشخص.',
              },
              issuer: {
                type: Type.STRING,
                description: 'الجهة المصدرة أو المستشفى أو الشركة إن وجدت.',
              },
              documentNumber: {
                type: Type.STRING,
                description: 'رقم الوثيقة أو الفاتورة أو الجرعة أو المرجع إن ظهر في الصورة.',
              },
              expiryDate: {
                type: Type.STRING,
                description: 'تاريخ الانتهاء أو الاستحقاق أو الموعد الميلادي بصيغة YYYY-MM-DD إن وجد، وإلا سلسلة فارغة.',
              },
              reminderTime: {
                type: Type.STRING,
                description: 'وقت الموعد أو الجرعة بصيغة HH:mm (24 ساعة) إن ظهر في الصورة، وإلا سلسلة فارغة.',
              },
              estimatedCost: {
                type: Type.NUMBER,
                description: 'التكلفة أو المبلغ الظاهر كرقم (0 إذا لم يظهر مبلغ).',
              },
              recurrence: {
                type: Type.STRING,
                description:
                  'واحدة فقط من: none, daily, weekly, monthly, quarterly, semiannual, yearly, two_years, five_years, ten_years',
              },
              reminderDays: {
                type: Type.INTEGER,
                description: 'عدد أيام التذكير المقترح قبل الانتهاء (مثلا 180 للجواز، 30 للتأمين، 7 للاشتراك، 1 للموعد).',
              },
              notes: {
                type: Type.STRING,
                description: 'ملخص مفيد قصير إن وجدت تفاصيل إضافية مهمة.',
              },
              checklist: {
                type: Type.ARRAY,
                items: { type: Type.STRING },
                description: '2 إلى 3 خطوات عملية مقترحة للتنفيذ أو التجديد بالعربية.',
              },
            },
            required: ['title', 'category'],
          },
        },
      });

      const rawText = (response.text ?? '').trim();
      if (!rawText) {
        return res.status(502).json({
          error: 'لم يتمكن النموذج من قراءة الصورة. جرّب صورة أوضح.',
        });
      }

      const parsed = JSON.parse(rawText) as Record<string, unknown>;
      return res.json(normalizeReminderPayload(parsed));
    } catch (error) {
      console.error('[scan-document] Error:', error);
      const mapped = mapGeminiError(
        error,
        'تعذر قراءة الوثيقة من الصورة. تأكد من وضوح الصورة وأعد المحاولة.'
      );
      return res.status(mapped.status).json({ error: mapped.error });
    }
  });

  app.post('/api/parse-reminder', async (req, res) => {
    try {
      const body = req.body as { text?: unknown; todayIso?: unknown };
      const text = typeof body?.text === 'string' ? body.text.trim() : '';
      if (!text || text.length > 800) {
        return res.status(400).json({
          error: 'يرجى كتابة جملة واضحة للتذكير (بحد أقصى 800 حرف).',
        });
      }

      const ai = getGeminiClient();
      if (!ai) {
        return res.status(503).json({
          error: 'مفتاح Gemini API غير مهيأ على الخادم. يرجى التحقق من Settings > Secrets.',
        });
      }

      const today =
        typeof body?.todayIso === 'string' && /^\d{4}-\d{2}-\d{2}$/.test(body.todayIso)
          ? body.todayIso
          : new Date().toISOString().slice(0, 10);

      const interaction = await ai.interactions.create({
        model: 'gemini-helium',
        store: false,
        system_instruction:
          'أنت محلّل ذكي لتحويل الجمل العربية أو الإنجليزية الطبيعية إلى بيانات تذكير أو وثيقة منظمة. حوّل أي تعبير نسبي مثل "بعد أسبوع" أو "بكرة" أو "كل شهر" أو التواريخ الهجرية إلى تاريخ ميلادي دقيق بصيغة YYYY-MM-DD بناءً على تاريخ اليوم المزود.',
        input:
          `تاريخ اليوم الميلادي: ${today}.\n` +
          `نص المستخدم: "${text}"\n` +
          `استخرج بيانات التذكير أو الوثيقة كاملة بصيغة JSON.`,
        response_format: {
          type: 'text',
          mime_type: 'application/json',
          schema: {
            type: 'object',
            properties: {
              title: {
                type: 'string',
                description: 'عنوان التذكير أو الوثيقة أو العلاج بالعربية.',
              },
              category: {
                type: 'string',
                description:
                  'واحدة فقط من: identity, vehicle, housing, subscription, health, appointment, education, work, warranty',
              },
              holder: {
                type: 'string',
                description: 'صاحب التذكير مثل: شخصي، العائلة، المركبة، السكن، أو اسم الشخص المذكور.',
              },
              issuer: {
                type: 'string',
                description: 'الجهة أو المستشفى أو المنصة إن ذكرت.',
              },
              documentNumber: {
                type: 'string',
                description: 'الجرعة أو الرقم المرجعي إن ذكر.',
              },
              expiryDate: {
                type: 'string',
                description: 'التاريخ الميلادي بصيغة YYYY-MM-DD.',
              },
              reminderTime: {
                type: 'string',
                description: 'الوقت بصيغة HH:mm إن ذكر (مثل 20:00 للساعة 8 مساءً)، وإلا سلسلة فارغة.',
              },
              estimatedCost: {
                type: 'number',
                description: 'المبلغ أو التكلفة المذكورة (0 إذا لم يذكر مبلغ).',
              },
              recurrence: {
                type: 'string',
                description:
                  'واحدة فقط من: none, daily, weekly, monthly, quarterly, semiannual, yearly, two_years, five_years, ten_years',
              },
              reminderDays: {
                type: 'integer',
                description: 'عدد أيام التذكير المسبق المناسب (0 للمواعيد والأدوية اليومية).',
              },
              notes: {
                type: 'string',
                description: 'تفاصيل مفيدة إضافية من الجملة.',
              },
              checklist: {
                type: 'array',
                items: { type: 'string' },
                description: '1 إلى 3 خطوات عملية مختصرة.',
              },
            },
            required: ['title', 'category', 'expiryDate', 'recurrence'],
          },
        },
      });

      const rawText = (interaction.output_text ?? '').trim();
      if (!rawText) {
        return res.status(502).json({
          error: 'تعذر تحليل الجملة حالياً. حاول صياغتها بشكل أوضح.',
        });
      }

      const parsed = JSON.parse(rawText) as Record<string, unknown>;
      return res.json(normalizeReminderPayload(parsed, today));
    } catch (error) {
      console.error('[parse-reminder] Error:', error);
      const mapped = mapGeminiError(
        error,
        'تعذر تحويل الجملة إلى تذكير منظم حالياً.'
      );
      return res.status(mapped.status).json({ error: mapped.error });
    }
  });

  app.post('/api/patient-summary', async (req, res) => {
    try {
      const body = req.body as {
        firstName?: unknown;
        age?: unknown;
        gender?: unknown;
        plans?: unknown;
        treatments?: unknown;
      };

      const firstName =
        typeof body?.firstName === 'string' && body.firstName.trim()
          ? body.firstName.trim().slice(0, 60)
          : 'المريض';
      const age =
        typeof body?.age === 'number' && Number.isFinite(body.age) && body.age >= 0
          ? Math.round(body.age)
          : undefined;
      const gender = typeof body?.gender === 'string' ? body.gender.trim().slice(0, 20) : '';
      const plans = Array.isArray(body?.plans) ? body.plans.slice(0, 20) : [];
      const treatments = Array.isArray(body?.treatments) ? body.treatments.slice(0, 40) : [];

      if (plans.length === 0 && treatments.length === 0) {
        return res.status(400).json({
          error: 'لا توجد خطط علاجية أو أدوية مسجلة لتلخيصها.',
        });
      }

      const ai = getGeminiClient();
      if (!ai) {
        return res.status(503).json({
          error: 'مفتاح Gemini API غير مهيأ على الخادم. يرجى التحقق من Settings > Secrets.',
        });
      }

      const interaction = await ai.interactions.create({
        model: 'gemini-helium',
        store: false,
        system_instruction:
          'أنت مساعد تنظيمي لعيادة طبية يكتب ملخصات حالة واضحة للطبيب ورسائل متابعة لطيفة للمرضى باللغة العربية الفصحى المبسطة. ركّز على الالتزام بالخطة ومواعيد الانتهاء دون إعطاء تشخيص طبي جديد.',
        input: JSON.stringify({
          firstName,
          age,
          gender,
          plans,
          treatments,
        }),
        response_format: {
          type: 'text',
          mime_type: 'application/json',
          schema: {
            type: 'object',
            properties: {
              clinicalSummary: {
                type: 'string',
                description: 'ملخص الحالة العلاجية للطبيب في 2 إلى 3 جمل واضحة ومختصرة.',
              },
              nextAction: {
                type: 'string',
                description: 'أهم إجراء مقترح للعيادة الآن في جملة واحدة مباشرة.',
              },
              patientWhatsAppMessage: {
                type: 'string',
                description: 'رسالة متابعة لطيفة وجاهزة للإرسال عبر واتساب موجّهة للمريض باسمه الأول.',
              },
            },
            required: ['clinicalSummary', 'nextAction', 'patientWhatsAppMessage'],
          },
        },
      });

      const rawText = (interaction.output_text ?? '').trim();
      if (!rawText) {
        return res.status(502).json({
          error: 'لم يرد المساعد الذكي بملخص صالح. أعد المحاولة.',
        });
      }

      const parsed = JSON.parse(rawText) as Record<string, unknown>;
      return res.json({
        clinicalSummary:
          typeof parsed.clinicalSummary === 'string' ? parsed.clinicalSummary.trim() : '',
        nextAction:
          typeof parsed.nextAction === 'string' ? parsed.nextAction.trim() : '',
        patientWhatsAppMessage:
          typeof parsed.patientWhatsAppMessage === 'string'
            ? parsed.patientWhatsAppMessage.trim()
            : '',
      });
    } catch (error) {
      console.error('[patient-summary] Error:', error);
      const mapped = mapGeminiError(
        error,
        'تعذر تلخيص ملف المريض عبر الذكاء الاصطناعي حالياً.'
      );
      return res.status(mapped.status).json({ error: mapped.error });
    }
  });

  app.post('/api/daily-brief', async (req, res) => {
    try {
      const body = req.body as {
        userName?: unknown;
        todayIso?: unknown;
        docsDue?: unknown;
        pendingTasks?: unknown;
        clinicAlerts?: unknown;
        pharmacyAlerts?: unknown;
        merchantAlerts?: unknown;
      };

      const userName =
        typeof body?.userName === 'string' && body.userName.trim()
          ? body.userName.trim().slice(0, 60)
          : 'المستخدم';
      const todayIso =
        typeof body?.todayIso === 'string' && /^\d{4}-\d{2}-\d{2}$/.test(body.todayIso)
          ? body.todayIso
          : new Date().toISOString().slice(0, 10);

      const docsDue = Array.isArray(body?.docsDue) ? body.docsDue.slice(0, 12) : [];
      const pendingTasks = Array.isArray(body?.pendingTasks)
        ? body.pendingTasks.slice(0, 12)
        : [];
      const clinicAlerts = Array.isArray(body?.clinicAlerts)
        ? body.clinicAlerts.slice(0, 12)
        : [];
      const pharmacyAlerts = Array.isArray(body?.pharmacyAlerts)
        ? body.pharmacyAlerts.slice(0, 12)
        : [];
      const merchantAlerts = Array.isArray(body?.merchantAlerts)
        ? body.merchantAlerts.slice(0, 12)
        : [];

      if (
        docsDue.length === 0 &&
        pendingTasks.length === 0 &&
        clinicAlerts.length === 0 &&
        pharmacyAlerts.length === 0 &&
        merchantAlerts.length === 0
      ) {
        return res.status(400).json({
          error: 'لا توجد عناصر عاجلة أو مهام لترتيبها اليوم.',
        });
      }

      const ai = getGeminiClient();
      if (!ai) {
        return res.status(503).json({
          error: 'مفتاح Gemini API غير مهيأ على الخادم. يرجى التحقق من Settings > Secrets.',
        });
      }

      const interaction = await ai.interactions.create({
        model: 'gemini-helium',
        store: false,
        system_instruction:
          'أنت مساعد تنظيم شخصي ذكي لتطبيق «مُنظّم». تُرتّب أولويات اليوم للمستخدم بذكاء وبأسلوب عربي عملي مشجّع ومختصر اعتماداً فقط على المعطيات المرسلة.',
        input: JSON.stringify({
          userName,
          todayIso,
          docsDue,
          pendingTasks,
          clinicAlerts,
          pharmacyAlerts,
          merchantAlerts,
        }),
        response_format: {
          type: 'text',
          mime_type: 'application/json',
          schema: {
            type: 'object',
            properties: {
              headline: {
                type: 'string',
                description: 'جملة افتتاحية صباحية مختصرة تلخّص وضع اليوم.',
              },
              topPriorities: {
                type: 'array',
                items: {
                  type: 'object',
                  properties: {
                    workspace: {
                      type: 'string',
                      description: 'اسم المساحة مثل: وثائقي، العيادة، الصيدلي، التاجر، إدارة الوقت.',
                    },
                    title: {
                      type: 'string',
                      description: 'الإجراء المطلوب باختصار واضح.',
                    },
                    reason: {
                      type: 'string',
                      description: 'لماذا هذا البند أولوية الآن.',
                    },
                  },
                  required: ['workspace', 'title', 'reason'],
                },
                description: 'أهم 3 إلى 5 أولويات مرتبة من الأكثر إلحاحاً.',
              },
              focusTip: {
                type: 'string',
                description: 'نصيحة عملية واحدة سريعة لإنجاز اليوم بكفاءة.',
              },
            },
            required: ['headline', 'topPriorities', 'focusTip'],
          },
        },
      });

      const rawText = (interaction.output_text ?? '').trim();
      if (!rawText) {
        return res.status(502).json({
          error: 'تعذر توليد ملخص الأولويات حالياً. أعد المحاولة.',
        });
      }

      const parsed = JSON.parse(rawText) as Record<string, unknown>;
      const rawPriorities = Array.isArray(parsed.topPriorities)
        ? parsed.topPriorities
        : [];
      const topPriorities = rawPriorities
        .filter((item): item is Record<string, unknown> => Boolean(item && typeof item === 'object'))
        .slice(0, 5)
        .map((item) => ({
          workspace: typeof item.workspace === 'string' ? item.workspace.trim() : '',
          title: typeof item.title === 'string' ? item.title.trim() : '',
          reason: typeof item.reason === 'string' ? item.reason.trim() : '',
        }))
        .filter((item) => item.title.length > 0);

      return res.json({
        headline: typeof parsed.headline === 'string' ? parsed.headline.trim() : '',
        topPriorities,
        focusTip: typeof parsed.focusTip === 'string' ? parsed.focusTip.trim() : '',
      });
    } catch (error) {
      console.error('[daily-brief] Error:', error);
      const mapped = mapGeminiError(
        error,
        'تعذر ترتيب أولويات اليوم بالذكاء الاصطناعي حالياً.'
      );
      return res.status(mapped.status).json({ error: mapped.error });
    }
  });

  app.post('/api/drug-interactions', async (req, res) => {
    try {
      const body = req.body as {
        medications?: unknown;
        patientContext?: unknown;
      };

      const rawMeds = Array.isArray(body?.medications) ? body.medications.slice(0, 20) : [];
      const medications = rawMeds
        .filter((m): m is Record<string, unknown> => Boolean(m && typeof m === 'object'))
        .map((m) => ({
          name: typeof m.name === 'string' ? m.name.trim().slice(0, 120) : '',
          dosage: typeof m.dosage === 'string' ? m.dosage.trim().slice(0, 120) : '',
        }))
        .filter((m) => m.name.length > 0);

      if (medications.length < 2) {
        return res.status(400).json({
          error: 'يرجى تحديد دواءين على الأقل لفحص التداخلات الدوائية.',
        });
      }

      const patientContext =
        typeof body?.patientContext === 'string'
          ? body.patientContext.trim().slice(0, 300)
          : '';

      const ai = getGeminiClient();
      if (!ai) {
        return res.status(503).json({
          error: 'مفتاح Gemini API غير مهيأ على الخادم. يرجى التحقق من Settings > Secrets.',
        });
      }

      const interaction = await ai.interactions.create({
        model: 'gemini-helium',
        store: false,
        system_instruction:
          'أنت مساعد صيدلاني استرشادي يدعم الطبيب والصيدلي. افحص قائمة الأدوية المرسلة وحدد أي تداخلات دوائية محتملة (Drug-Drug Interactions) أو تكرار في المادة الفعالة أو توقيت الجرعات مع الطعام باللغة العربية الواضحة، مع التذكير بأن القرار السريري النهائي يعود للطبيب/الصيدلي.',
        input: JSON.stringify({
          medications,
          patientContext,
        }),
        response_format: {
          type: 'text',
          mime_type: 'application/json',
          schema: {
            type: 'object',
            properties: {
              riskLevel: {
                type: 'string',
                description: 'واحدة فقط من: none, low, moderate, high',
              },
              summary: {
                type: 'string',
                description: 'ملخص صيدلاني واضح في جملتين عن درجة الأمان والتداخلات.',
              },
              alerts: {
                type: 'array',
                items: {
                  type: 'object',
                  properties: {
                    pair: {
                      type: 'string',
                      description: 'اسم الدواءين المتداخلين أو الدواء ذو الملاحظة.',
                    },
                    severity: {
                      type: 'string',
                      description: 'درجة الأهمية بالعربية مثل: مرتفعة، متوسطة، خفيفة، إرشاد عام.',
                    },
                    advice: {
                      type: 'string',
                      description: 'شرح التداخل والإجراء العملي مثل الفصل الزمني أو المراقبة.',
                    },
                  },
                  required: ['pair', 'severity', 'advice'],
                },
              },
              recommendation: {
                type: 'string',
                description: 'توصية عملية موجزة للطبيب أو الصيدلي والمريض.',
              },
            },
            required: ['riskLevel', 'summary', 'alerts', 'recommendation'],
          },
        },
      });

      const rawText = (interaction.output_text ?? '').trim();
      if (!rawText) {
        return res.status(502).json({
          error: 'تعذر إتمام فحص التداخلات حالياً. أعد المحاولة.',
        });
      }

      const parsed = JSON.parse(rawText) as Record<string, unknown>;
      const validRisk = new Set(['none', 'low', 'moderate', 'high']);
      const riskLevel =
        typeof parsed.riskLevel === 'string' && validRisk.has(parsed.riskLevel)
          ? parsed.riskLevel
          : 'low';

      const alerts = Array.isArray(parsed.alerts)
        ? parsed.alerts
            .filter((a): a is Record<string, unknown> => Boolean(a && typeof a === 'object'))
            .slice(0, 10)
            .map((a) => ({
              pair: typeof a.pair === 'string' ? a.pair.trim() : '',
              severity: typeof a.severity === 'string' ? a.severity.trim() : '',
              advice: typeof a.advice === 'string' ? a.advice.trim() : '',
            }))
            .filter((a) => a.pair.length > 0 || a.advice.length > 0)
        : [];

      return res.json({
        riskLevel,
        summary: typeof parsed.summary === 'string' ? parsed.summary.trim() : '',
        alerts,
        recommendation:
          typeof parsed.recommendation === 'string' ? parsed.recommendation.trim() : '',
      });
    } catch (error) {
      console.error('[drug-interactions] Error:', error);
      const mapped = mapGeminiError(
        error,
        'تعذر فحص التداخلات الدوائية بالذكاء الاصطناعي حالياً.'
      );
      return res.status(mapped.status).json({ error: mapped.error });
    }
  });

  if (process.env.NODE_ENV !== 'production') {
    app.get(['/dev-sw.js', '/sw.js'], (_req, res) => {
      res.setHeader('Content-Type', 'application/javascript; charset=utf-8');
      res.setHeader('Cache-Control', 'no-store, no-cache, must-revalidate');
      res.send(`
self.addEventListener('install', () => self.skipWaiting());
self.addEventListener('activate', (event) => {
  event.waitUntil(
    caches.keys()
      .then((keys) => Promise.all(keys.map((k) => caches.delete(k))))
      .then(() => self.registration.unregister())
      .then(() => self.clients.matchAll({ type: 'window' }))
      .then((clients) => {
        for (const client of clients) {
          if ('navigate' in client) {
            client.navigate(client.url);
          }
        }
      })
  );
});
      `.trim());
    });

    const { createServer: createViteServer } = await import('vite');
    const vite = await createViteServer({
      server: { middlewareMode: true },
      appType: 'spa',
    });
    app.use(vite.middlewares);
  } else {
    const distDir = path.resolve(import.meta.dirname, 'dist');
    app.use(express.static(distDir));
    app.get('*', (_req, res) => {
      const indexFile = path.join(distDir, 'index.html');
      if (fs.existsSync(indexFile)) {
        res.sendFile(indexFile);
      } else {
        res.status(404).send('Build output not found.');
      }
    });
  }

  app.listen(PORT, '0.0.0.0', () => {
    console.log(`Wathaiqi server running at http://0.0.0.0:${PORT}`);
  });
}

void startServer();
