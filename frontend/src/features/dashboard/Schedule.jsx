import { useState } from 'react';
import { AnimatePresence, motion } from 'framer-motion';
import Reveal from '../../components/ui/Reveal.jsx';
import { fadeIn } from '../../lib/motion.js';
import { localDateKey, normalizeScheduleEvent } from './scheduleModel.js';

const TABS = [
  { value: 'today', label: 'Today' },
  { value: 'week', label: 'Next 7 Days' },
];

export default function Schedule({ items = [], onOpenCase }) {
  const [tab, setTab] = useState('today');
  const week = tab === 'week';
  const events = items
    .map((item) => ({ ...normalizeScheduleEvent(item), item }))
    .filter((event) => week || event.dateKey === localDateKey(new Date()));

  return (
    <Reveal as="section" className="rounded-xl border border-line bg-white p-4">
      <div className="flex items-center justify-between gap-2">
        <h2 className="font-semibold">Today and Upcoming</h2>
      </div>
      <div className="mt-3 grid grid-cols-[1fr_1fr_auto] rounded-lg border border-line text-center text-xs">
        {TABS.map((option) => (
          <button
            key={option.value}
            type="button"
            aria-pressed={tab === option.value}
            onClick={() => setTab(option.value)}
            className={`px-3 py-2 font-semibold ${tab === option.value ? 'bg-orange-50 text-ink' : 'text-mute'}`}
          >
            {option.label}
          </button>
        ))}
        <span className="flex items-center px-3 text-[11px] text-mute">{new Date().toLocaleDateString('en-GB', { day: '2-digit', month: 'short', year: 'numeric' })}</span>
      </div>
      <AnimatePresence mode="wait">
        <motion.div key={tab} {...fadeIn} className="mt-1 divide-y divide-line">
          {events.map((e, i) => (
            <Reveal key={`${e.item.PostBookingId}-${e.title}-${e.detail}`} y={8} delay={i * 0.04} className="flex">
              <button
                type="button"
                onClick={() => onOpenCase?.(e.item.CaseRef, e.title)}
                aria-label={`Open ${e.title} for ${e.item.CaseRef}`}
                className="flex w-full gap-3 py-2.5 text-left hover:bg-stone-50"
              >
              <div className="w-14 shrink-0 text-right">
                <p className="font-semibold">{e.time}</p>
                <p className="text-[11px] text-mute">{e.zone}</p>
              </div>
              <div>
                <p className="font-medium text-sm">{e.title}</p>
                <p className="text-xs text-mute">
                  {e.detail}
                  {week && e.day ? ` · ${e.day}` : ''}
                </p>
              </div>
              <span className="ml-auto self-center text-mute" aria-hidden="true">›</span>
              </button>
            </Reveal>
          ))}
          {events.length === 0 && <p className="py-4 text-center text-sm text-mute">No upcoming events.</p>}
        </motion.div>
      </AnimatePresence>
    </Reveal>
  );
}
