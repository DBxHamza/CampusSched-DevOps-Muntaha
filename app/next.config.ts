import type { NextConfig } from "next";

const nextConfig: NextConfig = {
  // Container deployment: emit a minimal server.
  output: "standalone",
};

export default nextConfig;
