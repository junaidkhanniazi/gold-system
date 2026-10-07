// One-time setup charge for every branch beyond the owner's free main branch.
// Shared by the branch API (which enforces it) and both plan endpoints (which
// only report it), so the figure the customer is quoted cannot drift from the
// figure they are charged.
const BRANCH_SETUP_FEE = 5000;

module.exports = { BRANCH_SETUP_FEE };
