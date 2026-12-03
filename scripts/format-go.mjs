import { readdir, stat } from 'node:fs/promises';
import { spawnSync } from 'node:child_process';
import path from 'node:path';

const root = path.resolve(import.meta.dirname, '..');
const inputs = process.argv.slice(2);
if (inputs.length === 0) throw new Error('Usage: make go-format');
const files = [];
for (const input of inputs) {
  const absolute = path.resolve(root, input);
  if (absolute !== root && !absolute.startsWith(root + path.sep)) {
    throw new Error(`Go formatting path escapes repository: ${input}`);
  }
  const info = await stat(absolute);
  if (info.isDirectory()) {
    for (const name of await readdir(absolute)) {
      if (name.endsWith('.go')) files.push(path.relative(root, path.join(absolute, name)));
    }
  } else {
    files.push(input);
  }
}
for (const file of files) {
  const absolute = path.resolve(root, file);
  if (absolute !== root && !absolute.startsWith(root + path.sep)) {
    throw new Error(`Go formatting path escapes repository: ${file}`);
  }
}
const result = spawnSync('gofmt', ['-w', ...files], { cwd: root, stdio: 'inherit' });
if (result.error) throw result.error;
if (result.status !== 0) throw new Error(`gofmt exited with status ${result.status}`);
