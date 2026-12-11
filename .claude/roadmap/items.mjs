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

function openCount(links) {
  return links.nodes.filter(link => link.state === OPEN_STATE).length;
}

function milestoneDue(issue) {
  return issue.milestone?.dueOn ? Date.parse(issue.milestone.dueOn) : issue.milestone ? Number.MAX_SAFE_INTEGER - 1 : Number.MAX_SAFE_INTEGER;
}

const PARITY_LABEL = 'returns-later';
const PERFORMANCE_LABEL = 'performance';
const FOCUS = Object.freeze({ urgent: 0, parity: 1, other: 2, performance: 3 });

// The maintainer's ruling: feature parity with the old compiler comes before other work, and performance
// work last; a P0 defect still comes first.
function focusOf(issue) {
  const labels = issue.labels.nodes.map(node => node.name);
  if (issue.priority === PRIORITIES[0]) return FOCUS.urgent;
  if (labels.includes(PARITY_LABEL)) return FOCUS.parity;
  if (labels.includes(PERFORMANCE_LABEL)) return FOCUS.performance;
  return FOCUS.other;
}

// The assign-task skill's order: focus; priority; then work that unblocks other work; then the next milestone's; then the oldest.
export function assignableIssues() {
  return openItems()
    .filter(issue => issue.status === STATUS.ready && issue.priority && issue.assignees.nodes.length === 0)
    .filter(issue => !isClassWork(issue) && openCount(issue.blockedBy) === 0)
    .sort((a, b) => focusOf(a) - focusOf(b)
      || PRIORITIES.indexOf(a.priority) - PRIORITIES.indexOf(b.priority)
      || openCount(b.blocking) - openCount(a.blocking)
      || milestoneDue(a) - milestoneDue(b)
      || a.number - b.number);
}

export function roadmapIssue(number) {
  return openItems().find(issue => issue.number === number) ?? null;
}
