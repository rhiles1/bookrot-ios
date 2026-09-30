import fs from "node:fs";
import path from "node:path";
import Link from "next/link";
import ReactMarkdown from "react-markdown";
import remarkGfm from "remark-gfm";
import styles from "../legal.module.css";
import pedometerStyles from "./pedometer.module.css";

export default function PedometerContentPage({
  slug,
}: {
  slug: "privacy" | "support";
}) {
  const markdown = fs.readFileSync(
    path.join(process.cwd(), "content", "pedometer", `${slug}.md`),
    "utf8",
  );

  return (
    <main className={styles.wrap}>
      <header className={`${styles.topbar} ${pedometerStyles.topbar}`}>
        <Link href="/pedometer/support" className={styles.brand}>
          Pedometer#
        </Link>
        <nav className={styles.nav} aria-label="Pedometer">
          <Link href="/pedometer/support" aria-current={slug === "support" ? "page" : undefined}>Support</Link>
          <Link href="/pedometer/privacy" aria-current={slug === "privacy" ? "page" : undefined}>Privacy</Link>
        </nav>
      </header>
      <article className={styles.prose}>
        <ReactMarkdown remarkPlugins={[remarkGfm]}>{markdown}</ReactMarkdown>
      </article>
      <footer className={`${styles.footer} ${pedometerStyles.footer}`}>
        <span>© {new Date().getFullYear()} Robert Hiles · Pedometer#</span>
        <a href="mailto:bookrot6@gmail.com">bookrot6@gmail.com</a>
        <Link href="/">bookrot home</Link>
      </footer>
    </main>
  );
}
