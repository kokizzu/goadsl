import { mkdir, rename, stat } from 'node:fs/promises';
import path from 'node:path';

const root = path.resolve(import.meta.dirname, '..');
const names = [
  'BinarySearch.go',
  'CocktailSort.go',
  'Combsort.go',
  'Dijkstra.go',
  'DoublyCircularLinkedList.go',
  'DoublyLinearLinkedList.go',
  'Heapsort.go',
  'Hello.go',
  'Knapsack0-1.go',
  'KnapsackUnbounded.go',
  'LinkBST.go',
  'MergeSort.go',
  'Quicksort.go',
  'RadixTree.go',
  'Shellsort.go',
  'SinglyCircularLinkedList.go',
  'SinglyLinearLinkedList.go',
  'Skiplist.go',
  'SliceDeque.go',
  'SliceHeap.go',
  'SliceQueue.go',
  'SplayTree.go',
  'Trie.go',
];
const plan = names.map((name) => ({
  from: name,
  to: `archive/2014/${name}.txt`,
}));

async function exists(file) {
  try {
    await stat(file);
    return true;
  } catch (error) {
    if (error.code === 'ENOENT') return false;
    throw error;
  }
}

const mode = process.argv[2];
if (mode !== 'plan' && mode !== 'apply') throw new Error('Usage: make legacy-plan | legacy-apply');
for (const item of plan) {
  const sourceExists = await exists(path.join(root, item.from));
  const destinationExists = await exists(path.join(root, item.to));
  if (mode === 'plan') {
    console.log(`${sourceExists ? 'MOVE' : 'MISSING'} ${item.from} -> ${item.to}${destinationExists ? ' (destination exists)' : ''}`);
  } else if (!sourceExists || destinationExists) {
    throw new Error(`Refusing unexpected archive state: ${item.from} -> ${item.to}`);
  }
}
if (mode === 'apply') {
  for (const item of plan) {
    const destination = path.join(root, item.to);
    await mkdir(path.dirname(destination), { recursive: true });
    await rename(path.join(root, item.from), destination);
  }
  console.log(`Archived ${plan.length} original standalone examples under archive/2014/`);
}
