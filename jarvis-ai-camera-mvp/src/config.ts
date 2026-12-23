// Locked grill decisions (23 Dec 2026) — change product tuning here only.
export const CONFIG = {
  primaryUseCase: 'solo-talking-head' as const, // cafe/food second
  defaultFacing: 'back' as const,
  scoreThreshold: 85, // strict
  stableMs: 1000,
  countdownSeconds: 3,
  voiceLanguage: 'en-IN',
  voiceThrottleMs: 3500,
  defaultAperture: 2.8,
  apertureStops: [1.4, 2, 2.8, 4, 5.6, 8, 11, 16],
  videoTimerOptions: [0, 30, 60, 90], // 0 = manual stop only
  // Talking-head framing targets (fractions of preview)
  faceCenterX: 0.5,
  eyeLineY: 0.32, // upper third
  faceWidthTarget: 0.42, // face width / preview width
  faceWidthMin: 0.3,
  faceWidthMax: 0.58,
  maxHeadTiltDeg: 12,
  maxHorizonDeg: 4,
  maxShake: 0.35, // DeviceMotion acceleration magnitude delta
  autoZoom: true,
  zoomMin: 1,
  zoomMax: 3,
  teleprompterDefaultSpeed: 40, // px/sec
};
export type Mode = 'photo' | 'portrait' | 'video' | 'cinematic';
export type Facing = 'front' | 'back';
