import React, { useEffect, useMemo, useState } from 'react';
import {
  CheckSquare,
  Pause,
  Play,
  Plus,
  RotateCcw,
  Square,
  Timer,
  Trash2,
} from 'lucide-react';

type Priority = 'high' | 'medium' | 'normal';

interface TimeTask {
  id: string;
  title: string;
  time: string;
  duration: number;
  priority: Priority;
  category: string;
  done: boolean;
}

const STORAGE_KEY = 'wathaiqi:workspace_time_mgmt_v1';

interface StoredTimeData {
  date: string;
  sessionsToday: number;
  focusedMinutesToday: number;
  tasks: TimeTask[];
}

function getTodayIso(): string {
  return new Date().toISOString().slice(0, 10);
}

function loadTimeData(): StoredTimeData {
  const today = getTodayIso();
  try {
    const raw = localStorage.getItem(STORAGE_KEY);
    if (raw) {
      const parsed = JSON.parse(raw) as StoredTimeData;
      const sameDay = parsed.date === today;
      return {
        date: today,
        sessionsToday: sameDay ? parsed.sessionsToday ?? 0 : 0,
        focusedMinutesToday: sameDay ? parsed.focusedMinutesToday ?? 0 : 0,
        tasks: Array.isArray(parsed.tasks) ? parsed.tasks : [],
      };
    }
  } catch {
    // Ignore read error
  }
  return { date: today, sessionsToday: 0, focusedMinutesToday: 0, tasks: [] };
}

export const TimeManagementWorkspaceView: React.FC<{
  onToast: (msg: string) => void;
}> = ({ onToast }) => {
  const initial = useMemo(() => loadTimeData(), []);
  const [tasks, setTasks] = useState<TimeTask[]>(initial.tasks);
  const [sessionsToday, setSessionsToday] = useState(initial.sessionsToday);
  const [focusedMinutesToday, setFocusedMinutesToday] = useState(
    initial.focusedMinutesToday
  );

  // Focus timer state
  const [presetMinutes, setPresetMinutes] = useState(25);
  const [isBreak, setIsBreak] = useState(false);
  const [secondsLeft, setSecondsLeft] = useState(25 * 60);
  const [running, setRunning] = useState(false);
  const [activeTaskTitle, setActiveTaskTitle] = useState<string | null>(null);

  // Task form
  const [newTitle, setNewTitle] = useState('');
  const [newTime, setNewTime] = useState('09:00');
  const [newDuration, setNewDuration] = useState(25);
  const [newPriority, setNewPriority] = useState<Priority>('medium');
  const [newCategory, setNewCategory] = useState('عمل');
  const [filter, setFilter] = useState<'all' | 'pending' | 'done'>('all');

  useEffect(() => {
    try {
      const payload: StoredTimeData = {
        date: getTodayIso(),
        sessionsToday,
        focusedMinutesToday,
        tasks,
      };
      localStorage.setItem(STORAGE_KEY, JSON.stringify(payload));
    } catch {
      // Ignore storage error
    }
  }, [tasks, sessionsToday, focusedMinutesToday]);

  useEffect(() => {
    if (!running) return;
    const id = window.setInterval(() => {
      setSecondsLeft((prev) => {
        if (prev <= 1) {
          setRunning(false);
          if (!isBreak) {
            setSessionsToday((s) => s + 1);
            setFocusedMinutesToday((m) => m + presetMinutes);
            onToast(`أحسنت! اكتملت جلسة تركيز (${presetMinutes} دقيقة).`);
          } else {
            onToast('انتهت الاستراحة، جاهز لجولة جديدة.');
          }
          return presetMinutes * 60;
        }
        return prev - 1;
      });
    }, 1000);
    return () => window.clearInterval(id);
  }, [running, isBreak, presetMinutes, onToast]);

  const applyPreset = (
    mins: number,
    breakMode = false,
    taskTitle: string | null = null
  ) => {
    setRunning(false);
    setPresetMinutes(mins);
    setIsBreak(breakMode);
    setSecondsLeft(mins * 60);
    setActiveTaskTitle(taskTitle);
  };

  const handleAddTask = (e: React.FormEvent) => {
    e.preventDefault();
    if (!newTitle.trim()) return;
    const item: TimeTask = {
      id: `${Date.now()}`,
      title: newTitle.trim(),
      time: newTime,
      duration: newDuration,
      priority: newPriority,
      category: newCategory,
      done: false,
    };
    setTasks((prev) => [item, ...prev]);
    setNewTitle('');
    onToast('تمت إضافة المهمة لجدول اليوم.');
  };

  const minsStr = String(Math.floor(secondsLeft / 60)).padStart(2, '0');
  const secsStr = String(secondsLeft % 60).padStart(2, '0');
  const progressPct = Math.min(
    100,
    Math.max(0, Math.round((1 - secondsLeft / (presetMinutes * 60)) * 100))
  );

  const filteredTasks = tasks.filter((t) => {
    if (filter === 'pending') return !t.done;
    if (filter === 'done') return t.done;
    return true;
  });

  const doneCount = tasks.filter((t) => t.done).length;

  return (
    <div className="space-y-6">
      <div className="border-b border-[var(--border-subtle)] pb-4">
        <h1 className="text-xl font-bold text-[var(--text-primary)]">
          إدارة الوقت والتركيز
        </h1>
        <p className="text-xs text-[var(--text-muted)]">
          مؤقت تركيز عميق وجدول مهام اليوم مرتبطان مباشرة مع بعضهما
        </p>
      </div>

      {/* Summary metrics */}
      <div className="grid grid-cols-3 gap-3">
        <div className="rounded-xl border border-[var(--border-subtle)] bg-[var(--bg-surface)] p-4">
          <div className="text-xs text-[var(--text-muted)]">جلسات اليوم</div>
          <div className="mt-1 tabular-nums text-2xl font-bold text-indigo-600 dark:text-indigo-400">
            {sessionsToday}
          </div>
        </div>
        <div className="rounded-xl border border-[var(--border-subtle)] bg-[var(--bg-surface)] p-4">
          <div className="text-xs text-[var(--text-muted)]">دقائق التركيز</div>
          <div className="mt-1 tabular-nums text-2xl font-bold text-[var(--text-primary)]">
            {focusedMinutesToday} د
          </div>
        </div>
        <div className="rounded-xl border border-[var(--border-subtle)] bg-[var(--bg-surface)] p-4">
          <div className="text-xs text-[var(--text-muted)]">إنجاز المهام</div>
          <div className="mt-1 tabular-nums text-2xl font-bold text-[var(--status-safe)]">
            {doneCount} / {tasks.length}
          </div>
        </div>
      </div>

      <div className="grid gap-6 lg:grid-cols-12">
        {/* Focus Timer Column */}
        <section className="space-y-4 rounded-2xl border border-[var(--border-subtle)] bg-[var(--bg-surface)] p-5 lg:col-span-5">
          <div className="flex flex-wrap gap-1.5">
            {[
              { label: 'تركيز 25 د', mins: 25, breakMode: false },
              { label: 'عميق 45 د', mins: 45, breakMode: false },
              { label: 'استراحة 5 د', mins: 5, breakMode: true },
              { label: 'طويلة 15 د', mins: 15, breakMode: true },
            ].map((p) => {
              const selected =
                presetMinutes === p.mins && isBreak === p.breakMode;
              return (
                <button
                  key={p.label}
                  type="button"
                  onClick={() => applyPreset(p.mins, p.breakMode)}
                  className={`rounded-lg px-2.5 py-1.5 text-xs font-semibold transition-colors ${
                    selected
                      ? 'bg-indigo-600 text-white'
                      : 'bg-[var(--bg-subtle)] text-[var(--text-secondary)] hover:text-[var(--text-primary)]'
                  }`}
                >
                  {p.label}
                </button>
              );
            })}
          </div>

          {activeTaskTitle && (
            <div className="text-center text-xs font-semibold text-indigo-600 dark:text-indigo-400">
              المهمة النشطة: {activeTaskTitle}
            </div>
          )}

          <div className="py-6 text-center">
            <div className="tabular-nums text-5xl font-bold tracking-tight text-[var(--text-primary)]">
              {minsStr}:{secsStr}
            </div>
            <div className="mt-2 text-xs text-[var(--text-muted)]">
              {isBreak ? 'فترة استراحة' : 'جلسة تركيز'} · التقدم {progressPct}%
            </div>
            <div className="mx-auto mt-4 h-2 w-full max-w-xs overflow-hidden rounded-full bg-[var(--bg-subtle)]">
              <div
                className="h-full bg-indigo-600 transition-all duration-300"
                style={{ width: `${progressPct}%` }}
              />
            </div>
          </div>

          <div className="flex justify-center gap-2">
            <button
              type="button"
              onClick={() => setRunning((r) => !r)}
              className="inline-flex items-center gap-2 rounded-xl bg-indigo-600 px-5 py-2.5 text-xs font-bold text-white hover:bg-indigo-700"
            >
              {running ? (
                <>
                  <Pause className="h-4 w-4" />
                  إيقاف مؤقت
                </>
              ) : (
                <>
                  <Play className="h-4 w-4" />
                  بدء المؤقت
                </>
              )}
            </button>
            <button
              type="button"
              onClick={() => {
                setRunning(false);
                setSecondsLeft(presetMinutes * 60);
              }}
              className="inline-flex items-center gap-1.5 rounded-xl border border-[var(--border-subtle)] px-4 py-2.5 text-xs font-semibold text-[var(--text-secondary)] hover:text-[var(--text-primary)]"
            >
              <RotateCcw className="h-3.5 w-3.5" />
              إعادة
            </button>
          </div>
        </section>

        {/* Daily Tasks Column */}
        <section className="space-y-4 rounded-2xl border border-[var(--border-subtle)] bg-[var(--bg-surface)] p-5 lg:col-span-7">
          <form onSubmit={handleAddTask} className="grid gap-2.5 sm:grid-cols-12">
            <input
              type="text"
              value={newTitle}
              onChange={(e) => setNewTitle(e.target.value)}
              placeholder="أضف مهمة جديدة لليوم..."
              className="rounded-xl border border-[var(--border-subtle)] bg-[var(--bg-canvas)] px-3 py-2 text-xs text-[var(--text-primary)] sm:col-span-5"
            />
            <input
              type="time"
              value={newTime}
              onChange={(e) => setNewTime(e.target.value)}
              className="rounded-xl border border-[var(--border-subtle)] bg-[var(--bg-canvas)] px-2.5 py-2 text-xs text-[var(--text-primary)] sm:col-span-2"
            />
            <select
              value={newDuration}
              onChange={(e) => setNewDuration(Number(e.target.value))}
              className="rounded-xl border border-[var(--border-subtle)] bg-[var(--bg-canvas)] px-2 py-2 text-xs text-[var(--text-primary)] sm:col-span-2"
            >
              <option value={15}>15 د</option>
              <option value={25}>25 د</option>
              <option value={45}>45 د</option>
              <option value={60}>60 د</option>
            </select>
            <select
              value={newPriority}
              onChange={(e) => setNewPriority(e.target.value as Priority)}
              className="rounded-xl border border-[var(--border-subtle)] bg-[var(--bg-canvas)] px-2 py-2 text-xs text-[var(--text-primary)] sm:col-span-2"
            >
              <option value="high">عالية</option>
              <option value="medium">متوسطة</option>
              <option value="normal">عادية</option>
            </select>
            <button
              type="submit"
              aria-label="إضافة مهمة"
              className="inline-flex items-center justify-center rounded-xl bg-indigo-600 px-3 py-2 text-xs font-bold text-white hover:bg-indigo-700 sm:col-span-1"
            >
              <Plus className="h-4 w-4" />
            </button>
          </form>

          <div className="flex items-center justify-between gap-2">
            <div className="flex items-center gap-1 rounded-xl border border-[var(--border-subtle)] bg-[var(--bg-subtle)] p-1">
              {(
                [
                  ['all', 'الكل'],
                  ['pending', 'قيد التنفيذ'],
                  ['done', 'مكتملة'],
                ] as const
              ).map(([id, label]) => (
                <button
                  key={id}
                  type="button"
                  onClick={() => setFilter(id)}
                  className={`rounded-lg px-3 py-1 text-xs font-semibold ${
                    filter === id
                      ? 'bg-[var(--bg-surface)] text-[var(--text-primary)] shadow-sm'
                      : 'text-[var(--text-muted)]'
                  }`}
                >
                  {label}
                </button>
              ))}
            </div>
            <select
              value={newCategory}
              onChange={(e) => setNewCategory(e.target.value)}
              aria-label="تصنيف المهمة الجديدة"
              className="rounded-lg border border-[var(--border-subtle)] bg-[var(--bg-canvas)] px-2.5 py-1 text-xs text-[var(--text-secondary)]"
            >
              <option value="عمل">تصنيف الإضافة: عمل</option>
              <option value="شخصي">تصنيف الإضافة: شخصي</option>
              <option value="دراسة">تصنيف الإضافة: دراسة</option>
              <option value="مراجعة">تصنيف الإضافة: مراجعة</option>
            </select>
          </div>

          {filteredTasks.length === 0 ? (
            <div className="py-10 text-center text-xs text-[var(--text-muted)]">
              <Timer className="mx-auto mb-2 h-8 w-8" />
              لا توجد مهام في هذه القائمة. أضف مهمة بالأعلى أو ابدأ مؤقت التركيز مباشرة.
            </div>
          ) : (
            <div className="divide-y divide-[var(--border-subtle)]">
              {filteredTasks.map((task) => {
                const priorityText =
                  task.priority === 'high'
                    ? 'عالية'
                    : task.priority === 'medium'
                      ? 'متوسطة'
                      : 'عادية';
                return (
                  <div
                    key={task.id}
                    className="flex items-center justify-between gap-3 py-3"
                  >
                    <button
                      type="button"
                      onClick={() =>
                        setTasks((prev) =>
                          prev.map((t) =>
                            t.id === task.id ? { ...t, done: !t.done } : t
                          )
                        )
                      }
                      className="flex min-w-0 flex-1 items-center gap-3 text-right"
                    >
                      {task.done ? (
                        <CheckSquare className="h-4 w-4 shrink-0 text-indigo-600" />
                      ) : (
                        <Square className="h-4 w-4 shrink-0 text-[var(--text-muted)]" />
                      )}
                      <span className="min-w-0">
                        <span
                          className={`block truncate text-xs font-bold ${
                            task.done
                              ? 'line-through text-[var(--text-muted)]'
                              : 'text-[var(--text-primary)]'
                          }`}
                        >
                          {task.title}
                        </span>
                        <span className="block text-[11px] text-[var(--text-muted)]">
                          {task.time} · {task.duration} دقيقة · {task.category} ·
                          أولوية {priorityText}
                        </span>
                      </span>
                    </button>

                    <div className="flex items-center gap-1.5">
                      {!task.done && (
                        <button
                          type="button"
                          onClick={() =>
                            applyPreset(task.duration, false, task.title)
                          }
                          className="rounded-lg border border-[var(--border-subtle)] px-2.5 py-1 text-[11px] font-semibold text-indigo-600 hover:bg-[var(--bg-subtle)] dark:text-indigo-400"
                        >
                          تركيز
                        </button>
                      )}
                      <button
                        type="button"
                        aria-label="حذف المهمة"
                        onClick={() =>
                          setTasks((prev) =>
                            prev.filter((t) => t.id !== task.id)
                          )
                        }
                        className="inline-flex h-7 w-7 items-center justify-center rounded-lg text-[var(--text-muted)] hover:text-[var(--status-danger)]"
                      >
                        <Trash2 className="h-3.5 w-3.5" />
                      </button>
                    </div>
                  </div>
                );
              })}
            </div>
          )}
        </section>
      </div>
    </div>
  );
};
