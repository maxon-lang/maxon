import { REPEAT, gh } from '../lib/gh.mjs';

const OWNER = 'maxon-lang';
const PROJECT_NUMBER = 4;
export const PRIORITY_FIELD = 'Priority';
const STATUS_FIELD = 'Status';
export const STATUS = Object.freeze({ ready: 'Ready', inProgress: 'In progress' });
const PRIORITIES = ['P0', 'P1', 'P2', 'P3'];
const OPEN_STATE = 'OPEN';
const LINKS_READ = 20;
const QUERY = `query($endCursor: String) {
  organization(login: "${OWNER}") {
    projectV2(number: ${PROJECT_NUMBER}) {
      items(first: 100, after: $endCursor) {
        pageInfo { hasNextPage endCursor }
        nodes {
          priority: fieldValueByName(name: "${PRIORITY_FIELD}") { ... on ProjectV2ItemFieldSingleSelectValue { name } }
          status: fieldValueByName(name: "${STATUS_FIELD}") { ... on ProjectV2ItemFieldSingleSelectValue { name } }
          content {
            ... on Issue {
              number title state createdAt
              assignees(first: ${LINKS_READ}) { nodes { login } }
              labels(first: ${LINKS_READ}) { nodes { name } }
              milestone { title dueOn }
              subIssues { totalCount }
              parent { number }
              blockedBy(first: ${LINKS_READ}) { nodes { number state } }
              blocking(first: ${LINKS_READ}) { nodes { number state } }
            }
          }
        }
      }
    }
  }
}`;

function openItems() {
  const pages = JSON.parse(gh(['api', 'graphql', '--paginate', '--slurp', '-f', `query=${QUERY}`], { repeat: REPEAT.safe }));
  return pages
    .flatMap(page => page.data.organization.projectV2.items.nodes)
    .filter(node => node.content?.state === OPEN_STATE)
    .map(node => ({ ...node.content, priority: node.priority?.name ?? null, status: node.status?.name ?? null }))
    .sort((a, b) => a.number - b.number);
}

export function unprioritizedIssues() {
  return openItems().filter(issue => !issue.priority);
}

// The fleet's claims: In progress, or assigned to the fleet's login (`owner`) whatever the status.
export function claimedIssues(owner) {
  const ours = issue => issue.assignees.nodes.some(node => node.login.toLowerCase() === owner.toLowerCase());
  return openItems().filter(issue => issue.status === STATUS.inProgress || ours(issue));
}

// A class plan's issue and its stages are the maintainer's: an issue with sub-issues, or one that is a sub-issue.
export function isClassWork(issue) {
  return issue.subIssues.totalCount > 0 || issue.parent !== null;
}

export const NEEDS_APPROVAL_LABEL = 'needs-approval';

// An issue whose ruling waits on the maintainer's approval is assigned to no one until the maintainer lifts the label.
export function awaitsApproval(issue) {
  return issue.labels.nodes.some(node => node.name === NEEDS_APPROVAL_LABEL);
}

function openCount(links) {
  return links.nodes.filter(link => link.state === OPEN_STATE).length;
}

function milestoneDue(issue) {
  return issue.milestone?.dueOn ? Date.parse(issue.milestone.dueOn) : issue.milestone ? Number.MAX_SAFE_INTEGER - 1 : Number.MAX_SAFE_INTEGER;
}

const PERFORMANCE_LABEL = 'performance';

// The maintainer's ruling: the priority carries the order (P0 bugs, P1 parity, then P2 and P3), and
// performance work comes last within a level.
function performanceLast(issue) {
  return issue.labels.nodes.some(node => node.name === PERFORMANCE_LABEL) ? 1 : 0;
}

// The assign-task skill's order: priority; performance last; then work that unblocks other work; then the next milestone's; then the oldest.
export function assignableIssues() {
  return openItems()
    .filter(issue => issue.status === STATUS.ready && issue.priority && issue.assignees.nodes.length === 0)
    .filter(issue => !isClassWork(issue) && !awaitsApproval(issue) && openCount(issue.blockedBy) === 0)
    .sort((a, b) => PRIORITIES.indexOf(a.priority) - PRIORITIES.indexOf(b.priority)
      || performanceLast(a) - performanceLast(b)
      || openCount(b.blocking) - openCount(a.blocking)
      || milestoneDue(a) - milestoneDue(b)
      || a.number - b.number);
}

export function roadmapIssue(number) {
  return openItems().find(issue => issue.number === number) ?? null;
}
