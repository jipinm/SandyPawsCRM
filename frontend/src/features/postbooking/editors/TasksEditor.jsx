import { useState } from 'react';
import { departmentForTeam, fail, TEAMS } from '../model.js';
import { Fields, SelectInput, SubCard, TextInput } from '../formKit.jsx';

function TaskForm({ caseItem, catalogs, index, submitRef }) {
  const task = index === '' ? {} : caseItem.tasks[index];
  const [form, setForm] = useState(() => ({
    type: task.type ?? '',
    team: task.team || TEAMS[2],
    assignee: task.assignee ?? '',
    status: task.status || 'Queued',
    started: task.started ?? '',
    completed: task.completed ?? '',
    assignedAt: task.assignedAt ?? '',
  }));
  const set = (key) => (value) => setForm((state) => ({ ...state, [key]: value }));
  const staff = catalogs.staff
    .filter((member) => member.Department === departmentForTeam(form.team))
    .map((member) => [String(member.UserId), member.FullName]);

  submitRef.current = (draft) => {
    const saved = Object.fromEntries(Object.entries(form).map(([key, value]) => [key, value.trim()]));
    if (!saved.type) fail('Enter the task type.');
    if (saved.status === 'Queued' && saved.assignee) saved.status = 'Assigned';
    if (saved.status !== 'Queued' && !saved.assignee) fail('Choose a staff member before starting or completing a task.');
    if (saved.status === 'Completed' && !saved.completed) fail('Enter the actual completion time for a completed task.');
    const previous = index === '' ? null : draft.tasks[index];
    const reassigned = previous?.assignee
      && (previous.assignee !== saved.assignee || previous.team !== saved.team);
    saved.id = reassigned ? undefined : previous?.id;
    saved.assignedAt = saved.assignee ? (reassigned ? '' : previous?.assignedAt || '') : '';
    if (index === '' || reassigned) {
      if (reassigned) previous.status = 'Reassigned';
      draft.tasks.push(saved);
    } else {
      draft.tasks[index] = { ...previous, ...saved };
    }
    return reassigned ? 'Task reassigned. Previous assignment retained in the database.' : 'Task saved.';
  };

  const history = caseItem.tasks.map((entry) => entry);
  return (
    <>
      <SubCard>
        <Fields>
          <TextInput label="Task type" required maxLength={60} value={form.type} onChange={set('type')} />
          <SelectInput
            label="Assigned team"
            options={TEAMS}
            value={form.team}
            onChange={(team) => setForm((state) => ({ ...state, team, assignee: '' }))}
          />
          <SelectInput
            label="Assigned staff member"
            options={[['', 'Team queue'], ...staff]}
            value={form.assignee}
            onChange={set('assignee')}
          />
          <SelectInput label="Task status" options={['Queued', 'Assigned', 'In progress', 'Completed']} value={form.status} onChange={set('status')} />
          <TextInput label="Actual start (UAE local)" type="datetime-local" value={form.started} onChange={set('started')} />
          <TextInput label="Actual completion (UAE local)" type="datetime-local" value={form.completed} onChange={set('completed')} />
        </Fields>
      </SubCard>
      {history.length > 0 && (
        <SubCard>
          <h3 className="mb-2 font-semibold">Assignment history</h3>
          <div className="space-y-1">
            {history.map((entry) => (
              <p key={entry.id} className="text-sm text-mute">
                {entry.type} · {entry.assigneeName || entry.team} · {entry.status}
                {entry.assignedAt ? ` · ${entry.assignedAt.replace('T', ' ')}` : ''}
              </p>
            ))}
          </div>
        </SubCard>
      )}
    </>
  );
}

export default function TasksEditor({ caseItem, catalogs, submitRef }) {
  const [index, setIndex] = useState('');
  const records = caseItem.tasks
    .map((task, taskIndex) => [String(taskIndex), `${task.type} · ${task.status}`])
    .filter((_, taskIndex) => caseItem.tasks[taskIndex].status !== 'Reassigned');
  return (
    <>
      <SelectInput label="Task" value={index} onChange={setIndex} options={[['', 'New record'], ...records]} />
      <TaskForm key={index} caseItem={caseItem} catalogs={catalogs} index={index} submitRef={submitRef} />
    </>
  );
}
