import { describe, expect, it } from 'vitest';
import { collectCursorPages, COMMERCIAL_READ_PAGE_SIZE } from '../lib/commercial_pagination';

describe('commercial contribution pagination', () => {
  it('collects every cursor page without truncating later records', async () => {
    const source = Array.from({ length: COMMERCIAL_READ_PAGE_SIZE * 2 + 17 }, (_, index) => ({
      recordId: `record-${index}`,
    }));
    const cursors: Array<string | undefined> = [];

    const result = await collectCursorPages(async (cursor, limit) => {
      cursors.push(cursor);
      const start = cursor === undefined
        ? 0
        : source.findIndex((row) => row.recordId === cursor) + 1;
      return source.slice(start, start + limit);
    });

    expect(result).toEqual(source);
    expect(cursors).toEqual([undefined, 'record-499', 'record-999']);
  });

  it('fails explicitly if a full page does not advance its cursor', async () => {
    const page = Array.from({ length: COMMERCIAL_READ_PAGE_SIZE }, (_, index) => ({
      recordId: `record-${index}`,
    }));

    await expect(collectCursorPages(async () => page)).rejects.toThrow(
      'Commercial contribution pagination did not advance',
    );
  });
});
