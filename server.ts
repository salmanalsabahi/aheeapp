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
  'work',
  'warranty',
]);

const VALID_RECURRENCES = new Set([
  'none',
  'monthly',
  'quarterly',
  'semiannual',
  'yearly',
  'two_years',
  'five_years',
  'ten_years',
]);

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
                `حلّل صورة هذه الوثيقة أو الفاتورة أو الاشتراك واستخرج بياناتها بدقة لتسجيلها في تطبيق متابعة انتهاء الوثائق "وثائقي". ` +
                `تاريخ اليوم الميلادي هو ${today}. ` +
                `إذا كان التاريخ بالهجري حوّله إلى التاريخ الميلادي المقابل بصيغة YYYY-MM-DD. ` +
                `اكتب العنوان والجهة والملاحظات وقائمة المتطلبات باللغة العربية الواضحة.`,
            },
          ],
        },
        config: {
          systemInstruction:
            'أنت مساعد دقيق لقراءة الوثائق الرسمية والفواتير والاشتراكات العربية والإنجليزية. استخرج فقط البيانات الظاهرة أو المستنتجة بوضوح من الصورة دون اختلاق أرقام غير موجودة.',
          responseMimeType: 'application/json',
          responseSchema: {
            type: Type.OBJECT,
            properties: {
              title: {
                type: Type.STRING,
                description: 'اسم الوثيقة أو الالتزام بالعربية مثل: تأمين السيارة، جواز السفر، عقد إيجار.',
              },
              category: {
                type: Type.STRING,
                description: 'واحدة فقط من: identity, vehicle, housing, subscription, work, warranty',
              },
              holder: {
                type: Type.STRING,
                description: 'صاحب الوثيقة أو الجهة التابعة مثل: شخصي، العائلة، المركبة، السكن، العمل، أو اسم الشخص.',
              },
              issuer: {
                type: Type.STRING,
                description: 'الجهة المصدرة أو الشركة إن وجدت.',
              },
              documentNumber: {
                type: Type.STRING,
                description: 'رقم الوثيقة أو الفاتورة أو المرجع إن ظهر في الصورة.',
              },
              expiryDate: {
                type: Type.STRING,
                description: 'تاريخ الانتهاء أو الاستحقاق الميلادي بصيغة YYYY-MM-DD إن وجد، وإلا سلسلة فارغة.',
              },
              estimatedCost: {
                type: Type.NUMBER,
                description: 'التكلفة أو المبلغ الظاهر كرقم (0 إذا لم يظهر مبلغ).',
              },
              recurrence: {
                type: Type.STRING,
                description: 'واحدة فقط من: none, monthly, quarterly, semiannual, yearly, two_years, five_years, ten_years',
              },
              reminderDays: {
                type: Type.INTEGER,
                description: 'عدد أيام التذكير المقترح قبل الانتهاء (مثلا 180 للجواز، 30 للتأمين، 7 للاشتراك).',
              },
              notes: {
                type: Type.STRING,
                description: 'ملخص مفيد قصير إن وجدت تفاصيل إضافية مهمة.',
              },
              checklist: {
                type: Type.ARRAY,
                items: { type: Type.STRING },
                description: '2 إلى 3 خطوات عملية مقترحة للتجديد بالعربية.',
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
          : '';
      const estimatedCost =
        typeof parsed.estimatedCost === 'number' && Number.isFinite(parsed.estimatedCost) && parsed.estimatedCost >= 0
          ? Math.round(parsed.estimatedCost)
          : 0;
      const reminderDays =
        typeof parsed.reminderDays === 'number' && Number.isFinite(parsed.reminderDays)
          ? Math.min(365, Math.max(1, Math.round(parsed.reminderDays)))
          : 30;
      const checklist = Array.isArray(parsed.checklist)
        ? parsed.checklist
            .filter((item): item is string => typeof item === 'string' && item.trim().length > 0)
            .slice(0, 6)
            .map((item) => item.trim())
        : [];

      return res.json({
        title: typeof parsed.title === 'string' ? parsed.title.trim() : '',
        category,
        holder: typeof parsed.holder === 'string' && parsed.holder.trim() ? parsed.holder.trim() : 'شخصي',
        issuer: typeof parsed.issuer === 'string' ? parsed.issuer.trim() : '',
        documentNumber: typeof parsed.documentNumber === 'string' ? parsed.documentNumber.trim() : '',
        expiryDate,
        estimatedCost,
        recurrence,
        reminderDays,
        notes: typeof parsed.notes === 'string' ? parsed.notes.trim() : '',
        checklist,
      });
    } catch (error) {
      console.error('[scan-document] Error:', error);
      const message = error instanceof Error ? error.message : 'حدث خطأ غير متوقع أثناء تحليل الصورة.';
      const status =
        message.includes('429') || message.includes('RESOURCE_EXHAUSTED')
          ? 429
          : message.includes('403') || message.includes('API_KEY')
            ? 403
            : 500;
      return res.status(status).json({
        error:
          status === 429
            ? 'تم تجاوز حد الطلبات المؤقت. يرجى المحاولة بعد قليل.'
            : status === 403
              ? 'تعذر التحقق من مفتاح API في إعدادات المشروع.'
              : 'تعذر قراءة الوثيقة من الصورة. تأكد من وضوح الصورة وأعد المحاولة.',
      });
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
