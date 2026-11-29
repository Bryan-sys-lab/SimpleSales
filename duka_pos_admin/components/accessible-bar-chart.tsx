type ChartDatum = { label: string; value: number };

type AccessibleBarChartProps = {
  title: string;
  description: string;
  data: ChartDatum[];
  formatValue?: (value: number) => string;
};

export function AccessibleBarChart({
  title,
  description,
  data,
  formatValue = (value) => value.toLocaleString(),
}: AccessibleBarChartProps) {
  const maximum = Math.max(1, ...data.map((datum) => datum.value));

  return (
    <figure className="card min-w-0 p-4 sm:p-5">
      <figcaption className="mb-4">
        <h2 className="text-sm font-semibold text-base-900">{title}</h2>
        <p className="mt-1 text-xs text-base-500">{description}</p>
      </figcaption>
      {data.length === 0 ? (
        <p className="text-sm text-base-500">No data available for this view.</p>
      ) : (
        <ol className="space-y-3">
          {data.map((datum) => (
            <li key={datum.label} className="min-w-0">
              <div className="mb-1 flex min-w-0 items-center justify-between gap-3 text-xs">
                <span className="truncate text-base-700">{datum.label}</span>
                <span className="shrink-0 font-mono tabular-nums text-base-900">{formatValue(datum.value)}</span>
              </div>
              <div className="h-2 overflow-hidden rounded-full bg-base-100" aria-hidden="true">
                <span className="chart-bar-fill block h-full rounded-full bg-accent-600" style={{ width: `${Math.max(0, (datum.value / maximum) * 100)}%` }} />
              </div>
            </li>
          ))}
        </ol>
      )}
      <details className="mt-4 border-t border-base-100 pt-3">
        <summary className="min-h-11 cursor-pointer py-2 text-sm font-medium text-accent-800">View data as a table</summary>
        <div className="table-wrap mt-2">
          <table className="table min-w-[20rem]">
            <caption className="sr-only">{title} data</caption>
            <thead>
              <tr><th scope="col" className="text-left">Category</th><th scope="col" className="text-right">Value</th></tr>
            </thead>
            <tbody>
              {data.map((datum) => (
                <tr key={datum.label}>
                  <th scope="row" className="text-left font-medium">{datum.label}</th>
                  <td className="text-right tabular-nums">{formatValue(datum.value)}</td>
                </tr>
              ))}
            </tbody>
          </table>
        </div>
      </details>
    </figure>
  );
}
