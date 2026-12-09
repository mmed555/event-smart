import path from "node:path";

/**
 * Absolute path to the central backend docs tree: `<repo>/docs/backend`.
 * Scripts run with cwd = `backend/`, so this resolves via `../docs/backend`.
 */
export const DOCS_ROOT = path.resolve(process.cwd(), "../docs/backend");

/** Join one or more segments under {@link DOCS_ROOT}. */
export function docsPath(...segments: string[]): string {
  return path.join(DOCS_ROOT, ...segments);
}
