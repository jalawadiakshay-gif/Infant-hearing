import type { NextConfig } from "next";

// Sent with every page and API response. The dashboard shows children's
// health records, so it must not be framed by other sites (clickjacking),
// leak full URLs to other sites, or get camera / microphone / location access.
const securityHeaders = [
  { key: "X-Frame-Options", value: "SAMEORIGIN" },
  { key: "Content-Security-Policy", value: "frame-ancestors 'self'" },
  { key: "X-Content-Type-Options", value: "nosniff" },
  { key: "Referrer-Policy", value: "strict-origin-when-cross-origin" },
  { key: "Permissions-Policy", value: "camera=(), microphone=(), geolocation=(), browsing-topics=()" },
  { key: "Strict-Transport-Security", value: "max-age=63072000; includeSubDomains" },
];

const nextConfig: NextConfig = {
  poweredByHeader: false,
  async headers() {
    return [
      { source: "/:path*", headers: securityHeaders },
      // API answers hold health records: never store them in a browser or proxy cache.
      { source: "/api/:path*", headers: [{ key: "Cache-Control", value: "no-store" }] },
    ];
  },
  images: {
    remotePatterns: [
      { protocol: "https", hostname: "firebasestorage.googleapis.com" },
      { protocol: "https", hostname: "infant-hearing-app.firebasestorage.app" },
      { protocol: "https", hostname: "lh3.googleusercontent.com" },
    ],
  },
  serverExternalPackages: ["firebase-admin"],
  experimental: {
    // Use worker threads for Turbopack CSS processing (Windows compatibility)
    turbopackPluginRuntimeStrategy: "workerThreads",
  },
};

export default nextConfig;
