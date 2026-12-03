import { readdir } from 'node:fs/promises';
import { spawnSync } from 'node:child_process';
import path from 'node:path';

const root = path.resolve(import.meta.dirname, '..');

function run(command, args, cwd = root) {
  const result = spawnSync(command, args, { cwd, encoding: 'utf8', stdio: ['inherit', 'pipe', 'pipe'] });
  if (result.stdout) process.stdout.write(result.stdout);
  if (result.stderr) process.stderr.write(result.stderr);
  if (result.error) throw result.error;
  if (result.status !== 0) throw new Error(`${command} ${args.join(' ')} exited with ${result.status}`);
}

async function gooseFiles(directory) {
  const result = [];
  for (const entry of await readdir(directory, { withFileTypes: true })) {
    const fullPath = path.join(directory, entry.name);
    if (entry.isDirectory()) result.push(...await gooseFiles(fullPath));
    else if (entry.isFile() && entry.name.endsWith('.goose')) result.push(fullPath);
  }
  return result.sort();
}

const operation = process.argv[2];
if (operation === 'go-test') {
  run('go', ['test', './...']);
} else if (operation === 'go-vet') {
  run('go', ['vet', './...']);
} else if (operation === 'goose-test') {
  const compiler = process.env.GOOSE_BIN || '/tmp/kokizzu-goose-v2026.4/goose-v2026.4-linux-x64/goose';
  const files = await gooseFiles(path.join(root, 'goose'));
  if (files.length === 0) throw new Error('No Goose implementation files found');
  for (const file of files) run(compiler, ['run', file]);
} else {
  throw new Error('Usage: make go-test | go-vet | goose-test');
}
