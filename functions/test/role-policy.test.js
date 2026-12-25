const test = require('node:test');
const assert = require('node:assert/strict');
const { canManageRole, NEXT_ROLE } = require('../role-policy');
test('Owner can manage every non-Owner platform role but cannot assign Owner or Host', () => {
  for (const role of ['Manager', 'Super Admin', 'Admin', 'BD', 'Agency']) assert.equal(canManageRole('Owner', role), true);
  assert.equal(canManageRole('Owner', 'Owner'), false);
  assert.equal(canManageRole('Owner', 'Host'), false);
});
test('each management role can manage only its immediate next level', () => {
  assert.deepEqual(NEXT_ROLE, { Manager: 'Super Admin', 'Super Admin': 'Admin', Admin: 'BD', BD: 'Agency' });
  for (const [actor, target] of Object.entries(NEXT_ROLE)) {
    assert.equal(canManageRole(actor, target), true);
    for (const other of ['Manager', 'Super Admin', 'Admin', 'BD', 'Agency']) if (other !== target) assert.equal(canManageRole(actor, other), false);
  }
});
test('Agency cannot assign Hosts and subordinate roles cannot appoint upward', () => {
  assert.equal(canManageRole('Agency', 'Host'), false);
  assert.equal(canManageRole('Manager', 'Owner'), false);
  assert.equal(canManageRole('Super Admin', 'Manager'), false);
  assert.equal(canManageRole('BD', 'Super Admin'), false);
});
