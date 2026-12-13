import React, { useEffect, useRef, useState } from 'react';
import { ShieldCheck, Ticket, Sparkles, Tv, CheckCircle2, MapPin, ChevronDown, HelpCircle } from 'lucide-react';

interface ShineBorderProps extends React.HTMLAttributes<HTMLDivElement> {
  borderWidth?: number;
  duration?: number;
  shineColor?: string | string[];
}

/**
 * Animated radial-mask composite border highlight adapted from Magic UI ShineBorder.
 */
export function ShineBorder({
  borderWidth = 1.25,
  duration = 12,
  shineColor = ['#10b981', '#14b8a6', '#38bdf8'],
  className = '',
  style,
  ...props
}: ShineBorderProps) {
  const colorStops = Array.isArray(shineColor) ? shineColor.join(',') : shineColor;

  return (
    <div
      aria-hidden="true"
      style={
        {
          '--border-width': `${borderWidth}px`,
          '--duration': `${duration}s`,
          backgroundImage: `radial-gradient(transparent, transparent, ${colorStops}, transparent, transparent)`,
          backgroundSize: '300% 300%',
          mask: 'linear-gradient(#fff 0 0) content-box, linear-gradient(#fff 0 0)',
          WebkitMask: 'linear-gradient(#fff 0 0) content-box, linear-gradient(#fff 0 0)',
          WebkitMaskComposite: 'xor',
          maskComposite: 'exclude',
          padding: 'var(--border-width)',
          ...style,
        } as React.CSSProperties
      }
      className={`motion-safe:animate-shine pointer-events-none absolute inset-0 w-full h-full rounded-[inherit] will-change-[background-position] ${className}`}
      {...props}
    />
  );
}

interface NumberTickerProps {
  value: number;
  suffix?: string;
  prefix?: string;
  durationMs?: number;
  className?: string;
}

/**
 * Smooth viewport-triggered counter adapted from Magic UI NumberTicker with tabular numerals.
 */
export function NumberTicker({
  value,
  suffix = '',
  prefix = '',
  durationMs = 950,
  className = '',
}: NumberTickerProps) {
  const ref = useRef<HTMLSpanElement>(null);
  const [display, setDisplay] = useState<number>(value);
  const hasAnimated = useRef(false);

  useEffect(() => {
    const el = ref.current;
    if (!el || hasAnimated.current) {
      setDisplay(value);
      return;
    }

    const reducedMotion =
      typeof window !== 'undefined' &&
      window.matchMedia?.('(prefers-reduced-motion: reduce)').matches;

    if (reducedMotion || typeof IntersectionObserver === 'undefined') {
      hasAnimated.current = true;
      setDisplay(value);
      return;
    }

    let rafId = 0;
    const observer = new IntersectionObserver(
      (entries) => {
        if (!entries.some((entry) => entry.isIntersecting) || hasAnimated.current) return;
        hasAnimated.current = true;
        observer.disconnect();

        const start = performance.now();
        const step = (now: number) => {
          const t = Math.min(1, (now - start) / durationMs);
          const eased = 1 - Math.pow(1 - t, 3);
          setDisplay(Math.round(eased * value));
          if (t < 1) {
            rafId = requestAnimationFrame(step);
          } else {
            setDisplay(value);
          }
        };
        rafId = requestAnimationFrame(step);
      },
      { threshold: 0.2 }
    );

    observer.observe(el);
    return () => {
      observer.disconnect();
      if (rafId) cancelAnimationFrame(rafId);
    };
  }, [value, durationMs]);

  return (
    <span ref={ref} className={`tabular-nums ${className}`}>
      {prefix}
      {new Intl.NumberFormat('en-US').format(display)}
      {suffix}
    </span>
  );
}

/**
 * Clinical ECG heartbeat backdrop inspired by MotionSites Corvana AI.
 */
export function HeartbeatField({ className = '' }: { className?: string }) {
  const path =
    'M 0 64 L 180 64 L 205 64 L 220 55 L 234 64 L 250 74 L 266 16 L 284 102 L 300 64 L 320 53 L 340 64 L 620 64 L 644 64 L 658 55 L 672 64 L 688 74 L 704 16 L 722 102 L 738 64 L 758 53 L 778 64 L 1200 64';

  return (
    <div
      aria-hidden="true"
      className={`pointer-events-none absolute inset-x-0 top-1/2 -translate-y-1/2 overflow-hidden opacity-45 dark:opacity-35 select-none ${className}`}
    >
      <svg
        viewBox="0 0 1200 128"
        preserveAspectRatio="none"
        className="w-full h-24 sm:h-28"
        fill="none"
      >
        <defs>
          <linearGradient id="dik-ecg-fade" x1="0" y1="0" x2="1" y2="0">
            <stop offset="0%" stopColor="#10b981" stopOpacity="0" />
            <stop offset="18%" stopColor="#10b981" stopOpacity="0.35" />
            <stop offset="50%" stopColor="#0d9488" stopOpacity="0.65" />
            <stop offset="82%" stopColor="#10b981" stopOpacity="0.35" />
            <stop offset="100%" stopColor="#10b981" stopOpacity="0" />
          </linearGradient>
        </defs>
        <path
          d={path}
          stroke="url(#dik-ecg-fade)"
          strokeWidth="2"
          strokeLinecap="round"
          strokeLinejoin="round"
        />
        <path
          d={path}
          stroke="#10b981"
          strokeWidth="2.5"
          strokeLinecap="round"
          strokeLinejoin="round"
          className="animate-ecg-sweep"
        />
      </svg>
    </div>
  );
}

interface ClinicalTrustBentoProps {
  doctorCount: number;
  onExploreDoctors: () => void;
  onTrackSlip: () => void;
}

const TRUST_WAVE_HEIGHTS = [38, 52, 68, 84, 96, 100, 92, 78, 60, 44];

/**
 * 4-card glassmorphic bento trust strip combining Magic UI Bento/Ticker, Velora blocks,
 * and MotionSites Corvana AI patient trust meters.
 */
export function ClinicalTrustBento({
  doctorCount,
  onExploreDoctors,
  onTrackSlip,
}: ClinicalTrustBentoProps) {
  const safeCount = Math.max(doctorCount, 5);

  return (
    <section
      aria-label="Platform highlights"
      className="my-5 sm:my-7 grid grid-cols-1 sm:grid-cols-2 lg:grid-cols-4 gap-3 sm:gap-4"
    >
      {/* Card 1: PMDC Verified Network */}
      <button
        type="button"
        onClick={onExploreDoctors}
        className="group relative text-left rounded-2xl bg-white dark:bg-[#0f172a] border border-slate-200/90 dark:border-slate-800 p-4 sm:p-5 reflective-surface pod-float-lift cursor-pointer overflow-hidden"
      >
        <ShineBorder borderWidth={1} duration={15} shineColor={['#10b981', '#0d9488']} className="opacity-45" />
        <div className="flex items-center justify-between gap-2 mb-2.5">
          <span className="w-9 h-9 rounded-xl bg-emerald-50 dark:bg-emerald-950/70 border border-emerald-200/80 dark:border-emerald-800/60 text-emerald-700 dark:text-emerald-400 flex items-center justify-center">
            <ShieldCheck className="w-[18px] h-[18px]" />
          </span>
          <span className="inline-flex items-center gap-1 px-2 py-0.5 rounded-full text-[10px] font-bold bg-emerald-50 dark:bg-emerald-950/60 text-emerald-700 dark:text-emerald-300 border border-emerald-200/70 dark:border-emerald-800/60">
            <span className="w-1.5 h-1.5 rounded-full bg-emerald-500 animate-pulse" />
            PMDC Checked
          </span>
        </div>
        <div className="text-2xl font-black text-slate-900 dark:text-white tracking-tight" style={{ fontFamily: 'Outfit, sans-serif' }}>
          <NumberTicker value={safeCount} suffix="+" />
        </div>
        <p className="text-xs font-bold text-slate-700 dark:text-slate-200 mt-0.5">
          Verified Specialists Live
        </p>
        <p className="text-[11px] text-slate-500 dark:text-slate-400 mt-1">
          DHQ Road, Circular Road &amp; Al-Shifa Clinics
        </p>
      </button>

      {/* Card 2: Patient Trust Rating with Corvana-style Bar Wave */}
      <div className="relative rounded-2xl bg-white dark:bg-[#0f172a] border border-slate-200/90 dark:border-slate-800 p-4 sm:p-5 reflective-surface overflow-hidden">
        <div className="flex items-center justify-between gap-2 mb-2">
          <span className="text-[11px] font-bold uppercase tracking-wider text-slate-500 dark:text-slate-400">
            Patient Trust
          </span>
          <span className="inline-flex items-center gap-1 text-[10px] font-bold text-teal-700 dark:text-teal-300 bg-teal-50 dark:bg-teal-950/60 border border-teal-200/70 dark:border-teal-800/60 px-2 py-0.5 rounded-full">
            <Sparkles className="w-3 h-3 text-teal-600 dark:text-teal-400" />
            Verified Visits
          </span>
        </div>
        <div className="flex items-end justify-between gap-3">
          <div>
            <div className="text-2xl font-black text-slate-900 dark:text-white tracking-tight" style={{ fontFamily: 'Outfit, sans-serif' }}>
              <NumberTicker value={98} suffix="%" />
            </div>
            <p className="text-xs font-bold text-emerald-700 dark:text-emerald-400 mt-0.5">
              On-time clinic check-ins
            </p>
          </div>
          <div aria-hidden="true" className="flex items-end gap-1 h-9 pb-0.5">
            {TRUST_WAVE_HEIGHTS.map((pct, idx) => (
              <span
                key={idx}
                className="w-1.5 rounded-full bg-gradient-to-t from-emerald-600 to-teal-400 dark:from-emerald-500 dark:to-teal-300 trust-wave-bar"
                style={{
                  height: `${pct}%`,
                  animationDelay: `${idx * 120}ms`,
                }}
              />
            ))}
          </div>
        </div>
      </div>

      {/* Card 3: Zero Advance Booking Fee */}
      <button
        type="button"
        onClick={onExploreDoctors}
        className="group relative text-left rounded-2xl bg-white dark:bg-[#0f172a] border border-slate-200/90 dark:border-slate-800 p-4 sm:p-5 reflective-surface pod-float-lift cursor-pointer overflow-hidden"
      >
        <div className="flex items-center justify-between gap-2 mb-2.5">
          <span className="w-9 h-9 rounded-xl bg-teal-50 dark:bg-teal-950/70 border border-teal-200/80 dark:border-teal-800/60 text-teal-700 dark:text-teal-400 flex items-center justify-center">
            <Ticket className="w-[18px] h-[18px]" />
          </span>
          <span className="inline-flex items-center gap-1 px-2 py-0.5 rounded-full text-[10px] font-bold bg-slate-100 dark:bg-slate-800 text-slate-700 dark:text-slate-300 border border-slate-200 dark:border-slate-700">
            <CheckCircle2 className="w-3 h-3 text-emerald-600 dark:text-emerald-400" />
            Cash at Clinic
          </span>
        </div>
        <div className="text-2xl font-black text-slate-900 dark:text-white tracking-tight" style={{ fontFamily: 'Outfit, sans-serif' }}>
          Rs. <NumberTicker value={0} />
        </div>
        <p className="text-xs font-bold text-slate-700 dark:text-slate-200 mt-0.5">
          Advance Deposit Required
        </p>
        <p className="text-[11px] text-slate-500 dark:text-slate-400 mt-1">
          Reserve slot free online, pay fee at desk
        </p>
      </button>

      {/* Card 4: Live Waiting Room TV & WhatsApp Queue */}
      <button
        type="button"
        onClick={onTrackSlip}
        className="group relative text-left rounded-2xl bg-gradient-to-br from-emerald-700 via-teal-700 to-emerald-900 text-white border border-emerald-500/40 p-4 sm:p-5 shadow-lg pod-float-lift cursor-pointer overflow-hidden"
      >
        <ShineBorder borderWidth={1.25} duration={10} shineColor={['#6ee7b7', '#ffffff', '#2dd4bf']} />
        <div className="flex items-center justify-between gap-2 mb-2.5 relative z-10">
          <span className="w-9 h-9 rounded-xl bg-white/15 border border-white/25 text-white flex items-center justify-center backdrop-blur-xs">
            <Tv className="w-[18px] h-[18px]" />
          </span>
          <span className="inline-flex items-center gap-1.5 px-2.5 py-0.5 rounded-full text-[10px] font-extrabold bg-white/15 border border-white/25 text-emerald-100">
            <span className="w-1.5 h-1.5 rounded-full bg-emerald-300 animate-ping" />
            Live Sync
          </span>
        </div>
        <div className="text-lg sm:text-xl font-black tracking-tight relative z-10" style={{ fontFamily: 'Outfit, sans-serif' }}>
          Track Queue Slip
        </div>
        <p className="text-xs font-semibold text-emerald-100/95 mt-0.5 relative z-10">
          Synced with clinic waiting hall TV
        </p>
        <p className="text-[11px] text-emerald-200/90 mt-1 relative z-10 group-hover:underline">
          Check your live number &rarr;
        </p>
      </button>
    </section>
  );
}

const CLINIC_CORRIDORS = [
  'DHQ Hospital Road',
  'Al-Shifa (Ali) Hospital',
  'RK Surgical & Aesthetic Clinic',
  'Gillani Medical Center',
  'Jinnah 2 Medical Complex',
  'Circular Road Specialists',
  'University Road Clinics',
  'Cantt Dera Ismail Khan',
];

/**
 * Infinite clinic corridor marquee adapted from Magic UI Marquee.
 * Pauses on hover and collapses cleanly when reduced motion is enabled.
 */
export function ClinicLandmarksMarquee({
  onSelectCorridor,
}: {
  onSelectCorridor?: (corridor: string) => void;
}) {
  return (
    <div
      aria-label="Covered clinics and hospital corridors in Dera Ismail Khan"
      className="border-y border-slate-200/80 dark:border-slate-800/80 bg-white/80 dark:bg-[#09111c]/90 backdrop-blur-sm py-3 overflow-hidden"
    >
      <div className="max-w-7xl mx-auto px-4 sm:px-6 flex items-center gap-4">
        <span className="hidden md:inline-flex items-center gap-1.5 text-[11px] font-bold uppercase tracking-wider text-slate-500 dark:text-slate-400 shrink-0">
          <MapPin className="w-3.5 h-3.5 text-emerald-600 dark:text-emerald-400" />
          Active Clinic Hubs
        </span>
        <div
          className="group relative flex-1 overflow-hidden"
          style={{
            maskImage: 'linear-gradient(to right, transparent, black 6%, black 94%, transparent)',
            WebkitMaskImage: 'linear-gradient(to right, transparent, black 6%, black 94%, transparent)',
          }}
        >
          <div className="flex w-max gap-3 animate-dik-marquee">
            {[...CLINIC_CORRIDORS, ...CLINIC_CORRIDORS].map((place, idx) => (
              <button
                key={`${place}-${idx}`}
                type="button"
                onClick={() => onSelectCorridor?.(place)}
                className="inline-flex items-center gap-1.5 px-3 py-1 rounded-full bg-slate-50 dark:bg-slate-800/80 border border-slate-200/80 dark:border-slate-700/80 text-xs font-semibold text-slate-700 dark:text-slate-200 hover:border-emerald-400 dark:hover:border-emerald-500 hover:text-emerald-800 dark:hover:text-emerald-300 transition-colors whitespace-nowrap cursor-pointer"
              >
                <span className="w-1.5 h-1.5 rounded-full bg-emerald-500 shrink-0" />
                <span>{place}</span>
              </button>
            ))}
          </div>
        </div>
      </div>
    </div>
  );
}

const PATIENT_FAQS = [
  {
    question: 'Is booking an appointment on D.I. Khan Care really free?',
    answer:
      'Yes. Reserving your online queue token has zero advance charge or hidden platform fee. You pay the doctor’s listed consultation fee directly in cash at the clinic reception desk when you arrive.',
  },
  {
    question: 'How does the live queue number & WhatsApp slip work?',
    answer:
      'As soon as you pick a slot and confirm your phone number, you receive a digital slip with your queue number and clinic Google Maps directions. The queue updates in real time alongside the clinic waiting room TV so you only arrive near your turn.',
  },
  {
    question: 'Can I book an appointment for my parents or children?',
    answer:
      'Yes. Simply enter the patient’s full name and an active WhatsApp/mobile number during booking so their slip and live turn alerts reach your family phone.',
  },
  {
    question: 'Are all listed specialists PMDC-verified?',
    answer:
      'Every specialist on D.I. Khan Care goes through PMDC credential, clinic location, and OPD timing verification before their public booking profile goes live.',
  },
];

/**
 * Clean single-open patient FAQ accordion adapted from Velora UI FAQ Accordion.
 */
export function PatientFaqSection({
  onJoinDoctor,
  onFindDoctors,
}: {
  onJoinDoctor?: () => void;
  onFindDoctors?: () => void;
}) {
  const [openIndex, setOpenIndex] = useState<number | null>(0);

  return (
    <section
      id="home-faq"
      aria-label="Frequently asked questions"
      className="my-10 sm:my-14 max-w-4xl mx-auto px-4 sm:px-6"
    >
      <div className="text-center mb-6 sm:mb-8">
        <span className="inline-flex items-center gap-1.5 px-3 py-1 rounded-full bg-emerald-50 dark:bg-emerald-950/70 border border-emerald-200/80 dark:border-emerald-800/60 text-xs font-bold text-emerald-800 dark:text-emerald-300 mb-3">
          <HelpCircle className="w-3.5 h-3.5 text-emerald-600 dark:text-emerald-400" />
          Patient Questions
        </span>
        <h2
          className="text-2xl sm:text-3xl font-black text-slate-900 dark:text-white tracking-tight"
          style={{ fontFamily: 'Outfit, sans-serif' }}
        >
          Everything to know before your clinic visit
        </h2>
        <p className="text-xs sm:text-sm text-slate-600 dark:text-slate-400 mt-1.5 max-w-xl mx-auto">
          Clear answers about online tokens, cash consultation fees, and live clinic tracking in Dera Ismail Khan.
        </p>
      </div>

      <div className="rounded-3xl border border-slate-200/90 dark:border-slate-800 bg-white dark:bg-[#0f172a] divide-y divide-slate-100 dark:divide-slate-800/80 reflective-surface overflow-hidden">
        {PATIENT_FAQS.map((item, idx) => {
          const isOpen = openIndex === idx;
          return (
            <div key={item.question}>
              <button
                type="button"
                aria-expanded={isOpen}
                onClick={() => setOpenIndex(isOpen ? null : idx)}
                className="w-full px-5 sm:px-7 py-4 sm:py-5 text-left flex items-center justify-between gap-4 hover:bg-slate-50/70 dark:hover:bg-slate-800/40 transition-colors cursor-pointer"
              >
                <span className="text-sm sm:text-[15px] font-bold text-slate-900 dark:text-white leading-snug">
                  {item.question}
                </span>
                <ChevronDown
                  className={`w-4 h-4 text-slate-500 dark:text-slate-400 shrink-0 transition-transform duration-200 ${
                    isOpen ? 'rotate-180 text-emerald-600 dark:text-emerald-400' : ''
                  }`}
                />
              </button>
              {isOpen && (
                <div className="px-5 sm:px-7 pb-5 text-xs sm:text-sm text-slate-600 dark:text-slate-300 leading-relaxed">
                  {item.answer}
                </div>
              )}
            </div>
          );
        })}
      </div>

      <div className="mt-5 flex flex-wrap items-center justify-center gap-3">
        {onFindDoctors && (
          <button
            type="button"
            onClick={onFindDoctors}
            className="px-5 py-2.5 rounded-xl bg-emerald-600 hover:bg-emerald-500 text-white text-xs sm:text-sm font-bold shadow-sm active:scale-[0.96] transition-[background-color,transform] cursor-pointer"
          >
            Browse Verified Doctors &rarr;
          </button>
        )}
        {onJoinDoctor && (
          <button
            type="button"
            onClick={onJoinDoctor}
            className="px-5 py-2.5 rounded-xl bg-white dark:bg-slate-900 border border-slate-200 dark:border-slate-700 hover:border-emerald-400 text-slate-700 dark:text-slate-200 text-xs sm:text-sm font-bold active:scale-[0.96] transition-[border-color,transform] cursor-pointer"
          >
            Are you a Doctor? Partner with us
          </button>
        )}
      </div>
    </section>
  );
}
