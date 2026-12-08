import Button from '../../components/ui/Button.jsx';
import CloseButton from '../../components/ui/CloseButton.jsx';
import Modal from '../../components/ui/Modal.jsx';

/** Shared shell for every Post-Booking dialog: title, case line, scrolling body, Close / Save footer. */
export default function ModuleDialog({ title, caseLine, saveLabel, error, saving, onClose, onSubmit, children }) {
  return (
    <Modal onClose={onClose} closeDisabled={saving} wide="xl" label={title}>
      <form
        onSubmit={(event) => {
          event.preventDefault();
          onSubmit();
        }}
        className="flex max-h-[92vh] flex-col"
      >
        <header className="flex items-start justify-between gap-3 border-b border-line bg-white px-5 py-3">
          <div>
            <h2 className="text-lg font-bold">{title}</h2>
            <p className="text-xs text-mute">{caseLine}</p>
          </div>
          <CloseButton onClick={onClose} disabled={saving} />
        </header>
        <div className="min-h-0 flex-1 space-y-3 overflow-y-auto bg-stone-50 p-4">
          {children}
          {error && <p role="alert" className="text-sm font-semibold text-red-700">{error}</p>}
        </div>
        <footer className="flex justify-end gap-2 border-t border-line bg-white px-5 py-3">
          <Button onClick={onClose} disabled={saving}>Close</Button>
          {saveLabel && <Button primary type="submit" disabled={saving}>{saving ? 'Saving…' : saveLabel}</Button>}
        </footer>
      </form>
    </Modal>
  );
}
