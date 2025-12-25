import { Link, Route, Routes } from "react-router-dom";
import Home from "../pages/Home";

export default function App() {
  return (
    <div className="min-h-screen">
      <header className="border-b">
        <div className="mx-auto max-w-5xl px-4 py-3 flex items-center gap-4">
          <div className="font-semibold">AIPM</div>
          <nav className="text-sm flex gap-3">
            <Link className="hover:underline" to="/">Home</Link>
          </nav>
          <div className="ml-auto text-xs opacity-70">WEB:2000 · API:7000</div>
        </div>
      </header>
      <main className="mx-auto max-w-5xl px-4 py-6">
        <Routes>
          <Route path="/" element={<Home />} />
        </Routes>
      </main>
    </div>
  );
}
