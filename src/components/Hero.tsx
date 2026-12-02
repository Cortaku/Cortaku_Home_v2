'use client';

import { useEffect, useRef } from 'react';
import { ChevronLeft, ChevronRight, Play, Trophy } from 'lucide-react';
import { useArcade } from './ArcadeProvider';
import Petals from './Petals';
import Mascot from './Mascot';
import FallenLantern from './FallenLantern';
import { SCENE_COUNT, SCENE_NAMES, TAGLINE } from '@/lib/site';
import { Backdrop } from '@/game/backdrop';
import { markSceneSeen } from '@/game/profile';

export default function Hero() {
  const { isOpen, openGame, scores, scoreState, scene, nextScene, prevScene, fallenLantern } = useArcade();
  const sceneRef = useRef<HTMLDivElement>(null);
  const canvasRef = useRef<HTMLCanvasElement>(null);
  const backdropRef = useRef<Backdrop | null>(null);

  // The moving scene is one canvas (see backdrop.ts for why). The road is CSS, coloured from each scene's
  // ground as that scene starts to show.
  useEffect(() => {
    const canvas = canvasRef.current;
    const el = sceneRef.current;
    if (!canvas || !el) return;
    // The title and tagline, which the sun and the far landmark keep out from behind.
    const keepClear = () => {
      const hero = el.closest('.hero');
      const boxes = [hero?.querySelector('.wordmark'), hero?.querySelector('.tagline')]
        .filter((node): node is Element => !!node)
        .map((node) => node.getBoundingClientRect());
      if (!boxes.length) return null;
      const left = Math.min(...boxes.map((b) => b.left)), right = Math.max(...boxes.map((b) => b.right));
      const top = Math.min(...boxes.map((b) => b.top)), bottom = Math.max(...boxes.map((b) => b.bottom));
      return new DOMRect(left, top, right - left, bottom - top);
    };
    const backdrop = new Backdrop(canvas, (road, set) => {
      for (const [time, palette] of Object.entries(road)) {
        for (const [name, colour] of Object.entries(palette)) el.style.setProperty(`--road-${name}-${time}`, colour);
      }
      // Counted for Voyager only once its art is actually showing, not when a fast click skips past it.
      markSceneSeen(SCENE_NAMES[set], Object.values(SCENE_NAMES));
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

  const top = scores[0];

  return (
    <section id="top" className="hero">
      <div
        ref={sceneRef}
        className="scene"
        style={{ viewTransitionName: isOpen ? 'none' : 'arcade' }}
        aria-hidden="true"
      >
        <canvas ref={canvasRef} className="scene-canvas" />
        <div className="scene-ground" />
      </div>

      <Petals paused={isOpen} />
      <Mascot paused={isOpen} />
      {fallenLantern && <FallenLantern from={fallenLantern} />}

      <div className="hero-copy">
        <h1 className="wordmark">Cortaku</h1>
        <p className="tagline">{TAGLINE}</p>

        <div className="hero-actions">
          <button type="button" className="btn-arcade" onClick={openGame}>
            <Play className="size-5 fill-current" aria-hidden="true" />
            Play
          </button>
          <a href="#arcade" className="chip">
            <Trophy className="size-4" aria-hidden="true" />
            {scoreState === 'ready' && top ? (
              <span>
                Score to beat: <strong>{top.score.toLocaleString()}</strong> by {top.player_name}
              </span>
            ) : (
              <span>High scores</span>
            )}
          </a>
        </div>
        <p className="hero-hint">
          <kbd>Space</kbd> to start and jump
        </p>
      </div>

      {/* The pill is pinned at its right edge and both arrows sit together there, so a longer or shorter name
          only grows the pill leftward and the arrows never move under a clicking pointer. */}
      <div className="scene-switch" role="group" aria-label="Background scene">
        <span className="scene-name" aria-live="polite">
          <span className="scene-title">{SCENE_NAMES[scene]}</span> <span className="scene-count">{scene}/{SCENE_COUNT}</span>
        </span>
        <span className="scene-steps">
          <button type="button" className="scene-step" onClick={prevScene} aria-label="Previous background scene">
            <ChevronLeft className="size-4" aria-hidden="true" />
          </button>
          <button type="button" className="scene-step" onClick={nextScene} aria-label="Next background scene">
            <ChevronRight className="size-4" aria-hidden="true" />
          </button>
        </span>
      </div>
    </section>
  );
}
