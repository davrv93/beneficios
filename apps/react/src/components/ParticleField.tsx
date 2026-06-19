import { useEffect, useRef } from 'react';

interface ParticleFieldProps {
  /** Color base de las partículas, en formato "r, g, b" (sin rgba()). */
  colorRgb?: string;
  cantidad?: number;
}

/**
 * Campo de partículas ambientales en <canvas>, inspirado en los fondos
 * de keynote (puntos de luz flotando lentamente con profundidad y un
 * parallax sutil al mover el mouse). Pensado como fondo decorativo
 * detrás de contenido con z-index superior, nunca como elemento
 * interactivo en sí mismo (pointer-events: none).
 *
 * Respeta prefers-reduced-motion: si está activo, dibuja las partículas
 * una sola vez, estáticas, sin loop de animación.
 */
export default function ParticleField({ colorRgb = '255, 255, 255', cantidad = 70 }: ParticleFieldProps) {
  const canvasRef = useRef<HTMLCanvasElement>(null);

  useEffect(() => {
    const canvas = canvasRef.current;
    if (!canvas) return;
    const ctx = canvas.getContext('2d');
    if (!ctx) return;

    const prefiereMenosMovimiento = window.matchMedia('(prefers-reduced-motion: reduce)').matches;

    let ancho = 0;
    let alto = 0;
    let dpr = Math.min(window.devicePixelRatio || 1, 2);
    let mouseX = 0;
    let mouseY = 0;
    let objetivoMouseX = 0;
    let objetivoMouseY = 0;

    interface Particula {
      x: number;
      y: number;
      radio: number;
      profundidad: number; // 0 (lejos, tenue) a 1 (cerca, brillante)
      velocidadX: number;
      velocidadY: number;
      fase: number; // para el parpadeo
      velocidadFase: number;
    }

    let particulas: Particula[] = [];

    function crearParticulas() {
      particulas = Array.from({ length: cantidad }, () => {
        const profundidad = Math.random();
        return {
          x: Math.random() * ancho,
          y: Math.random() * alto,
          radio: 0.6 + profundidad * 1.8,
          profundidad,
          velocidadX: (Math.random() - 0.5) * (0.06 + profundidad * 0.1),
          velocidadY: -0.04 - profundidad * 0.09,
          fase: Math.random() * Math.PI * 2,
          velocidadFase: 0.004 + Math.random() * 0.008,
        };
      });
    }

    function ajustarTamano() {
      const rect = canvas!.getBoundingClientRect();
      ancho = rect.width;
      alto = rect.height;
      canvas!.width = ancho * dpr;
      canvas!.height = alto * dpr;
      ctx!.setTransform(dpr, 0, 0, dpr, 0, 0);
      crearParticulas();
    }

    function dibujarFrame() {
      ctx!.clearRect(0, 0, ancho, alto);

      // Parallax suave: el campo entero se desplaza un poco hacia el
      // mouse, más en las partículas "cercanas" (profundidad alta).
      mouseX += (objetivoMouseX - mouseX) * 0.04;
      mouseY += (objetivoMouseY - mouseY) * 0.04;

      for (const p of particulas) {
        if (!prefiereMenosMovimiento) {
          p.x += p.velocidadX;
          p.y += p.velocidadY;
          p.fase += p.velocidadFase;

          if (p.y < -10) {
            p.y = alto + 10;
            p.x = Math.random() * ancho;
          }
          if (p.x < -10) p.x = ancho + 10;
          if (p.x > ancho + 10) p.x = -10;
        }

        const parpadeo = 0.55 + Math.sin(p.fase) * 0.45;
        const opacidad = (0.15 + p.profundidad * 0.55) * parpadeo;
        const desplazamientoX = mouseX * (8 + p.profundidad * 22);
        const desplazamientoY = mouseY * (8 + p.profundidad * 22);

        ctx!.beginPath();
        ctx!.arc(p.x + desplazamientoX, p.y + desplazamientoY, p.radio, 0, Math.PI * 2);
        ctx!.fillStyle = `rgba(${colorRgb}, ${opacidad.toFixed(3)})`;
        ctx!.fill();
      }

      // Conexiones tenues entre partículas cercanas (efecto de
      // constelación, muy sutil, solo entre puntos "cercanos").
      for (let i = 0; i < particulas.length; i++) {
        const a = particulas[i];
        if (a.profundidad < 0.55) continue;
        for (let j = i + 1; j < particulas.length; j++) {
          const b = particulas[j];
          if (b.profundidad < 0.55) continue;
          const dx = a.x - b.x;
          const dy = a.y - b.y;
          const distancia = Math.sqrt(dx * dx + dy * dy);
          if (distancia < 110) {
            const opacidadLinea = (1 - distancia / 110) * 0.12 * Math.min(a.profundidad, b.profundidad);
            ctx!.beginPath();
            ctx!.moveTo(a.x + mouseX * 18, a.y + mouseY * 18);
            ctx!.lineTo(b.x + mouseX * 18, b.y + mouseY * 18);
            ctx!.strokeStyle = `rgba(${colorRgb}, ${opacidadLinea.toFixed(3)})`;
            ctx!.lineWidth = 0.6;
            ctx!.stroke();
          }
        }
      }
    }

    let idAnimacion = 0;
    function loop() {
      dibujarFrame();
      idAnimacion = requestAnimationFrame(loop);
    }

    function manejarMouseMove(e: MouseEvent) {
      const rect = canvas!.getBoundingClientRect();
      objetivoMouseX = ((e.clientX - rect.left) / rect.width - 0.5) * 2;
      objetivoMouseY = ((e.clientY - rect.top) / rect.height - 0.5) * 2;
    }

    ajustarTamano();
    window.addEventListener('resize', ajustarTamano);
    canvas.addEventListener('mousemove', manejarMouseMove);

    if (prefiereMenosMovimiento) {
      dibujarFrame();
    } else {
      loop();
    }

    return () => {
      window.removeEventListener('resize', ajustarTamano);
      canvas.removeEventListener('mousemove', manejarMouseMove);
      cancelAnimationFrame(idAnimacion);
    };
  }, [colorRgb, cantidad]);

  return (
    <canvas
      ref={canvasRef}
      aria-hidden="true"
      style={{
        position: 'absolute',
        inset: 0,
        width: '100%',
        height: '100%',
        pointerEvents: 'none',
      }}
    />
  );
}
