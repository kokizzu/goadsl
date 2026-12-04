import { execFileSync } from 'node:child_process';
import { readFile } from 'node:fs/promises';
import path from 'node:path';

const root = path.resolve(import.meta.dirname, '..');
const remoteURLs = new Set([
  'https://github.com/kokizzu/goadsl.git',
  'ssh://git@github.com/kokizzu/goadsl.git',
  'git@github.com:kokizzu/goadsl.git',
]);

function git(args, options = {}) {
  const output = execFileSync('git', args, { cwd: root, encoding: 'utf8', ...options });
  return typeof output === 'string' ? output.trimEnd() : '';
}

function verifyPrimary() {
  const branch = git(['branch', '--show-current']);
  const remote = git(['remote', 'get-url', 'origin']);
  const upstream = git(['rev-parse', '--abbrev-ref', '--symbolic-full-name', '@{u}']);
  if (branch !== 'master' || upstream !== 'origin/master' || !remoteURLs.has(remote)) {
    throw new Error(`Refusing repository operation outside verified primary: branch=${branch}, upstream=${upstream}, origin=${remote}`);
  }
}

function status() {
  const branch = git(['branch', '--show-current']);
  const remote = git(['remote', 'get-url', 'origin']);
  const upstream = git(['rev-parse', '--abbrev-ref', '--symbolic-full-name', '@{u}']);
  const [behind, ahead] = git(['rev-list', '--left-right', '--count', '@{u}...HEAD']).split(/\s+/);
  const upstreamCommits = git(['log', '--oneline', 'HEAD..@{u}']);
  const upstreamPaths = git(['diff', '--name-status', 'HEAD..@{u}']);
  const changes = git(['status', '--short', '--untracked-files=all']);
  console.log(`branch: ${branch}`);
  console.log(`origin: ${remote}`);
  console.log(`upstream: ${upstream}`);
  console.log(`behind/ahead: ${behind}/${ahead}`);
  console.log(`upstream commits:\n${upstreamCommits || '(none)'}`);
  console.log(`upstream changed paths:\n${upstreamPaths || '(none)'}`);
  console.log(`status:\n${changes || '(clean)'}`);
}

const operation = process.argv[2];
if (operation === 'state') {
  status();
} else if (operation === 'fetch') {
  verifyPrimary();
  git(['fetch', 'origin', 'master'], { stdio: 'inherit' });
  status();
} else if (operation === 'pull') {
  verifyPrimary();
  if (git(['status', '--porcelain', '--untracked-files=all'])) throw new Error('Refusing to update master with a dirty worktree');
  const [behind, ahead] = git(['rev-list', '--left-right', '--count', '@{u}...HEAD']).split(/\s+/).map(Number);
  if (ahead !== 0) throw new Error(`Refusing fast-forward update with ${ahead} local commits not on origin/master`);
  if (behind === 0) throw new Error('master is already current with origin/master');
  git(['merge', '--ff-only', 'origin/master'], { stdio: 'inherit' });
  status();
} else if (operation === 'diff') {
  verifyPrimary();
  const staged = git(['diff', '--cached']);
  const unstaged = git(['diff']);
  console.log(`Staged changes:\n${staged || '(none)'}`);
  console.log(`Unstaged changes:\n${unstaged || '(none)'}`);
} else if (operation === 'stage') {
  verifyPrimary();
  let paths = process.argv.slice(3).filter(Boolean).flatMap((item) => item.split(',')).filter(Boolean);
  if (!paths.length) {
    const manifest = path.join(root, 'scripts', '.stage-paths');
    try {
      paths = (await readFile(manifest, 'utf8')).split(/\r?\n/).map((item) => item.trim()).filter(Boolean);
    } catch (error) {
      if (error.code !== 'ENOENT') throw error;
    }
  }
  if (!paths.length) throw new Error('Provide paths or create scripts/.stage-paths with one reviewed path per line');
  if (paths.some((item) => item.startsWith('/') || item.split(path.sep).includes('..') || item === '.git')) {
    throw new Error('Refusing absolute, parent-traversal, or Git metadata staging paths');
  }
  const staged = git(['diff', '--cached', '--name-only']).split('\n').filter(Boolean);
  const outside = staged.filter((item) => !paths.some((allowed) => item === allowed || item.startsWith(`${allowed}/`)));
  if (outside.length) throw new Error(`Refusing unrelated staged paths: ${outside.join(', ')}`);
  const secrets = paths.filter((item) => /(^|\/)(\.env(?:\.|$)|id_rsa|id_ed25519|[^/]+\.(?:pem|key|p12))$/i.test(item));
  if (secrets.length) throw new Error(`Refusing sensitive paths: ${secrets.join(', ')}`);
  const presentPaths = paths.filter((item) => git(['ls-files', '--cached', '--others', '--exclude-standard', '--', item]));
  if (!presentPaths.length) throw new Error('None of the reviewed paths exist in the worktree or index');
  git(['add', '-A', '--', ...presentPaths], { stdio: 'inherit' });
  console.log(`Staged: ${git(['diff', '--cached', '--name-only']).split('\n').filter(Boolean).join(', ')}`);
} else if (operation === 'review') {
  verifyPrimary();
  const staged = git(['diff', '--cached', '--name-only']).split('\n').filter(Boolean);
  if (!staged.length) throw new Error('No staged changes to review');
  git(['diff', '--cached', '--check'], { stdio: 'inherit' });
  const unstaged = git(['diff', '--name-only', '--', ...staged]);
  if (unstaged) throw new Error(`Staged paths still have unstaged edits: ${unstaged}`);
  console.log(git(['diff', '--cached', '--stat']));
  console.log(git(['diff', '--cached', '--', ...staged]));
} else if (operation === 'commit') {
  verifyPrimary();
  let message = process.argv[3];
  if (!message) {
    try {
      message = (await readFile(path.join(root, 'scripts', '.commit-message'), 'utf8')).trim();
    } catch (error) {
      if (error.code !== 'ENOENT') throw error;
    }
  }
  if (!message) throw new Error('Usage: make repo-commit MESSAGE="clear concise message"');
  if (!git(['diff', '--cached', '--name-only'])) throw new Error('No staged changes to commit');
  git(['diff', '--cached', '--check'], { stdio: 'inherit' });
  const stagedPaths = git(['diff', '--cached', '--name-only']).split('\n').filter(Boolean);
  const unstagedStagedPaths = git(['diff', '--name-only', '--', ...stagedPaths]);
  if (unstagedStagedPaths) throw new Error(`Refusing to commit paths with unstaged edits: ${unstagedStagedPaths}`);
  git(['commit', '-m', message], { stdio: 'inherit' });
} else if (operation === 'push') {
  verifyPrimary();
  const [behind, ahead] = git(['rev-list', '--left-right', '--count', '@{u}...HEAD']).split(/\s+/).map(Number);
  if (behind !== 0) throw new Error(`Refusing push while master is ${behind} commits behind origin/master`);
  if (ahead === 0) throw new Error('No local commits to push');
  git(['push'], { stdio: 'inherit' });
  status();
} else {
  throw new Error('Usage: make repo-state | repo-fetch | repo-pull | repo-diff | repo-stage PATHS=... | repo-review | repo-commit MESSAGE=... | repo-push');
}
