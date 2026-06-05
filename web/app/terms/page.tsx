import type { Metadata } from "next";
import LegalPage from "../legal";

export const metadata: Metadata = {
  title: "Terms of Use — bookrot",
  description: "The terms that govern your use of bookrot.",
};

export default function Page() {
  return <LegalPage slug="terms" />;
}
