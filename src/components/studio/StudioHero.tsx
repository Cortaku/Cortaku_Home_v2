'use client';

import { useEffect, useRef } from 'react';
import { ArrowDown, ChevronLeft, ChevronRight, Mail } from 'lucide-react';
import { useArcade } from '@/components/ArcadeProvider';
import { COMPANY, SCENE_COUNT, SCENE_NAMES, STUDIO_REGION, STUDIO_TAGLINE } from '@/lib/site';
import { Backdrop } from '@/game/backdrop';

/** How long each scene shows before the hero moves on to the next. */
const SCENE_SECONDS = 9;

/**
 * The company hero: the studio's name over the moving pixel-art scenes from JumpBot, which step through all
 * twenty locations on their own (unless the visitor prefers reduced motion) as a showcase of the art.
 */
export default function StudioHero() {
  const { isOpen, scene, nextScene, prevScene } = useArcade();
  const sceneRef = useRef<HTMLDivElement>(null);
  const canvasRef = useRef<HTMLCanvasElement>(null);
  const backdropRef = useRef<Backdrop | null>(null);

  useEffect(() => {
    const canvas = canvasRef.current;
    const el = sceneRef.current;
    if (!canvas || !el) return;
    // The title and tagline, which the sun and the far landmark keep out from behind.
    const keepClear = () => {
      const hero = el.closest('.hero');
      const boxes = [hero?.querySelector('.studio-wordmark'), hero?.querySelector('.tagline')]
        .filter((node): node is Element => !!node)
        .map((node) => node.getBoundingClientRect());
      if (!boxes.length) return null;
      const left = Math.min(...boxes.map((b) => b.left)), right = Math.max(...boxes.map((b) => b.right));
      const top = Math.min(...boxes.map((b) => b.top)), bottom = Math.max(...boxes.map((b) => b.bottom));
      return new DOMRect(left, top, right - left, bottom - top);
    };
    const backdrop = new Backdrop(canvas, (road) => {
      for (const [time, palette] of Object.entries(road)) {
        for (const [name, colour] of Object.entries(palette)) el.style.setProperty(`--road-${name}-${time}`, colour);
      }
    }, keepClear);
    backdropRef.current = backdrop;
    return () => {
      backdrop.destroy();
      backdropRef.current = null;
    };
  }, []);

  useEffect(() => {
    backdropRef.current?.setScene(scene);
  }, [scene]);

  // Steps on to the next scene; restarts its count whenever the scene changes, so a click gets a full turn.
  useEffect(() => {
    if (isOpen || window.matchMedia('(prefers-reduced-motion: reduce)').matches) return;
    const timer = setTimeout(nextScene, SCENE_SECONDS * 1000);
    return () => clearTimeout(timer);
  }, [scene, isOpen, nextScene]);

  return (
    <section id="top" className="hero studio-hero">
      <div
        ref={sceneRef}
        className="scene"
        style={{ viewTransitionName: isOpen ? 'none' : 'arcade' }}
        aria-hidden="true"
      >
        <canvas ref={canvasRef} className="scene-canvas" />
        <div className="scene-ground" />
      </div>

      <div className="hero-copy">
        <p className="studio-place">{STUDIO_REGION}</p>
        <h1 className="studio-wordmark">{COMPANY.name}</h1>
        <p className="tagline">{STUDIO_TAGLINE}</p>
        <div className="hero-actions">
          <a href="#games" className="btn-arcade">
            <ArrowDown className="size-5" aria-hidden="true" />
            Our games
          </a>
          <a href="#contact" className="chip">
            <Mail className="size-4" aria-hidden="true" />
            <span>Contact us</span>
          </a>
        </div>
      </div>

      <div className="scene-switch" role="group" aria-label="Scenes from JumpBot">
        <span className="scene-name" aria-live="polite">
          <span className="scene-title">{SCENE_NAMES[scene]}</span> <span className="scene-count">{scene}/{SCENE_COUNT}</span>
        </span>
        <span className="scene-steps">
          <button type="button" className="scene-step" onClick={prevScene} aria-label="Previous scene">
            <ChevronLeft className="size-4" aria-hidden="true" />
          </button>
          <button type="button" className="scene-step" onClick={nextScene} aria-label="Next scene">
            <ChevronRight className="size-4" aria-hidden="true" />
          </button>
        </span>
      </div>
    </section>
  );
}
