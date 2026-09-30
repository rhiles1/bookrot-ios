import type { Metadata } from "next";
import PedometerContentPage from "../content-page";

export const metadata: Metadata = {
  title: "Privacy Policy — Pedometer#",
  description: "How Pedometer# handles step history, optional accounts, private group sharing, and privacy requests.",
  alternates: { canonical: "https://bookrot-six.vercel.app/pedometer/privacy" },
};

export default function Page() {
  return <PedometerContentPage slug="privacy" />;
}
