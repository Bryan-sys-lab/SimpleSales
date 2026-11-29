export const COMMERCIAL_READ_PAGE_SIZE = 500;

export async function collectCursorPages<T extends { recordId: string }>(
  fetchPage: (cursor: string | undefined, limit: number) => Promise<T[]>,
): Promise<T[]> {
  const rows: T[] = [];
  let cursor: string | undefined;

  while (true) {
    const page = await fetchPage(cursor, COMMERCIAL_READ_PAGE_SIZE);
    rows.push(...page);
    if (page.length < COMMERCIAL_READ_PAGE_SIZE) return rows;

    const nextCursor = page[page.length - 1]?.recordId;
    if (!nextCursor || nextCursor === cursor) {
      throw new Error('Commercial contribution pagination did not advance');
    }
    cursor = nextCursor;
  }
}
