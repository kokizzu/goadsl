import { access, constants, mkdtemp, readFile, readdir, rm } from 'node:fs/promises';
import { spawnSync } from 'node:child_process';
import os from 'node:os';
import path from 'node:path';

const root = path.resolve(import.meta.dirname, '..');

function run(command, args, cwd = root, env = process.env) {
  const result = spawnSync(command, args, { cwd, env, encoding: 'utf8', stdio: ['inherit', 'pipe', 'pipe'] });
  if (result.stdout) process.stdout.write(result.stdout);
  if (result.stderr) process.stderr.write(result.stderr);
  if (result.error) throw result.error;
  if (result.status !== 0) throw new Error(`${command} ${args.join(' ')} exited with ${result.status}`);
}

function runCaptured(command, args, cwd = root, env = process.env, timeoutMs = 0) {
  const result = spawnSync(command, args, {
    cwd,
    env,
    encoding: 'utf8',
    stdio: ['inherit', 'pipe', 'pipe'],
    maxBuffer: 256 * 1024 * 1024,
    ...(timeoutMs > 0 ? { timeout: timeoutMs } : {}),
  });
  if (result.stderr) process.stderr.write(result.stderr);
  if (result.error) throw result.error;
  if (result.status !== 0) {
    if (result.stdout) process.stdout.write(result.stdout);
    throw new Error(`${command} ${args.join(' ')} exited with ${result.status}`);
  }
  return result.stdout;
}

function median(values) {
  const ordered = [...values].sort((a, b) => a - b);
  const middle = Math.floor(ordered.length / 2);
  return ordered.length % 2 === 0 ? (ordered[middle - 1] + ordered[middle]) / 2 : ordered[middle];
}

function summarizeInPlaceMergeGoBench(output) {
  const samples = new Map();
  const rowPattern = /^(BenchmarkInPlaceMergeSort\/\S+-\d+)\s+\d+\s+([\d.]+) ns\/op\s+(\d+) B\/op\s+([\d.]+) allocs\/op$/gm;
  for (const match of output.matchAll(rowPattern)) {
    const name = match[1].replace(/-\d+$/, '');
    const sample = { ns: Number(match[2]), bytes: Number(match[3]), allocs: Number(match[4]) };
    const previous = samples.get(name) ?? [];
    previous.push(sample);
    samples.set(name, previous);
  }
  if (samples.size === 0) throw new Error('Go benchmark output contained no parseable in-place merge results');

  const rows = new Map();
  for (const [name, values] of samples) {
    const parts = name.slice('BenchmarkInPlaceMergeSort/'.length).split('/');
    const algorithm = parts.pop();
    const workload = parts.join('/');
    rows.set(name, {
      algorithm,
      workload,
      ns: median(values.map(value => value.ns)),
      bytes: median(values.map(value => value.bytes)),
      allocs: median(values.map(value => value.allocs)),
      repetitions: values.length,
    });
  }

  const methods = ['OriginalRotation', 'Hybrid8', 'Hybrid16', 'Hybrid32', 'Hybrid64', 'Hybrid128', 'Hybrid256', 'Hybrid512', 'SymMerge0', 'SymMerge8', 'SymMerge16', 'SymMerge32', 'SymMerge64', 'SymMerge128', 'SymMerge256', 'SymMerge512', 'StableMergeSort', 'SlicesSortStableFunc'];
  const aggregate = [];
  for (const method of methods) {
    const ratios = [];
    for (const row of rows.values()) {
      if (row.algorithm !== method) continue;
      const baseline = rows.get(`BenchmarkInPlaceMergeSort/${row.workload}/OriginalRotation`);
      if (baseline) ratios.push(baseline.ns / row.ns);
    }
    if (ratios.length > 0) {
      const geometricMean = Math.exp(ratios.reduce((sum, ratio) => sum + Math.log(ratio), 0) / ratios.length);
      aggregate.push({ method, geometricMean, cases: ratios.length });
    }
  }
  aggregate.sort((a, b) => b.geometricMean - a.geometricMean);

  const representativeWorkloads = [
    'int64/N=128/random',
    'int64/N=10000/random',
    'int64/N=100000/random',
    'int64/N=1000000/random',
    'struct32/N=100000/random',
    'struct64/N=100000/random',
    'struct128/N=100000/random',
    'struct32/N=1000000/random',
    'struct64/N=1000000/random',
    'struct128/N=1000000/random',
  ].filter(workload => rows.has(`BenchmarkInPlaceMergeSort/${workload}/OriginalRotation`));
  const representativeMethods = ['OriginalRotation', 'PureInsertion', 'Hybrid8', 'Hybrid16', 'Hybrid32', 'Hybrid64', 'Hybrid128', 'Hybrid256', 'Hybrid512', 'SymMerge0', 'SymMerge8', 'SymMerge16', 'SymMerge32', 'SymMerge64', 'SymMerge128', 'SymMerge256', 'SymMerge512', 'StableMergeSort', 'SlicesSortStableFunc'];
  const metricWorkload = rows.has('BenchmarkInPlaceMergeSort/int64/N=10000/random/OriginalRotation')
    ? 'int64/N=10000/random'
    : 'int64/N=1000000/random';
  const metricMethods = ['OriginalRotation', 'Hybrid64', 'SymMerge16', 'SymMerge64', 'StableMergeSort', 'SlicesSortStableFunc'];

  process.stdout.write(`Go benchmark cases: ${rows.size}; repetitions per case: ${Math.min(...[...rows.values()].map(row => row.repetitions))}–${Math.max(...[...rows.values()].map(row => row.repetitions))}. Input construction and restoration are outside timed sorting.\n`);
  process.stdout.write('\nGeometric mean speedup versus original rotation merge across matching workloads (higher is faster):\n');
  process.stdout.write('Algorithm\tSpeedup\tWorkloads\n');
  for (const item of aggregate) process.stdout.write(`${item.method}\t${item.geometricMean.toFixed(3)}×\t${item.cases}\n`);

  process.stdout.write('\nRepresentative median ns/op (random input):\n');
  process.stdout.write(`Algorithm\t${representativeWorkloads.join('\t')}\n`);
  for (const method of representativeMethods) {
    const values = representativeWorkloads.map(workload => rows.get(`BenchmarkInPlaceMergeSort/${workload}/${method}`)?.ns);
    if (values.some(value => value === undefined)) continue;
    process.stdout.write(`${method}\t${values.map(value => Math.round(value)).join('\t')}\n`);
  }

  process.stdout.write(`\nGo allocation metrics at ${metricWorkload} (median across repetitions):\n`);
  process.stdout.write('Algorithm\tns/op\tB/op\tallocs/op\n');
  for (const method of metricMethods) {
    const row = rows.get(`BenchmarkInPlaceMergeSort/${metricWorkload}/${method}`);
    if (row) process.stdout.write(`${method}\t${Math.round(row.ns)}\t${Math.round(row.bytes)}\t${row.allocs.toFixed(2)}\n`);
  }
  const bestInPlace = aggregate.find(item => item.method.startsWith('Hybrid') || item.method.startsWith('SymMerge') || item.method === 'OriginalRotation');
  process.stdout.write(`\nBest aggregate in-place candidate: ${bestInPlace.method} (${bestInPlace.geometricMean.toFixed(3)}× geometric mean speedup). Pure insertion runs only through N=128 and is excluded from the aggregate ranking.\n`);
}

function summarizeInPlaceMergeGooseBench(output) {
  const rows = new Map();
  const lines = output.split(/\r?\n/);
  for (const line of lines) {
    const parts = line.split('\t');
    if (parts.length !== 6 || parts[0] === 'algorithm') continue;
    const [algorithm, size, distribution, medianNs, minNs, maxNs] = parts;
    const workload = `N=${size}/${distribution}`;
    rows.set(`${workload}/${algorithm}`, {
      algorithm,
      workload,
      ns: Number(medianNs),
      min: Number(minNs),
      max: Number(maxNs),
    });
  }
  if (rows.size === 0) throw new Error('Goose benchmark output contained no parseable in-place merge results');

  const methods = ['OriginalRotation', 'Hybrid8', 'Hybrid16', 'Hybrid32', 'Hybrid64', 'Hybrid128', 'Hybrid256', 'Hybrid512', 'SymMerge0', 'SymMerge8', 'SymMerge16', 'SymMerge32', 'SymMerge64', 'SymMerge128', 'SymMerge256', 'SymMerge512', 'StableMergeSort'];
  const aggregate = [];
  for (const method of methods) {
    const ratios = [];
    for (const row of rows.values()) {
      if (row.algorithm !== method) continue;
      const baseline = rows.get(`${row.workload}/OriginalRotation`);
      if (baseline) ratios.push(baseline.ns / row.ns);
    }
    if (ratios.length > 0) {
      const geometricMean = Math.exp(ratios.reduce((sum, ratio) => sum + Math.log(ratio), 0) / ratios.length);
      aggregate.push({ method, geometricMean, cases: ratios.length });
    }
  }
  aggregate.sort((a, b) => b.geometricMean - a.geometricMean);

  process.stdout.write(`Goose benchmark cases: ${rows.size}; each case is the median of three timed samples. Input restoration is outside the sort timer. Goose does not report Go-compatible B/op or allocs/op metrics.\n`);
  process.stdout.write('\nGeometric mean speedup versus original rotation merge across matching workloads (higher is faster):\n');
  process.stdout.write('Algorithm\tSpeedup\tWorkloads\n');
  for (const item of aggregate) process.stdout.write(`${item.method}\t${item.geometricMean.toFixed(3)}×\t${item.cases}\n`);

  const representatives = [
    ['N=10000/random', 'N=10,000'],
    ['N=100000/random', 'N=100,000'],
    ['N=1000000/random', 'N=1,000,000'],
  ].filter(([workload]) => rows.has(`${workload}/OriginalRotation`));
  process.stdout.write('\nMedian ns/op for random input:\n');
  process.stdout.write(`Algorithm\t${representatives.map(([, label]) => label).join('\t')}\n`);
  for (const method of methods) {
    const values = representatives.map(([workload]) => rows.get(`${workload}/${method}`)?.ns);
    if (values.some(value => value === undefined)) continue;
    process.stdout.write(`${method}\t${values.map(value => Math.round(value)).join('\t')}\n`);
  }
  const pureInsertion = rows.get('N=128/random/PureInsertion');
  if (pureInsertion) process.stdout.write(`Pure insertion N=128 random: ${Math.round(pureInsertion.ns)} ns/op (${Math.round(pureInsertion.min)}–${Math.round(pureInsertion.max)} ns/op across the three sample medians).\n`);
  const bestInPlace = aggregate.find(item => item.method.startsWith('Hybrid') || item.method.startsWith('SymMerge') || item.method === 'OriginalRotation');
  process.stdout.write(`\nBest aggregate in-place candidate: ${bestInPlace.method} (${bestInPlace.geometricMean.toFixed(3)}× geometric mean speedup). Pure insertion was measured only through N=128 and is excluded from the all-workload ranking.\n`);
}

async function gooseFiles(directory) {
  const result = [];
  for (const entry of await readdir(directory, { withFileTypes: true })) {
    const fullPath = path.join(directory, entry.name);
    if (entry.isDirectory()) result.push(...await gooseFiles(fullPath));
    else if (entry.isFile() && entry.name.endsWith('.goose') && !entry.name.endsWith('_bench.goose')) {
      const source = await readFile(fullPath, 'utf8');
      if (/\bfn\s+main\s*\(/.test(source)) result.push(fullPath);
    }
  }
  return result.sort();
}

async function gooseCompiler() {
  if (process.env.GOOSE_BIN) return process.env.GOOSE_BIN;
  const candidates = [
    '/tmp/kokizzu-goose-v2026.4/goose-v2026.4-linux-x64/goose',
    '/tmp/multifx-goose-v2026.5/goose-v2026.5-linux-x64/goose',
  ];
  for (const candidate of candidates) {
    try {
      await access(candidate, constants.X_OK);
      return candidate;
    } catch {
      // Try the next installed compiler location.
    }
  }
  throw new Error('Goose compiler not found; install the Goose language compiler or set GOOSE_BIN');
}

const operation = process.argv[2];
if (operation === 'go-test') {
  run('go', ['test', './...']);
} else if (operation === 'go-test-bidirectional-dijkstra') {
  const temporaryDirectory = await mkdtemp(path.join(os.tmpdir(), 'goadsl-bidirectional-dijkstra-go-cache-'));
  try {
    run('go', ['test', '-run=^TestBidirectionalDijkstra', './graph'], root, {
      ...process.env,
      GOCACHE: path.join(temporaryDirectory, 'cache'),
    });
  } finally {
    await rm(temporaryDirectory, { recursive: true, force: true });
  }
} else if (operation === 'go-bench-bidirectional-dijkstra') {
  const temporaryDirectory = await mkdtemp(path.join(os.tmpdir(), 'goadsl-bidirectional-dijkstra-go-cache-'));
  try {
    run('go', [
      'test', '-run=^TestBidirectionalDijkstra', '-bench=^BenchmarkContractionHierarchyComparison$', '-benchmem',
      '-benchtime=200ms', '-count=3', './graph',
    ], root, { ...process.env, GOCACHE: path.join(temporaryDirectory, 'cache') });
  } finally {
    await rm(temporaryDirectory, { recursive: true, force: true });
  }
} else if (operation === 'go-test-landmark-astar') {
  const temporaryDirectory = await mkdtemp(path.join(os.tmpdir(), 'goadsl-landmark-astar-go-cache-'));
  try {
    run('go', ['test', '-run=^TestLandmarkAStar', './graph'], root, {
      ...process.env,
      GOCACHE: path.join(temporaryDirectory, 'cache'),
    });
  } finally {
    await rm(temporaryDirectory, { recursive: true, force: true });
  }
} else if (operation === 'go-test-yen-k-shortest') {
  const temporaryDirectory = await mkdtemp(path.join(os.tmpdir(), 'goadsl-yen-k-shortest-go-cache-'));
  try {
    run('go', ['test', '-run=^TestYenKShortestPaths', './graph'], root, {
      ...process.env,
      GOCACHE: path.join(temporaryDirectory, 'cache'),
    });
  } finally {
    await rm(temporaryDirectory, { recursive: true, force: true });
  }
} else if (operation === 'go-test-suurballe') {
  const temporaryDirectory = await mkdtemp(path.join(os.tmpdir(), 'goadsl-suurballe-go-cache-'));
  try {
    run('go', ['test', '-run=^TestSuurballe', './graph'], root, {
      ...process.env,
      GOCACHE: path.join(temporaryDirectory, 'cache'),
    });
  } finally {
    await rm(temporaryDirectory, { recursive: true, force: true });
  }
} else if (operation === 'go-test-max-flow') {
  run('go', ['test', '-run=^(TestDinic|TestPushRelabel)', './graph']);
} else if (operation === 'go-bench-max-flow') {
  run('go', [
    'test', '-run=^(TestDinic|TestPushRelabel)', '-bench=^BenchmarkMaxFlowComparison$', '-benchmem',
    '-benchtime=200ms', '-count=3', './graph',
  ]);
} else if (operation === 'go-test-scc') {
  run('go', ['test', '-run=^(TestStronglyConnectedComponents|TestKosarajuStronglyConnectedComponents|TestGabowStronglyConnectedComponents)', './graph']);
} else if (operation === 'go-bench-scc') {
  run('go', [
    'test', '-run=^(TestStronglyConnectedComponents|TestKosarajuStronglyConnectedComponents|TestGabowStronglyConnectedComponents)', '-bench=^BenchmarkSCCComparison$', '-benchmem',
    '-benchtime=200ms', '-count=3', './graph',
  ]);
} else if (operation === 'go-test-apsp') {
  run('go', ['test', '-run=^(TestFloydWarshall|TestJohnson|TestAPSPBenchmarkFixturesAgree)', './graph']);
} else if (operation === 'go-bench-apsp') {
  run('go', [
    'test', '-run=^(TestFloydWarshall|TestJohnson|TestAPSPBenchmarkFixturesAgree)', '-bench=^BenchmarkAllPairsShortestPathComparison$', '-benchmem',
    '-benchtime=1s', '-count=3', './graph',
  ]);
} else if (operation === 'go-bench-landmark-astar') {
  const temporaryDirectory = await mkdtemp(path.join(os.tmpdir(), 'goadsl-landmark-astar-go-cache-'));
  try {
    run('go', [
      'test', '-run=^TestLandmarkAStar', '-bench=^BenchmarkContractionHierarchyComparison$', '-benchmem',
      '-benchtime=200ms', '-count=3', './graph',
    ], root, { ...process.env, GOCACHE: path.join(temporaryDirectory, 'cache') });
  } finally {
    await rm(temporaryDirectory, { recursive: true, force: true });
  }
} else if (operation === 'go-bench-yen-k-shortest') {
  const temporaryDirectory = await mkdtemp(path.join(os.tmpdir(), 'goadsl-yen-k-shortest-go-cache-'));
  try {
    run('go', [
      'test', '-run=^TestYenKShortestPaths', '-bench=^BenchmarkYenKShortestPaths$', '-benchmem',
      '-benchtime=200ms', '-count=3', './graph',
    ], root, { ...process.env, GOCACHE: path.join(temporaryDirectory, 'cache') });
  } finally {
    await rm(temporaryDirectory, { recursive: true, force: true });
  }
} else if (operation === 'go-bench-suurballe') {
  const temporaryDirectory = await mkdtemp(path.join(os.tmpdir(), 'goadsl-suurballe-go-cache-'));
  try {
    run('go', [
      'test', '-run=^TestSuurballe', '-bench=^BenchmarkSuurballeComparison$', '-benchmem',
      '-benchtime=200ms', '-count=3', './graph',
    ], root, { ...process.env, GOCACHE: path.join(temporaryDirectory, 'cache') });
  } finally {
    await rm(temporaryDirectory, { recursive: true, force: true });
  }
} else if (operation === 'go-test-treap') {
  const temporaryDirectory = await mkdtemp(path.join(os.tmpdir(), 'goadsl-treap-go-cache-'));
  try {
    run('go', ['test', '-run=^TestTreapMap', './trees'], root, {
      ...process.env,
      GOCACHE: path.join(temporaryDirectory, 'cache'),
    });
  } finally {
    await rm(temporaryDirectory, { recursive: true, force: true });
  }
} else if (operation === 'go-test-zip-tree') {
  const temporaryDirectory = await mkdtemp(path.join(os.tmpdir(), 'goadsl-zip-tree-go-cache-'));
  try {
    run('go', ['test', '-run=^TestZipTree', './trees'], root, {
      ...process.env,
      GOCACHE: path.join(temporaryDirectory, 'cache'),
    });
  } finally {
    await rm(temporaryDirectory, { recursive: true, force: true });
  }
} else if (operation === 'go-test-selection') {
  const temporaryDirectory = await mkdtemp(path.join(os.tmpdir(), 'goadsl-selection-go-cache-'));
  try {
    run('go', ['test', '-run=^TestSelectNth', './algorithms'], root, {
      ...process.env,
      GOCACHE: path.join(temporaryDirectory, 'cache'),
    });
  } finally {
    await rm(temporaryDirectory, { recursive: true, force: true });
  }
} else if (operation === 'go-bench-selection') {
  const temporaryDirectory = await mkdtemp(path.join(os.tmpdir(), 'goadsl-selection-go-cache-'));
  try {
    run('go', [
      'test', '-run=^TestSelectNth', '-bench=^BenchmarkSelectNthComparison$', '-benchmem',
      '-benchtime=200ms', '-count=3', './algorithms',
    ], root, { ...process.env, GOCACHE: path.join(temporaryDirectory, 'cache') });
  } finally {
    await rm(temporaryDirectory, { recursive: true, force: true });
  }
} else if (operation === 'goose-bench-selection') {
  const compiler = await gooseCompiler();
  run(compiler, ['version']);
  run(compiler, ['toolchain']);
  const temporaryDirectory = await mkdtemp(path.join(os.tmpdir(), 'goadsl-goose-selection-'));
  const executable = path.join(temporaryDirectory, 'selection');
  try {
    run(compiler, ['build', '-O2', '-o', executable, path.join(root, 'goose/algorithms/selection_bench.goose')]);
    run(executable, []);
  } finally {
    await rm(temporaryDirectory, { recursive: true, force: true });
  }
} else if (operation === 'go-test-multi-pattern-search') {
  const temporaryDirectory = await mkdtemp(path.join(os.tmpdir(), 'goadsl-multi-pattern-search-go-cache-'));
  try {
    run('go', [
      'test', '-run=^TestMultiPatternSearchComparisonFixture$', './stringindex',
    ], root, { ...process.env, GOCACHE: path.join(temporaryDirectory, 'cache') });
  } finally {
    await rm(temporaryDirectory, { recursive: true, force: true });
  }
} else if (operation === 'go-bench-multi-pattern-search') {
  const temporaryDirectory = await mkdtemp(path.join(os.tmpdir(), 'goadsl-multi-pattern-search-go-cache-'));
  try {
    run('go', [
      'test', '-run=^TestMultiPatternSearchComparisonFixture$', '-bench=^BenchmarkMultiPatternSearchComparison$', '-benchmem',
      '-benchtime=1s', '-count=3', './stringindex',
    ], root, { ...process.env, GOCACHE: path.join(temporaryDirectory, 'cache') });
  } finally {
    await rm(temporaryDirectory, { recursive: true, force: true });
  }
} else if (operation === 'goose-bench-multi-pattern-search') {
  const compiler = await gooseCompiler();
  run(compiler, ['version']);
  run(compiler, ['toolchain']);
  const temporaryDirectory = await mkdtemp(path.join(os.tmpdir(), 'goadsl-goose-multi-pattern-search-'));
  const executable = path.join(temporaryDirectory, 'multi-pattern-search');
  try {
    run(compiler, ['build', '-O2', '-o', executable, path.join(root, 'goose/stringindex/multi_pattern_search_bench.goose')]);
    run(executable, []);
  } finally {
    await rm(temporaryDirectory, { recursive: true, force: true });
  }
} else if (operation === 'go-test-pattern-search') {
  const temporaryDirectory = await mkdtemp(path.join(os.tmpdir(), 'goadsl-pattern-search-go-cache-'));
  try {
    run('go', [
      'test', '-run=^Test(KMP|BoyerMoore|PatternSearchBenchmarkFixturesAgree)$', './stringindex',
    ], root, { ...process.env, GOCACHE: path.join(temporaryDirectory, 'cache') });
  } finally {
    await rm(temporaryDirectory, { recursive: true, force: true });
  }
} else if (operation === 'go-bench-pattern-search') {
  const temporaryDirectory = await mkdtemp(path.join(os.tmpdir(), 'goadsl-pattern-search-go-cache-'));
  try {
    run('go', [
      'test', '-run=^TestPatternSearchBenchmarkFixturesAgree$', '-bench=^BenchmarkPatternSearchComparison$', '-benchmem',
      '-benchtime=200ms', '-count=3', './stringindex',
    ], root, { ...process.env, GOCACHE: path.join(temporaryDirectory, 'cache') });
  } finally {
    await rm(temporaryDirectory, { recursive: true, force: true });
  }
} else if (operation === 'goose-bench-pattern-search') {
  const compiler = await gooseCompiler();
  run(compiler, ['version']);
  run(compiler, ['toolchain']);
  const temporaryDirectory = await mkdtemp(path.join(os.tmpdir(), 'goadsl-goose-pattern-search-'));
  const executable = path.join(temporaryDirectory, 'pattern-search');
  try {
    run(compiler, ['build', '-O2', '-o', executable, path.join(root, 'goose/stringindex/pattern_search_bench.goose')]);
    run(executable, []);
  } finally {
    await rm(temporaryDirectory, { recursive: true, force: true });
  }
} else if (operation === 'go-test-suffix-array') {
  const temporaryDirectory = await mkdtemp(path.join(os.tmpdir(), 'goadsl-suffix-array-go-cache-'));
  try {
    run('go', ['test', '-run=^TestSuffixArray', './stringindex'], root, {
      ...process.env,
      GOCACHE: path.join(temporaryDirectory, 'cache'),
    });
  } finally {
    await rm(temporaryDirectory, { recursive: true, force: true });
  }
} else if (operation === 'go-bench-suffix-array') {
  const temporaryDirectory = await mkdtemp(path.join(os.tmpdir(), 'goadsl-suffix-array-go-cache-'));
  try {
    run('go', [
      'test', '-run=^TestSuffixArray', '-bench=^BenchmarkSuffixArrayConstruction$', '-benchmem',
      '-benchtime=200ms', '-count=3', './stringindex',
    ], root, { ...process.env, GOCACHE: path.join(temporaryDirectory, 'cache') });
  } finally {
    await rm(temporaryDirectory, { recursive: true, force: true });
  }
} else if (operation === 'go-test-contraction-hierarchy') {
  const temporaryDirectory = await mkdtemp(path.join(os.tmpdir(), 'goadsl-contraction-hierarchy-go-cache-'));
  try {
    run('go', ['test', '-run=^TestContractionHierarchy', './graph'], root, {
      ...process.env,
      GOCACHE: path.join(temporaryDirectory, 'cache'),
    });
  } finally {
    await rm(temporaryDirectory, { recursive: true, force: true });
  }
} else if (operation === 'go-bench-contraction-hierarchy') {
  const temporaryDirectory = await mkdtemp(path.join(os.tmpdir(), 'goadsl-contraction-hierarchy-go-cache-'));
  try {
    run('go', [
      'test', '-run=^TestContractionHierarchy', '-bench=^BenchmarkContractionHierarchyComparison$', '-benchmem',
      '-benchtime=200ms', '-count=3', './graph',
    ], root, { ...process.env, GOCACHE: path.join(temporaryDirectory, 'cache') });
  } finally {
    await rm(temporaryDirectory, { recursive: true, force: true });
  }
} else if (operation === 'goose-bench-contraction-hierarchy' || operation === 'goose-bench-bidirectional-dijkstra' || operation === 'goose-bench-landmark-astar') {
  const compiler = await gooseCompiler();
  run(compiler, ['version']);
  run(compiler, ['toolchain']);
  const temporaryDirectory = await mkdtemp(path.join(os.tmpdir(), 'goadsl-goose-contraction-hierarchy-'));
  const executable = path.join(temporaryDirectory, 'contraction-hierarchy');
  try {
    run(compiler, ['build', '-O2', '-o', executable, path.join(root, 'goose/graph/contraction_hierarchy_bench.goose')]);
    run(executable, []);
  } finally {
    await rm(temporaryDirectory, { recursive: true, force: true });
  }
} else if (operation === 'goose-bench-yen-k-shortest') {
  const compiler = await gooseCompiler();
  run(compiler, ['version']);
  run(compiler, ['toolchain']);
  const temporaryDirectory = await mkdtemp(path.join(os.tmpdir(), 'goadsl-goose-yen-k-shortest-'));
  const executable = path.join(temporaryDirectory, 'yen-k-shortest');
  try {
    run(compiler, ['build', '-O2', '-o', executable, path.join(root, 'goose/graph/yen_k_shortest_bench.goose')]);
    run(executable, []);
  } finally {
    await rm(temporaryDirectory, { recursive: true, force: true });
  }
} else if (operation === 'goose-bench-suurballe') {
  const compiler = await gooseCompiler();
  run(compiler, ['version']);
  run(compiler, ['toolchain']);
  const temporaryDirectory = await mkdtemp(path.join(os.tmpdir(), 'goadsl-goose-suurballe-'));
  const executable = path.join(temporaryDirectory, 'suurballe');
  try {
    run(compiler, ['build', '-O2', '-o', executable, path.join(root, 'goose/graph/suurballe_bench.goose')]);
    run(executable, []);
  } finally {
    await rm(temporaryDirectory, { recursive: true, force: true });
  }
} else if (operation === 'goose-bench-max-flow') {
  const compiler = await gooseCompiler();
  run(compiler, ['version']);
  run(compiler, ['toolchain']);
  const temporaryDirectory = await mkdtemp(path.join(os.tmpdir(), 'goadsl-goose-max-flow-'));
  try {
    for (const sourceName of ['dinic_bench.goose', 'push_relabel_bench.goose']) {
      const source = path.join(root, 'goose/graph', sourceName);
      const executable = path.join(temporaryDirectory, path.basename(sourceName, '.goose'));
      run(compiler, ['build', '-O2', '-o', executable, source]);
      run(executable, []);
    }
  } finally {
    await rm(temporaryDirectory, { recursive: true, force: true });
  }
} else if (operation === 'goose-bench-scc') {
  const compiler = await gooseCompiler();
  run(compiler, ['version']);
  run(compiler, ['toolchain']);
  const temporaryDirectory = await mkdtemp(path.join(os.tmpdir(), 'goadsl-goose-scc-'));
  const source = path.join(root, 'goose/graph/scc_bench.goose');
  const executable = path.join(temporaryDirectory, 'scc-bench');
  try {
    run(compiler, ['build', '-O2', '-o', executable, source]);
    run(executable, []);
  } finally {
    await rm(temporaryDirectory, { recursive: true, force: true });
  }
} else if (operation === 'goose-bench-apsp') {
  const compiler = await gooseCompiler();
  run(compiler, ['version']);
  run(compiler, ['toolchain']);
  const temporaryDirectory = await mkdtemp(path.join(os.tmpdir(), 'goadsl-goose-apsp-'));
  const source = path.join(root, 'goose/graph/apsp_bench.goose');
  const executable = path.join(temporaryDirectory, 'apsp-bench');
  try {
    run(compiler, ['build', '-O2', '-o', executable, source]);
    run(executable, []);
  } finally {
    await rm(temporaryDirectory, { recursive: true, force: true });
  }
} else if (operation === 'goose-bench-suffix-array') {
  const compiler = await gooseCompiler();
  run(compiler, ['version']);
  run(compiler, ['toolchain']);
  const temporaryDirectory = await mkdtemp(path.join(os.tmpdir(), 'goadsl-goose-suffix-array-'));
  const executable = path.join(temporaryDirectory, 'suffix-array');
  try {
    run(compiler, ['build', '-O2', '-o', executable, path.join(root, 'goose/stringindex/suffix_array_bench.goose')]);
    run(executable, []);
  } finally {
    await rm(temporaryDirectory, { recursive: true, force: true });
  }
} else if (operation === 'go-bench-ordered-maps') {
  const temporaryDirectory = await mkdtemp(path.join(os.tmpdir(), 'goadsl-ordered-maps-go-cache-'));
  try {
    run('go', [
      'test', '-run=^TestOrderedMapImplementationsAgree$', '-bench=^BenchmarkOrderedMapComparison$', '-benchmem',
      '-benchtime=500ms', '-count=3', './trees',
    ], root, { ...process.env, GOCACHE: path.join(temporaryDirectory, 'cache') });
  } finally {
    await rm(temporaryDirectory, { recursive: true, force: true });
  }
} else if (operation === 'goose-bench-ordered-maps') {
  const compiler = await gooseCompiler();
  run(compiler, ['version']);
  run(compiler, ['toolchain']);
  const temporaryDirectory = await mkdtemp(path.join(os.tmpdir(), 'goadsl-goose-ordered-maps-'));
  const benchmarks = [
    'ordered_map_avl_bench.goose',
    'ordered_map_redblack_bench.goose',
    'ordered_map_btree_bench.goose',
    'ordered_map_bplus_bench.goose',
    'ordered_map_treap_bench.goose',
    'ordered_map_zip_bench.goose',
  ];
  try {
    for (const source of benchmarks) {
      const name = source.replace('_bench.goose', '');
      const executable = path.join(temporaryDirectory, name);
      run(compiler, ['build', '-O2', '-o', executable, path.join(root, 'goose/trees', source)]);
      run(executable, []);
    }
  } finally {
    await rm(temporaryDirectory, { recursive: true, force: true });
  }
} else if (operation === 'go-test-polynomial-convolution') {
  run('go', ['test', '-v', '-run=^TestPolynomialConvolutionBenchmarkFixtures$', './algorithms']);
} else if (operation === 'go-bench-polynomial-convolution') {
  run('go', [
    'test', '-run=^TestPolynomialConvolutionBenchmarkFixtures$', '-bench=^BenchmarkPolynomialConvolution$', '-benchmem',
    '-benchtime=200ms', '-count=3', './algorithms',
  ]);
} else if (operation === 'goose-bench-polynomial-convolution') {
  const compiler = await gooseCompiler();
  run(compiler, ['version']);
  run(compiler, ['toolchain']);
  const temporaryDirectory = await mkdtemp(path.join(os.tmpdir(), 'goadsl-goose-polynomial-convolution-'));
  const executable = path.join(temporaryDirectory, 'polynomial-convolution');
  try {
    run(compiler, ['build', '-O2', '-o', executable, path.join(root, 'goose/algorithms/ntt_convolution_bench.goose')]);
    run(executable, []);
  } finally {
    await rm(temporaryDirectory, { recursive: true, force: true });
  }
} else if (operation === 'go-test-bitwise-convolution') {
  run('go', ['test', '-v', '-run=^TestBitwiseConvolutionBenchmarkFixtures$', './algorithms']);
} else if (operation === 'go-bench-bitwise-convolution') {
  run('go', [
    'test', '-run=^TestBitwiseConvolutionBenchmarkFixtures$', '-bench=^BenchmarkBitwiseConvolution$', '-benchmem',
    '-benchtime=200ms', '-count=3', './algorithms',
  ]);
} else if (operation === 'goose-test-bitwise-convolution') {
  const compiler = await gooseCompiler();
  run(compiler, ['version']);
  run(compiler, ['toolchain']);
  const temporaryDirectory = await mkdtemp(path.join(os.tmpdir(), 'goadsl-goose-bitwise-convolution-check-'));
  const executable = path.join(temporaryDirectory, 'check-bitwise-convolution');
  try {
    run(compiler, [
      'build', '-O2', '-o', path.join(temporaryDirectory, 'bitwise-convolution'),
      path.join(root, 'goose/algorithms/bitwise_convolution_bench.goose'),
    ]);
    run(compiler, ['build', '-O2', '-o', executable, path.join(root, 'goose/algorithms/ntt.goose')]);
    run(executable, []);
  } finally {
    await rm(temporaryDirectory, { recursive: true, force: true });
  }
} else if (operation === 'goose-bench-bitwise-convolution') {
  const compiler = await gooseCompiler();
  run(compiler, ['version']);
  run(compiler, ['toolchain']);
  const temporaryDirectory = await mkdtemp(path.join(os.tmpdir(), 'goadsl-goose-bitwise-convolution-'));
  const executable = path.join(temporaryDirectory, 'bitwise-convolution');
  try {
    run(compiler, ['build', '-O2', '-o', executable, path.join(root, 'goose/algorithms/bitwise_convolution_bench.goose')]);
    run(executable, []);
  } finally {
    await rm(temporaryDirectory, { recursive: true, force: true });
  }
} else if (operation === 'go-vet') {
  run('go', ['vet', './...']);
} else if (operation === 'go-test-in-place-merge-sort') {
  run('go', ['test', '-run=^TestInPlaceMerge', './algorithms']);
} else if (operation === 'go-bench-in-place-merge-sort') {
  run('go', ['version']);
  const outputs = [];
  for (const type of ['int64', 'struct32', 'struct64', 'struct128']) {
    process.stdout.write(`Running Go benchmark group ${type} across all sizes and distributions.\n`);
    const output = runCaptured('go', [
      'test', '-run=^$', `-bench=^BenchmarkInPlaceMergeSort$/${type}`, '-benchmem',
      '-benchtime=10ms', '-count=3', '-timeout=25m', './algorithms',
    ]);
    outputs.push(output);
    process.stdout.write(`Completed Go benchmark group ${type}.\n`);
  }
  summarizeInPlaceMergeGoBench(outputs.join('\n'));
} else if (operation === 'go-bench-in-place-merge-sort-focused') {
  run('go', ['version']);
  process.stdout.write('Running Go threshold matrix for all types, distributions, and sizes through N=100,000.\n');
  const output = runCaptured('go', [
    'test', '-run=^$', '-bench=^BenchmarkInPlaceMergeSort$/(int64|struct32|struct64|struct128)/^N=(16|32|128|1024|10000|100000)$', '-benchmem',
    '-benchtime=10ms', '-count=3', '-timeout=15m', './algorithms',
  ]);
  summarizeInPlaceMergeGoBench(output);
} else if (operation === 'go-bench-in-place-merge-sort-samples') {
  run('go', ['version']);
  process.stdout.write('Running Go random-input samples at N=10,000 and N=100,000 for each element width.\n');
  const output = runCaptured('go', [
    'test', '-run=^$', '-bench=^BenchmarkInPlaceMergeSort$/(int64|struct32|struct64|struct128)/^N=(10000|100000)$/random', '-benchmem',
    '-benchtime=50ms', '-count=5', '-timeout=5m', './algorithms',
  ], root, process.env, 300000);
  summarizeInPlaceMergeGoBench(output);
} else if (operation === 'go-bench-in-place-merge-sort-large') {
  run('go', ['version']);
  process.stdout.write('Running N=1,000,000 random inputs across int64 and 32/64/128-byte records.\n');
  const output = runCaptured('go', [
    'test', '-run=^$', '-bench=^BenchmarkInPlaceMergeSort$/(int64|struct32|struct64|struct128)/^N=1000000$/random', '-benchmem',
    '-benchtime=50ms', '-count=5', '-timeout=10m', './algorithms',
  ]);
  summarizeInPlaceMergeGoBench(output);
} else if (operation === 'go-bench-in-place-merge-sort-pure') {
  run('go', ['version']);
  run('go', [
    'test', '-run=^$', '-bench=^BenchmarkInPlaceMergeSort$/int64/N=128/random/PureInsertion$', '-benchmem',
    '-benchtime=200ms', '-count=3', './algorithms',
  ]);
} else if (operation === 'goose-test-in-place-merge-sort') {
  const compiler = await gooseCompiler();
  run(compiler, ['version']);
  run(compiler, ['toolchain']);
  const temporaryDirectory = await mkdtemp(path.join(os.tmpdir(), 'goadsl-goose-in-place-merge-test-'));
  const executable = path.join(temporaryDirectory, 'in-place-merge-test');
  try {
    run(compiler, ['build', '-O2', '-o', executable, path.join(root, 'goose/algorithms/in_place_merge_sort_test.goose')]);
    run(executable, []);
  } finally {
    await rm(temporaryDirectory, { recursive: true, force: true });
  }
} else if (operation === 'goose-bench-in-place-merge-sort') {
  const compiler = await gooseCompiler();
  run(compiler, ['version']);
  run(compiler, ['toolchain']);
  const temporaryDirectory = await mkdtemp(path.join(os.tmpdir(), 'goadsl-goose-in-place-merge-bench-'));
  const executable = path.join(temporaryDirectory, 'in-place-merge-bench');
  try {
    run(compiler, ['build', '-O2', '-o', executable, path.join(root, 'goose/algorithms/in_place_merge_sort_bench.goose')]);
    const output = runCaptured(executable, []);
    summarizeInPlaceMergeGooseBench(output);
  } finally {
    await rm(temporaryDirectory, { recursive: true, force: true });
  }
} else if (operation === 'go-bench-sort') {
  run('go', [
    'test', '-run=^$', '-bench=^BenchmarkSortComparison$', '-benchmem',
    '-benchtime=200ms', '-count=3', './algorithms',
  ]);
} else if (operation === 'goose-bench-sort') {
  const compiler = await gooseCompiler();
  run(compiler, ['version']);
  run(compiler, ['toolchain']);
  const temporaryDirectory = await mkdtemp(path.join(os.tmpdir(), 'goadsl-goose-sort-'));
  const executable = path.join(temporaryDirectory, 'sort');
  try {
    run(compiler, ['build', '-O2', '-o', executable, path.join(root, 'goose/algorithms/sort_bench.goose')]);
    run(executable, []);
  } finally {
    await rm(temporaryDirectory, { recursive: true, force: true });
  }
} else if (operation === 'go-bench-search') {
  run('go', [
    'test', '-run=^$', '-bench=^BenchmarkSearchComparison$', '-benchmem',
    '-benchtime=200ms', '-count=3', './algorithms',
  ]);
} else if (operation === 'goose-bench-search') {
  const compiler = await gooseCompiler();
  run(compiler, ['version']);
  run(compiler, ['toolchain']);
  const temporaryDirectory = await mkdtemp(path.join(os.tmpdir(), 'goadsl-goose-search-'));
  const executable = path.join(temporaryDirectory, 'search');
  try {
    run(compiler, ['build', '-O2', '-o', executable, path.join(root, 'goose/algorithms/search_bench.goose')]);
    run(executable, []);
  } finally {
    await rm(temporaryDirectory, { recursive: true, force: true });
  }
} else if (operation === 'go-bench-hashmaps') {
  run('go', [
    'test', '-run=^$', '-bench=^BenchmarkHashMapComparison$', '-benchmem',
    '-benchtime=200ms', '-count=3', './hashmap',
  ]);
} else if (operation === 'goose-bench-hashmaps') {
  const compiler = await gooseCompiler();
  run(compiler, ['version']);
  run(compiler, ['toolchain']);
  const temporaryDirectory = await mkdtemp(path.join(os.tmpdir(), 'goadsl-goose-hashmaps-'));
  const executable = path.join(temporaryDirectory, 'hashmaps');
  try {
    run(compiler, ['build', '-O2', '-o', executable, path.join(root, 'goose/hashmap/hashmap_bench.goose')]);
    run(executable, []);
  } finally {
    await rm(temporaryDirectory, { recursive: true, force: true });
  }
} else if (operation === 'go-bench-ordered-sets') {
  run('go', [
    'test', '-run=^TestOrderedSetImplementationsAgree$', '-bench=^BenchmarkOrderedSet', '-benchmem',
    '-benchtime=500ms', '-count=3', './collections',
  ]);
} else if (operation === 'goose-bench-ordered-sets') {
  const compiler = await gooseCompiler();
  run(compiler, ['version']);
  run(compiler, ['toolchain']);
  const temporaryDirectory = await mkdtemp(path.join(os.tmpdir(), 'goadsl-goose-ordered-sets-'));
  const executable = path.join(temporaryDirectory, 'ordered-sets');
  try {
    run(compiler, ['build', '-O2', '-o', executable, path.join(root, 'goose/collections/ordered_set_bench.goose')]);
    run(executable, []);
  } finally {
    await rm(temporaryDirectory, { recursive: true, force: true });
  }
} else if (operation === 'go-test-static-rmq') {
  run('go', ['test', '-run=^(TestDisjointSparseTable|TestFischerHeunRMQ|TestSegmentTree)', './collections']);
} else if (operation === 'go-bench-static-rmq') {
  run('go', [
    'test', '-run=^(TestDisjointSparseTable|TestFischerHeunRMQ|TestSegmentTree)', '-bench=^BenchmarkStaticRMQComparison$', '-benchmem',
    '-benchtime=200ms', '-count=3', './collections',
  ]);
} else if (operation === 'goose-bench-static-rmq') {
  const compiler = await gooseCompiler();
  run(compiler, ['version']);
  run(compiler, ['toolchain']);
  const temporaryDirectory = await mkdtemp(path.join(os.tmpdir(), 'goadsl-goose-static-rmq-'));
  try {
    for (const sourceName of [
      'static_rmq_fischer_bench.goose',
      'static_rmq_disjoint_bench.goose',
      'static_rmq_segment_bench.goose',
    ]) {
      const source = path.join(root, 'goose/collections', sourceName);
      const executable = path.join(temporaryDirectory, path.basename(sourceName, '.goose'));
      run(compiler, ['build', '-O2', '-o', executable, source]);
      run(executable, []);
    }
  } finally {
    await rm(temporaryDirectory, { recursive: true, force: true });
  }
} else if (operation === 'go-test-wavelet-matrix') {
  run('go', ['test', '-run=^TestWaveletMatrix', './collections']);
} else if (operation === 'go-test-elias-fano') {
  run('go', ['test', '-run=^TestEliasFano', './collections']);
} else if (operation === 'go-bench-wavelet-matrix') {
  run('go', [
    'test', '-run=^TestWaveletMatrix', '-bench=^BenchmarkWaveletMatrixQueries$', '-benchmem',
    '-benchtime=200ms', '-count=3', './collections',
  ]);
} else if (operation === 'goose-bench-wavelet-matrix') {
  const compiler = await gooseCompiler();
  run(compiler, ['version']);
  run(compiler, ['toolchain']);
  const temporaryDirectory = await mkdtemp(path.join(os.tmpdir(), 'goadsl-goose-wavelet-matrix-'));
  const executable = path.join(temporaryDirectory, 'wavelet-matrix');
  try {
    run(compiler, ['build', '-O2', '-o', executable, path.join(root, 'goose/collections/wavelet_matrix_bench.goose')]);
    run(executable, []);
  } finally {
    await rm(temporaryDirectory, { recursive: true, force: true });
  }
} else if (operation === 'go-bench-mst') {
  const temporaryDirectory = await mkdtemp(path.join(os.tmpdir(), 'goadsl-mst-go-cache-'));
  try {
    run('go', [
      'test', '-run=^Test', '-bench=^BenchmarkMST', '-benchmem',
      '-benchtime=200ms', '-count=3', './graph',
    ], root, { ...process.env, GOCACHE: path.join(temporaryDirectory, 'cache') });
  } finally {
    await rm(temporaryDirectory, { recursive: true, force: true });
  }
} else if (operation === 'goose-bench-mst') {
  const compiler = await gooseCompiler();
  run(compiler, ['version']);
  run(compiler, ['toolchain']);
  const temporaryDirectory = await mkdtemp(path.join(os.tmpdir(), 'goadsl-goose-mst-'));
  const executable = path.join(temporaryDirectory, 'mst');
  try {
    run(compiler, ['build', '-O2', '-o', executable, path.join(root, 'goose/graph/mst_bench.goose')]);
    run(executable, []);
  } finally {
    await rm(temporaryDirectory, { recursive: true, force: true });
  }
} else if (operation === 'go-bench-priority-queues') {
  const temporaryDirectory = await mkdtemp(path.join(os.tmpdir(), 'goadsl-priority-queue-go-cache-'));
  try {
    run('go', [
      'test', '-run=^Test(PriorityQueueImplementationsAgree|DAryHeap|PairingHeap|FibonacciHeap)', '-bench=^BenchmarkPriorityQueueComparison$', '-benchmem',
      '-benchtime=200ms', '-count=3', './collections',
    ], root, { ...process.env, GOCACHE: path.join(temporaryDirectory, 'cache') });
  } finally {
    await rm(temporaryDirectory, { recursive: true, force: true });
  }
} else if (operation === 'goose-bench-priority-queues') {
  const compiler = await gooseCompiler();
  run(compiler, ['version']);
  run(compiler, ['toolchain']);
  const temporaryDirectory = await mkdtemp(path.join(os.tmpdir(), 'goadsl-priority-queue-goose-'));
  const executable = path.join(temporaryDirectory, 'priority-queues');
  try {
    run(compiler, ['build', '-O2', '-o', executable, path.join(root, 'goose/collections/priority_queue_bench.goose')]);
    run(executable, []);
  } finally {
    await rm(temporaryDirectory, { recursive: true, force: true });
  }
} else if (operation === 'go-version') {
  run('go', ['version']);
} else if (operation === 'goose-test') {
  const compiler = await gooseCompiler();
  const files = await gooseFiles(path.join(root, 'goose'));
  if (files.length === 0) throw new Error('No Goose implementation files found');
  for (const file of files) run(compiler, ['run', file]);
} else if (operation === 'goose-run') {
  const source = process.argv[3];
  if (!source || !source.endsWith('.goose')) throw new Error('Goose runner expects a .goose source path under goose/');
  const absolute = path.resolve(root, source);
  const gooseRoot = path.join(root, 'goose') + path.sep;
  if (!absolute.startsWith(gooseRoot)) throw new Error('goose-run only accepts files under goose/');
  const compiler = await gooseCompiler();
  run(compiler, ['run', absolute]);
} else {
  throw new Error('Usage: see Makefile targets, including Go and Goose bidirectional-Dijkstra, landmark A*, contraction-hierarchy, and suffix-array checks and benchmarks');
}
