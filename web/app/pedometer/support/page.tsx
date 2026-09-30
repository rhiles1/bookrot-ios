import type { Metadata } from "next";
import PedometerContentPage from "../content-page";

export const metadata: Metadata = {
  title: "Support — Pedometer#",
  description: "Get help with Pedometer# step counting, goals, history, account deletion, and privacy.",
  alternates: { canonical: "https://bookrot-six.vercel.app/pedometer/support" },
};

export default function Page() {
  return <PedometerContentPage slug="support" />;
}
