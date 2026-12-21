import assert from 'node:assert/strict'
import test from 'node:test'
import { FileTypeAhead } from '../src/lib/fileTypeAhead.ts'

const rows = [
  ['cab.txt', 0, 0, 0, 0],
  ['Archive', 1, 0, 0, 0],
  ['ABZ.txt', 0, 0, 0, 0],
  ['abc', 1, 0, 0, 0],
  ['Backup', 1, 0, 0, 0],
]

test('each prefix selects the first matching file or folder in display order', () => {
  const input = new FileTypeAhead()
  assert.equal(input.match({ key: 'a', timeStamp: 0 }, rows), rows[1])
  assert.equal(input.match({ key: 'B', shiftKey: true, timeStamp: 700 }, rows), rows[2])
  assert.equal(input.match({ key: 'c', timeStamp: 1400 }, rows), rows[3])
  input.reset()
  assert.equal(input.match({ key: 'A', timeStamp: 1500 }, rows.toReversed()), rows[3])
})

test('a miss leaves the selection alone and a one-second pause starts a new prefix', () => {
  const input = new FileTypeAhead()
  input.match({ key: 'a', timeStamp: 0 }, rows)
  assert.equal(input.match({ key: 'x', timeStamp: 100 }, rows), undefined)
  assert.equal(input.match({ key: 'b', timeStamp: 1100 }, rows), rows[4])
})

test('holding a key and pressing Shift do not add characters or interrupt typing', () => {
  const input = new FileTypeAhead()
  input.match({ key: 'a', timeStamp: 0 }, rows)
  assert.equal(input.match({ key: 'a', repeat: true, timeStamp: 100 }, rows), undefined)
  assert.equal(input.match({ key: 'Shift', timeStamp: 200 }, rows), undefined)
  assert.equal(input.match({ key: 'B', shiftKey: true, timeStamp: 300 }, rows), rows[2])
})

test('shortcuts, navigation and an empty folder end the previous prefix', () => {
  const input = new FileTypeAhead()
  for (const event of [
    { key: 'b', metaKey: true },
    { key: 'b', ctrlKey: true },
    { key: 'b', altKey: true },
    { key: ' ' },
    { key: 'ArrowUp' },
    { key: 'Escape' },
  ]) {
    input.reset()
    input.match({ key: 'a', timeStamp: 0 }, rows)
    assert.equal(input.match({ ...event, timeStamp: 100 }, rows), undefined)
    assert.equal(input.match({ key: 'b', timeStamp: 200 }, rows), rows[4])
  }
  assert.equal(input.match({ key: 'a', timeStamp: 300 }, []), undefined)
  assert.equal(input.match({ key: 'a', timeStamp: 400 }, rows), rows[1])
})
