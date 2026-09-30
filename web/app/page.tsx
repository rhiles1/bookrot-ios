import Link from "next/link";
import styles from "./page.module.css";

export default function Home() {
  return (
    <main className={styles.main}>
      <section className={styles.hero}>
        <div className={styles.logo}>bookrot</div>
        <h1 className={styles.headline}>Earn your screen time by reading.</h1>
        <p className={styles.sub}>
          bookrot locks the apps that pull you in — and keeps them shut until
          you&apos;ve read enough to earn the minutes back. Read a few pages,
          unlock a little scroll.
        </p>
        <div className={styles.links}>
          <Link className={styles.primary} href="/privacy">
            Privacy Policy
          </Link>
          <Link className={styles.secondary} href="/terms">
            Terms of Use
          </Link>
          <a className={styles.secondary} href="mailto:bookrot6@gmail.com">
            Support
          </a>
        </div>
      </section>
      <footer className={styles.footer}>
        © {new Date().getFullYear()} bookrot · bookrot6@gmail.com
        <p><Link href="/pedometer/support">Pedometer# support &amp; privacy</Link></p>
      </footer>
    </main>
  );
}
