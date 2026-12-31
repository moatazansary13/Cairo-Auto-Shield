import test from 'node:test';
import assert from 'node:assert/strict';
import { validPoint } from '../lib/coordinates.js';

test('accepts numeric latitude then longitude without coercion', () => {
  assert.ok(validPoint(-34, 151));
  assert.ok(validPoint(0, -120));
  for (const pair of [[151,-34],[30,181],[null,31],['',31],[20,0],[0,0],
    [false,30],[NaN,31],[30,Infinity],[30]]) {
    assert.equal(validPoint(...pair), false);
  }
});
