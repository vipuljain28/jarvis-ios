import { CONFIG } from './config';

export interface FaceInfo {
  x: number; y: number; width: number; height: number; // preview points
  pitchAngle: number; rollAngle: number; yawAngle: number;
  leftEyeOpenProbability?: number; rightEyeOpenProbability?: number;
}
export interface SensorInfo { horizonDeg: number; tiltDeg: number; shake: number; }
export interface CoachResult { score: number; instruction: string; ready: boolean; zoomDelta: number; }

const clamp = (v: number, a = 0, b = 100) => Math.max(a, Math.min(b, v));

export function evaluateFrame(
  face: FaceInfo | null,
  view: { width: number; height: number },
  sensors: SensorInfo,
): CoachResult {
  if (!face || view.width === 0) {
    return { score: 0, instruction: 'Face not visible. Step into frame.', ready: false, zoomDelta: 0 };
  }
  const cx = (face.x + face.width / 2) / view.width;
  const eyeY = (face.y + face.height * 0.38) / view.height;
  const faceW = face.width / view.width;

  const centerScore = clamp(100 - Math.abs(cx - CONFIG.faceCenterX) * 320);
  const eyeScore = clamp(100 - Math.abs(eyeY - CONFIG.eyeLineY) * 300);
  const sizeScore = faceW >= CONFIG.faceWidthMin && faceW <= CONFIG.faceWidthMax
    ? clamp(100 - Math.abs(faceW - CONFIG.faceWidthTarget) * 220)
    : clamp(55 - Math.abs(faceW - CONFIG.faceWidthTarget) * 220);
  const headScore = clamp(100
    - Math.max(0, Math.abs(face.rollAngle) - 4) * 4
    - Math.max(0, Math.abs(face.yawAngle) - 10) * 2.5
    - Math.max(0, Math.abs(face.pitchAngle) - 10) * 2.5);
  const horizonScore = clamp(100 - Math.max(0, Math.abs(sensors.horizonDeg) - 1.5) * 14);
  const shakeScore = clamp(100 - Math.max(0, sensors.shake - 0.08) * 260);

  const score = Math.round(
    centerScore * 0.24 + eyeScore * 0.2 + sizeScore * 0.2 +
    headScore * 0.14 + horizonScore * 0.12 + shakeScore * 0.1,
  );

  // One instruction at a time, priority order from the plan.
  let instruction = 'Perfect. Hold still.';
  if (Math.abs(sensors.horizonDeg) > CONFIG.maxHorizonDeg) instruction = 'Straighten the phone.';
  else if (sensors.tiltDeg > 18) instruction = 'Phone down a little.';
  else if (sensors.tiltDeg < -18) instruction = 'Phone up a little.';
  else if (cx < CONFIG.faceCenterX - 0.07) instruction = 'Move right.';
  else if (cx > CONFIG.faceCenterX + 0.07) instruction = 'Move left.';
  else if (eyeY > CONFIG.eyeLineY + 0.08) instruction = 'Move up in frame.';
  else if (eyeY < CONFIG.eyeLineY - 0.08) instruction = 'Move down in frame.';
  else if (faceW < CONFIG.faceWidthMin) instruction = 'Come closer.';
  else if (faceW > CONFIG.faceWidthMax) instruction = 'Move back a little.';
  else if (Math.abs(face.rollAngle) > CONFIG.maxHeadTiltDeg) instruction = 'Straighten your head.';
  else if (Math.abs(face.yawAngle) > 22) instruction = 'Look at the camera.';
  else if (sensors.shake > CONFIG.maxShake) instruction = 'Hold steady.';

  const zoomDelta = CONFIG.autoZoom
    ? Math.max(-0.08, Math.min(0.08, (CONFIG.faceWidthTarget - faceW) * 0.35))
    : 0;

  return { score, instruction, ready: score >= CONFIG.scoreThreshold, zoomDelta };
}
