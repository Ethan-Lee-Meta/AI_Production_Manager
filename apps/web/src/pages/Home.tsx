export default function Home() {
  return (
    <div className="space-y-3">
      <h1 className="text-xl font-semibold">AIPM – Bootstrap OK</h1>
      <p className="text-sm opacity-80">
        Minimal UI shell. Next steps will add domain pages and typed API client generation.
      </p>
      <div className="rounded-lg border p-4 text-sm">
        <div className="font-medium mb-2">Smoke checklist</div>
        <ul className="list-disc pl-5 space-y-1">
          <li>API: GET /health returns {"{ ok: true }"}</li>
          <li>WEB: loads this page</li>
        </ul>
      </div>
    </div>
  );
}
