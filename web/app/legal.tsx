import fs from "node:fs";
import path from "node:path";
import Link from "next/link";
import ReactMarkdown from "react-markdown";
import remarkGfm from "remark-gfm";
import styles from "./legal.module.css";

/// Reads a markdown file from `web/content` and renders it as a styled legal
/// page. Used by both /privacy and /terms so they stay consistent.
export default function LegalPage({ slug }: { slug: "privacy" | "terms" }) {
  const file = path.join(process.cwd(), "content", `${slug}.md`);
  const markdown = fs.readFileSync(file, "utf8");

  return (
    <main className={styles.wrap}>
      <header className={styles.topbar}>
        <Link href="/" className={styles.brand}>
          bookrot
        </Link>
        <nav className={styles.nav}>
          <Link href="/privacy">Privacy</Link>
          <Link href="/terms">Terms</Link>
        </nav>
      </header>
      <article className={styles.prose}>
        <ReactMarkdown remarkPlugins={[remarkGfm]}>{markdown}</ReactMarkdown>
      </article>
      <footer className={styles.footer}>
        <span>© {new Date().getFullYear()} bookrot</span>
        <a href="mailto:support@bookrot.app">support@bookrot.app</a>
      </footer>
    </main>
  );
}
