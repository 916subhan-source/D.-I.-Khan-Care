import React, { useRef, useState, useCallback } from 'react';
import { ShieldCheck, QrCode, CheckCircle2 } from 'lucide-react';
import { ShineBorder } from './MotionEffects';

interface Hero3DPassProps {
  className?: string;
  isStatic?: boolean;
}

export const Hero3DPass: React.FC<Hero3DPassProps> = ({ className = '', isStatic = false }) => {
  const cardRef = useRef<HTMLDivElement>(null);
  const [isHovered, setIsHovered] = useState(false);
  const [glare, setGlare] = useState({ x: 50, y: 50, opacity: 0 });
  const [transformStyle, setTransformStyle] = useState<string>('');

  const defaultRotX = 3;
  const defaultRotY = -7;
  const defaultRotZ = -1;

  const handleMouseMove = useCallback((e: React.MouseEvent<HTMLDivElement>) => {
    if (isStatic || !cardRef.current) return;
    const rect = cardRef.current.getBoundingClientRect();
    const x = e.clientX - rect.left;
    const y = e.clientY - rect.top;

    const normX = (x / rect.width) * 2 - 1;
    const normY = (y / rect.height) * 2 - 1;

    const rotY = normX * 10 - 7;
    const rotX = -normY * 10 + 3;

    setTransformStyle(
      `rotateX(${rotX.toFixed(2)}deg) rotateY(${rotY.toFixed(2)}deg) rotateZ(-0.5deg) scale3d(0.84, 0.84, 0.84)`
    );
    setGlare({
      x: Math.round((x / rect.width) * 100),
      y: Math.round((y / rect.height) * 100),
      opacity: 0.6
    });
  }, [isStatic]);

  const handleMouseEnter = useCallback(() => {
    if (!isStatic) setIsHovered(true);
  }, [isStatic]);

  const handleMouseLeave = useCallback(() => {
    if (!isStatic) {
      setIsHovered(false);
      setGlare(prev => ({ ...prev, opacity: 0 }));
      setTransformStyle('');
    }
  }, [isStatic]);

  // Perforated TearTicket stub divider (adapted from React Bits TearTicket geometry)
  const renderTearDivider = () => (
    <div className="relative my-2 flex items-center" aria-hidden="true">
      <span className="w-2.5 h-2.5 -ml-5 rounded-full bg-emerald-100/90 dark:bg-slate-800 border border-emerald-200/70 dark:border-slate-700 shrink-0" />
      <div className="flex-1 border-t border-dashed border-emerald-300/70 dark:border-slate-700 mx-1.5" />
      <span className="w-2.5 h-2.5 -mr-5 rounded-full bg-emerald-100/90 dark:bg-slate-800 border border-emerald-200/70 dark:border-slate-700 shrink-0" />
    </div>
  );

  if (isStatic) {
    return (
      <div className={`relative w-full max-w-[270px] rounded-2xl p-3.5 select-none border bg-white/95 dark:bg-slate-900/95 text-slate-900 dark:text-white border-emerald-200/80 dark:border-slate-700/80 reflective-surface backdrop-blur-md overflow-hidden ${className}`}>
        <ShineBorder borderWidth={1} duration={12} shineColor={['#10b981', '#14b8a6', '#38bdf8']} className="opacity-65" />
        <div className="flex items-center justify-between pb-2 border-b border-slate-100 dark:border-white/10 relative z-10">
          <div className="inline-flex items-center gap-1.5">
            <span className="relative flex h-2 w-2">
              <span className="animate-ping absolute inline-flex h-full w-full rounded-full bg-emerald-500 opacity-75" />
              <span className="relative inline-flex rounded-full h-2 w-2 bg-emerald-500" />
            </span>
            <span className="text-[10px] font-bold text-emerald-700 dark:text-emerald-400 tracking-wider uppercase font-mono">
              QUEUE #042
            </span>
          </div>
          <span className="inline-flex items-center gap-1 px-2 py-0.5 rounded-full bg-emerald-50 dark:bg-emerald-950/60 text-emerald-800 dark:text-emerald-300 border border-emerald-200/80 dark:border-emerald-700/60 text-[9px] font-bold uppercase tracking-wider">
            <ShieldCheck className="w-2.5 h-2.5 text-emerald-600 dark:text-emerald-400" />
            Verified
          </span>
        </div>

        <div className="py-2 flex items-center justify-between gap-2 relative z-10">
          <div>
            <div className="text-[8.5px] font-bold uppercase tracking-widest text-emerald-700 dark:text-emerald-400">
              Appointment Slip
            </div>
            <h4
              className="text-[13.5px] font-black text-slate-900 dark:text-white tracking-tight leading-tight"
              style={{ fontFamily: 'Outfit, sans-serif' }}
            >
              Confirmed Clinic Pass
            </h4>
            <p className="text-[9.5px] font-medium text-slate-500 dark:text-slate-300 mt-0.5 flex items-center gap-1">
              <CheckCircle2 className="w-3 h-3 text-emerald-600 dark:text-emerald-400 shrink-0" />
              Live Queue Position
            </p>
          </div>
          <div className="p-1.5 rounded-xl bg-emerald-50/80 dark:bg-slate-800/90 border border-emerald-200/80 dark:border-slate-700 shadow-2xs flex items-center justify-center shrink-0">
            <QrCode className="w-6 h-6 text-emerald-800 dark:text-white" />
          </div>
        </div>

        {renderTearDivider()}

        <div className="pt-0.5 flex items-center justify-between text-[9px] font-semibold text-slate-500 dark:text-slate-300 relative z-10">
          <div className="flex items-center gap-1">
            <ShieldCheck className="w-3 h-3 text-emerald-600 dark:text-emerald-400 shrink-0" />
            <span>Skip Waiting Lines</span>
          </div>
          <div className="text-[8.5px] font-bold text-emerald-800 dark:text-emerald-300 bg-emerald-50 dark:bg-slate-800/90 px-1.5 py-0.5 rounded-md border border-emerald-200/80 dark:border-slate-700">
            Live Sync
          </div>
        </div>
      </div>
    );
  }

  return (
    <div
      className={`relative perspective-1200 ${className}`}
      onMouseMove={handleMouseMove}
      onMouseEnter={handleMouseEnter}
      onMouseLeave={handleMouseLeave}
    >
      {/* Reflective 3D Interactive Appointment Pass */}
      <div
        ref={cardRef}
        className={`w-[242px] sm:w-[252px] lg:w-[264px] max-w-[276px] rounded-2xl preserve-3d will-change-transform cursor-pointer select-none transition-transform duration-300 ease-out ${
          isHovered ? '' : 'glass-pass-idle'
        }`}
        style={{
          transform: isHovered
            ? transformStyle
            : `rotateX(${defaultRotX}deg) rotateY(${defaultRotY}deg) rotateZ(${defaultRotZ}deg) scale3d(0.82, 0.82, 0.82)`,
        }}
      >
        <div className="relative rounded-2xl p-3.5 overflow-hidden preserve-3d border bg-white/95 dark:bg-slate-900/95 text-slate-900 dark:text-white border-emerald-200/75 dark:border-slate-700/80 reflective-surface backdrop-blur-xl">
          <ShineBorder borderWidth={1.25} duration={11} shineColor={['#10b981', '#2dd4bf', '#38bdf8']} className="opacity-75 z-20" />

          {/* Reflective Card Specular Sheen */}
          <div
            className="absolute inset-0 pointer-events-none transition-opacity duration-300 rounded-2xl z-30"
            style={{
              opacity: glare.opacity,
              background: `radial-gradient(circle 210px at ${glare.x}% ${glare.y}%, rgba(16, 185, 129, 0.22) 0%, rgba(255,255,255,0.45) 36%, transparent 72%)`,
            }}
          />

          {/* Ambient Edge Light Refraction */}
          <div className="absolute -top-6 -right-6 w-20 h-20 bg-emerald-400/20 rounded-full blur-xl pointer-events-none" />
          <div className="absolute -bottom-6 -left-6 w-20 h-20 bg-cyan-400/15 rounded-full blur-xl pointer-events-none" />

          {/* Layer 1: Top Header Bar */}
          <div
            className="flex items-center justify-between pb-2.5 border-b border-slate-100 dark:border-white/10"
            style={{ transform: 'translateZ(20px)' }}
          >
            <div className="inline-flex items-center gap-1.5">
              <span className="relative flex h-2 w-2">
                <span className="animate-ping absolute inline-flex h-full w-full rounded-full bg-emerald-500 opacity-75" />
                <span className="relative inline-flex rounded-full h-2 w-2 bg-emerald-500" />
              </span>
              <span className="text-[10px] font-bold text-emerald-700 dark:text-emerald-400 tracking-wider uppercase font-mono">
                QUEUE #042
              </span>
            </div>

            <span className="inline-flex items-center gap-1 px-2 py-0.5 rounded-full bg-emerald-50 dark:bg-emerald-950/60 text-emerald-800 dark:text-emerald-300 border border-emerald-200/80 dark:border-emerald-700/60 text-[9px] font-bold uppercase tracking-wider">
              <ShieldCheck className="w-2.5 h-2.5 text-emerald-600 dark:text-emerald-400" />
              Verified
            </span>
          </div>

          {/* Layer 2: Digital Slip Core */}
          <div
            className="py-2.5 flex items-center justify-between gap-2"
            style={{ transform: 'translateZ(30px)' }}
          >
            <div>
              <div className="text-[9px] font-bold uppercase tracking-widest text-emerald-700 dark:text-emerald-400 mb-0.5">
                Appointment Slip
              </div>
              <h4
                className="text-[14px] lg:text-[15px] font-black text-slate-900 dark:text-white tracking-tight leading-snug"
                style={{ fontFamily: 'Outfit, sans-serif' }}
              >
                Confirmed Clinic Pass
              </h4>
              <p className="text-[9.5px] font-medium text-slate-500 dark:text-slate-300 mt-0.5 flex items-center gap-1">
                <CheckCircle2 className="w-3 h-3 text-emerald-600 dark:text-emerald-400 shrink-0" />
                Live Queue Position
              </p>
            </div>

            <div
              className="relative p-1.5 rounded-xl bg-emerald-50/85 dark:bg-slate-800/90 border border-emerald-200/80 dark:border-slate-700 shadow-sm flex items-center justify-center shrink-0 text-emerald-900 dark:text-white"
              style={{ transform: 'translateZ(36px)' }}
            >
              <QrCode className="w-6 h-6 text-emerald-800 dark:text-white" />
              <div className="absolute -bottom-1 -right-1 w-3.5 h-3.5 rounded-full bg-emerald-500 text-white flex items-center justify-center text-[7px] font-black shadow-xs">
                ✓
              </div>
            </div>
          </div>

          {renderTearDivider()}

          {/* Layer 3: TearTicket Stub Bottom Bar */}
          <div
            className="pt-0.5 flex items-center justify-between text-[9px] font-semibold text-slate-500 dark:text-slate-300"
            style={{ transform: 'translateZ(18px)' }}
          >
            <div className="flex items-center gap-1">
              <ShieldCheck className="w-3 h-3 text-emerald-600 dark:text-emerald-400 shrink-0" />
              <span>Skip Waiting Lines</span>
            </div>
            <div className="flex items-center gap-1 text-[8.5px] font-bold text-emerald-800 dark:text-emerald-300 bg-emerald-50 dark:bg-slate-800/90 px-2 py-0.5 rounded-md border border-emerald-200/80 dark:border-slate-700">
              <span className="w-1.5 h-1.5 rounded-full bg-emerald-600 dark:bg-emerald-400" />
              Live Sync
            </div>
          </div>
        </div>
      </div>
    </div>
  );
};
export default Hero3DPass;
