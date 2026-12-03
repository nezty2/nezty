import { ChevronDown } from "lucide-react";
import type { ReactNode } from "react";

export function DetailsPanel({ title, children }: { title: string; children: ReactNode }) {
  return (
    <details className="card group">
      <summary className="flex cursor-pointer list-none items-center justify-between gap-4 rounded-lg px-5 py-4 text-sm font-semibold focus-visible:outline-accent [&::-webkit-details-marker]:hidden">
        {title}
        <ChevronDown aria-hidden="true" className="h-4 w-4 shrink-0 text-ink-3 group-open:rotate-180" />
      </summary>
      <div className="mx-5 border-t border-line pb-4">{children}</div>
    </details>
  );
}
