import type { Metadata } from "next";
import "./globals.css";

export const metadata: Metadata = {
  title: "bookrot — earn your screen time by reading",
  description:
    "bookrot locks your distracting apps until you earn screen time by reading public-domain books.",
};

export default function RootLayout({
  children,
}: Readonly<{ children: React.ReactNode }>) {
  return (
    <html lang="en">
      <body>{children}</body>
    </html>
  );
}
