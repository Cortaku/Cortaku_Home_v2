// JumpBot's head as a 16px pixel logo: the sprite's head, pixel for pixel (tools/brand/robot-head.mjs), on the
// accent tile. Keep in step with src/app/icon.svg.
export default function Logo({ className }: { className?: string }) {
  return (
    <svg viewBox="0 0 16 16" shapeRendering="crispEdges" className={className} aria-hidden="true">
      <rect width="16" height="16" rx="3" fill="var(--accent)" />
      <rect x="3" y="3" width="3" height="1" fill="#222034" />
      <rect x="6" y="4" width="1" height="1" fill="#222034" />
      <rect x="3" y="5" width="10" height="8" fill="#222034" />
      <rect x="2" y="6" width="12" height="6" fill="#222034" />
      <rect x="5" y="6" width="8" height="6" fill="#847e87" />
      <rect x="3" y="6" width="2" height="6" fill="#696a6a" />
      <rect x="6" y="7" width="6" height="4" fill="#879da9" />
      <rect x="6" y="8" width="5" height="3" fill="#9badb7" />
      <rect x="7" y="8" width="1" height="1" fill="#222034" />
      <rect x="10" y="8" width="1" height="1" fill="#222034" />
      <rect x="8" y="9" width="2" height="1" fill="#222034" />
    </svg>
  );
}
