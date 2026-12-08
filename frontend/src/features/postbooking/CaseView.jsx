import { useEffect, useRef } from 'react';
import Button from '../../components/ui/Button.jsx';
import Chip from '../../components/ui/Chip.jsx';
import {
  ACTIVE, AWAIT_PAYMENT, MODULES, REVIEW, STAGES, STAGE_STYLE, audit, journeyTitle, modeLabel, prettyTime,
  workspaceModules,
} from './model.js';

function Panel({ title, action, children }) {
  return (
    <article className="rounded-xl border border-line bg-white p-[19px]">
      <div className="flex flex-wrap items-center justify-between gap-3">
        <h2 className="font-semibold">{title}</h2>
        {action}
      </div>
      {children}
    </article>
  );
}

function Details({ rows }) {
  return (
    <dl className="mt-3 grid grid-cols-[minmax(105px,1fr)_2fr] gap-2 text-sm">
      {rows.map(([term, value]) => (
        <div key={term} className="contents">
          <dt className="text-mute">{term}</dt>
          <dd className="break-words">{value}</dd>
        </div>
      ))}
    </dl>
  );
}

function Item({ title, lines }) {
  return (
    <div className="rounded-lg border border-line p-3">
      <h3 className="font-semibold">{title}</h3>
      {lines.map((line) => <p key={line} className="text-sm text-mute">{line}</p>)}
    </div>
  );
}

export default function CaseView({ caseItem, onBack, onModule }) {
  const heading = useRef(null);
  useEffect(() => {
    heading.current?.focus();
    window.scrollTo(0, 0);
  }, [caseItem.id]);

  const [name, email, phone, address] = caseItem.client;
  const ready = caseItem.stage === ACTIVE;
  const modules = workspaceModules(caseItem);

  return (
    <section>
      <button type="button" onClick={onBack} className="text-sm font-semibold text-brandd hover:underline">Back to work queue</button>
      <div className="mt-3 flex flex-wrap items-end justify-between gap-3">
        <div>
          <h1 ref={heading} tabIndex={-1} className="text-[clamp(1.75rem,4vw,2.5rem)] font-bold tracking-[-0.045em] outline-none">{caseItem.id} · {name}</h1>
          <p className="text-sm text-mute">{caseItem.pre} · UAE export · {modeLabel(caseItem)}</p>
        </div>
        <Chip className={STAGE_STYLE[caseItem.stage]}>{STAGES[caseItem.stage]}</Chip>
      </div>

      <div className="mt-5 grid items-start gap-4 md:grid-cols-[minmax(0,2fr)_minmax(240px,1fr)]">
        <div className="space-y-4">
          <Panel
            title="Intake & payment"
            action={caseItem.stage === REVIEW ? (
              <Button primary onClick={() => onModule('approval')}>Approve intake</Button>
            ) : !ready ? (
              <Button primary disabled={caseItem.stage !== AWAIT_PAYMENT} onClick={() => onModule('payment')}>Confirm down payment</Button>
            ) : null}
          >
            <ol className="mt-3 list-decimal space-y-1 pl-6 text-sm">
              {STAGES.map((label, index) => (
                <li key={label} aria-current={index === caseItem.stage ? 'step' : undefined} className={index === caseItem.stage ? 'font-bold text-brandd' : ''}>
                  {label}
                </li>
              ))}
            </ol>
            <Details
              rows={[
                ['Intake approval', audit(caseItem.approved)],
                ['Down payment', audit(caseItem.paid)],
              ]}
            />
          </Panel>

          <Panel title="Client details">
            <Details rows={[['Name', name], ['Email', email], ['Phone', phone], ['Address', address]]} />
          </Panel>

          <Panel title="Travelling pets">
            <div className="mt-3 space-y-2">
              {caseItem.pets.map((pet, i) => (
                <Item
                  key={i}
                  title={pet.name || `Pet ${i + 1}`}
                  lines={[`${pet.type} · ${pet.breed}`, pet.vaccines.map((v) => `${v.name} ${v.status.toLowerCase()}`).join(' · ')]}
                />
              ))}
            </div>
          </Panel>

          {caseItem.journeys.length > 0 && (
            <Panel title="Journeys">
              <div className="mt-3 space-y-2">
                {caseItem.journeys.map((j, i) => (
                  <Item
                    key={i}
                    title={journeyTitle(caseItem, j, i)}
                    lines={[
                      j.pets.map((index) => caseItem.pets[index].name || `Pet ${Number(index) + 1}`).join(', ') || 'Pets to be assigned',
                      j.booked ? `Flight booked · ${prettyTime(j.departure)}` : j.month || 'Travel month to be planned',
                    ]}
                  />
                ))}
              </div>
            </Panel>
          )}
        </div>

        <aside className="space-y-3 rounded-xl border border-line bg-white p-5 shadow-c">
          <h2 className="font-semibold">Case workspace</h2>
          {!ready
            ? <p className="text-sm text-mute">Operations opens after Accounts confirms the down payment.</p>
            : !caseItem.journeys.length && <p className="text-sm text-mute">Save a journey to open its check-in and receiver arrangements.</p>}
          <nav aria-label="Case workspace" className="grid gap-2">
            {modules.map(([id, note, enabled]) => (
              <Button key={id} disabled={!enabled} onClick={() => onModule(id)} className="flex w-full items-center justify-between gap-2 text-left">
                <span>{MODULES[id]}</span>
                <span className="text-right text-xs font-medium text-mute">{note}</span>
              </Button>
            ))}
          </nav>
        </aside>
      </div>
    </section>
  );
}
