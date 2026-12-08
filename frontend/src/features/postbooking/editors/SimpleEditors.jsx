import { useState } from 'react';
import { Callout, CheckBox } from '../formKit.jsx';
import { AWAIT_PAYMENT, REVIEW, audit, fail } from '../model.js';

export function ApprovalEditor({ caseItem, submitRef }) {
  submitRef.current = () => {
    if (caseItem.stage !== REVIEW) fail('This case is no longer waiting for intake review.');
    return 'Intake approved. The case is now awaiting down payment.';
  };
  return <Callout>Approval queues the down-payment confirmation task for Accounts.</Callout>;
}

export function PaymentEditor({ caseItem, submitRef }) {
  const [received, setReceived] = useState(false);

  submitRef.current = () => {
    if (caseItem.stage !== AWAIT_PAYMENT) fail('This case is not awaiting down payment.');
    if (!received) fail('Confirm that the down payment has been received.');
    return 'Down payment confirmed. Operations is active.';
  };

  if (caseItem.paid) {
    return <Callout>Down payment confirmed by {audit(caseItem.paid)}. Operations is active.</Callout>;
  }
  return (
    <>
      <Callout>Accounts confirms receipt here. Confirmation activates Operations.</Callout>
      <CheckBox label="Down payment received" required checked={received} onChange={setReceived} />
    </>
  );
}
