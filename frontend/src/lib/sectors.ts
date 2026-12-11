/** Buckets that are not a sector: unclassified fair value and the unmapped remainder. */
const NON_SECTOR_LABELS = new Set(['Unknown', 'Other']);

/**
 * Share of total holdings held by the five largest named sectors, in percent.
 * 'Unknown' and 'Other' are never counted among the five, but they stay in the
 * denominator, so the figure equals the sum of the five legend percentages.
 */
export function top5SectorShare(items: { label: string; pct: number }[]): number {
  const total = items.reduce((s, x) => s + x.pct, 0);
  if (total <= 0) return 0;
  const top5 = items
    .filter((x) => !NON_SECTOR_LABELS.has(x.label))
    .sort((a, b) => b.pct - a.pct)
    .slice(0, 5)
    .reduce((s, x) => s + x.pct, 0);
  return (top5 / total) * 100;
}
