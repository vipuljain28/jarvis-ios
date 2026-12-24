import { requireNativeModule, requireNativeView as requireNativeViewManager } from 'expo';
import type { ComponentType, RefObject } from 'react';
import type { ViewProps } from 'react-native';

export interface JarvisNativeCameraRef {
  capturePortrait: () => Promise<string>;
  startCinematic: () => Promise<boolean>;
  stopCinematic: () => Promise<string>;
}
export interface JarvisNativeCameraProps extends ViewProps {
  mode: 'portrait' | 'cinematic';
  facing: 'front' | 'back';
  aperture: number;
  active: boolean;
  ref?: RefObject<JarvisNativeCameraRef | null>;
}

let NativeView: ComponentType<JarvisNativeCameraProps> | null = null;
let NativeModule: { getCapabilities: () => Promise<Record<string, boolean>> } | null = null;
try {
  NativeView = requireNativeViewManager('JarvisNativeCamera');
} catch {
  NativeView = null;
}
try {
  NativeModule = requireNativeModule('JarvisNativeCamera');
} catch {
  NativeModule = null;
}

export const JarvisNativeCameraView = NativeView;
export async function getNativeCapabilities(): Promise<Record<string, boolean>> {
  if (!NativeModule) return { available: false, cinematic: false, portrait: false };
  try {
    return await NativeModule.getCapabilities();
  } catch {
    return { available: false, cinematic: false, portrait: false };
  }
}
