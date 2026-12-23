import type { Metadata } from 'next';
import './globals.css';
export const metadata: Metadata = { title: 'SANDIKALE Financial Management', description: 'Sistem manajemen keuangan SANDIKALE' };
export default function RootLayout({ children }: Readonly<{ children: React.ReactNode }>) { return <html lang="id"><body>{children}</body></html>; }
