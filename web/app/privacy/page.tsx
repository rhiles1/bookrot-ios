import type { Metadata } from "next";
import LegalPage from "../legal";

export const metadata: Metadata = {
  title: "Privacy Policy — bookrot",
  description: "How bookrot handles your data. Private by default.",
};

export default function Page() {
  return <LegalPage slug="privacy" />;
}
