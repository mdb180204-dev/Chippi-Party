const NEXT_ROLE = Object.freeze({ Manager: 'Super Admin', 'Super Admin': 'Admin', Admin: 'BD', BD: 'Agency' });
const ASSIGNABLE_ROLES = Object.freeze(['Manager', 'Super Admin', 'Admin', 'BD', 'Agency']);
function canManageRole(actorRole, targetRole) {
  if (actorRole === 'Owner') return ASSIGNABLE_ROLES.includes(targetRole);
  return NEXT_ROLE[actorRole] === targetRole;
}
module.exports = { NEXT_ROLE, ASSIGNABLE_ROLES, canManageRole };
