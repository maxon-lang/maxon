import { REPEAT, gh } from '../lib/gh.mjs';

const OWNER = 'maxon-lang';
const PROJECT_NUMBER = 4;
export const PRIORITY_FIELD = 'Priority';
const STATUS_FIELD = 'Status';
const IN_PROGRESS_STATUS = 'In progress';
const OPEN_STATE = 'OPEN';
const QUERY = `query($endCursor: String) {
  organization(login: "${OWNER}") {
    projectV2(number: ${PROJECT_NUMBER}) {
      items(first: 100, after: $endCursor) {
        pageInfo { hasNextPage endCursor }
        nodes {
          priority: fieldValueByName(name: "${PRIORITY_FIELD}") { ... on ProjectV2ItemFieldSingleSelectValue { name } }
          status: fieldValueByName(name: "${STATUS_FIELD}") { ... on ProjectV2ItemFieldSingleSelectValue { name } }
          content { ... on Issue { number title state } }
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
    .sort((a, b) => a.content.number - b.content.number);
}

export function unprioritizedIssues() {
  return openItems().filter(node => !node.priority).map(node => node.content);
}

export function inProgressIssues() {
  return openItems().filter(node => node.status?.name === IN_PROGRESS_STATUS).map(node => node.content);
}
