import assert from 'node:assert/strict';
import test from 'node:test';
import { validateSupportRequest } from '../src/modules/support/support.validation.js';

test('support requests require an order, approved issue, and useful message', () => {
  assert.deepEqual(
    validateSupportRequest({
      orderId: 'order-1',
      issueType: 'missing_item',
      message: '  One item was missing from pickup.  ',
    }),
    {
      orderId: 'order-1',
      issueType: 'missing_item',
      message: 'One item was missing from pickup.',
    },
  );
  assert.equal(validateSupportRequest({
    orderId: 'order-1', issueType: 'invalid', message: 'An item was missing',
  }), null);
  assert.equal(validateSupportRequest({
    orderId: 'order-1', issueType: 'other', message: 'too short',
  }), null);
  assert.equal(validateSupportRequest({
    orderId: '', issueType: 'other', message: 'An item was missing',
  }), null);
});
