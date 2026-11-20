// Records each agent step. Saved later to trips.agent_trace_json.

export interface TraceStep {
  agent: string;
  input: string; // short summary
  output: string; // short summary
  startedAt: string; // ISO time
  durationMs: number;
  round: number; // revision round (0 = first pass)
  /** Small readable facts for the app's "how the agents worked" timeline. */
  details?: unknown;
  error?: string;
}

const MAX_SUMMARY = 300;

export function summarize(value: unknown): string {
  const text = typeof value === "string" ? value : JSON.stringify(value) ?? "";
  return text.length > MAX_SUMMARY ? `${text.slice(0, MAX_SUMMARY)}…` : text;
}

export class Trace {
  readonly steps: TraceStep[] = [];

  /** Runs one agent step, timing it and recording input/output summaries. */
  async step<T>(
    agent: string,
    input: unknown,
    run: () => Promise<T>,
    round = 0,
    details?: (out: T) => unknown,
  ): Promise<T> {
    const start = Date.now();
    const base = {
      agent,
      input: summarize(input),
      startedAt: new Date(start).toISOString(),
      round,
    };
    try {
      const out = await run();
      let d: unknown;
      try {
        d = details?.(out);
      } catch {
        d = undefined;
      }
      this.steps.push({
        ...base, output: summarize(out), durationMs: Date.now() - start, ...(d === undefined ? {} : { details: d }),
      });
      return out;
    } catch (e) {
      const error = e instanceof Error ? e.message : String(e);
      this.steps.push({ ...base, output: "", durationMs: Date.now() - start, error });
      throw e;
    }
  }

  toJSON(): TraceStep[] {
    return this.steps;
  }
}
