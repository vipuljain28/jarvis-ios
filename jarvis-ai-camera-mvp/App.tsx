import React, { useCallback, useEffect, useMemo, useRef, useState } from 'react';
import {
  Alert, Pressable, ScrollView, StyleSheet, Text, TextInput, useWindowDimensions, View,
  type ScrollViewInstance,
} from 'react-native';
import * as Haptics from 'expo-haptics';
import * as MediaLibrary from 'expo-media-library';
import { DeviceMotion } from 'expo-sensors';
import * as Speech from 'expo-speech';
import {
  useCameraDevice, useCameraPermission, useMicrophonePermission,
  usePhotoOutput, useVideoOutput, type CameraRef, type Recorder,
} from 'react-native-vision-camera';
import { Camera as FaceCamera, type Face } from 'react-native-vision-camera-face-detector';
import { CONFIG, type Facing, type Mode } from './src/config';
import { evaluateFrame, type FaceInfo, type SensorInfo } from './src/coach';
import {
  JarvisNativeCameraView, getNativeCapabilities, type JarvisNativeCameraRef,
} from './modules/jarvis-native-camera';

const MODES: { id: Mode; label: string }[] = [
  { id: 'photo', label: 'Photo' },
  { id: 'portrait', label: 'Portrait' },
  { id: 'video', label: 'Video' },
  { id: 'cinematic', label: 'Cinematic' },
];

async function saveToPhotos(path: string): Promise<void> {
  const uri = path.startsWith('file://') ? path : `file://${path}`;
  const perm = await MediaLibrary.requestPermissionsAsync(true);
  if (!perm.granted) throw new Error('Photos permission denied');
  await MediaLibrary.saveToLibraryAsync(uri);
}

export default function App() {
  const { width, height } = useWindowDimensions();
  const cameraPerm = useCameraPermission();
  const micPerm = useMicrophonePermission();
  const [mode, setMode] = useState<Mode>('video'); // solo talking-head first
  const [facing, setFacing] = useState<Facing>(CONFIG.defaultFacing);
  const [aperture, setAperture] = useState(CONFIG.defaultAperture);
  const [face, setFace] = useState<FaceInfo | null>(null);
  const [sensors, setSensors] = useState<SensorInfo>({ horizonDeg: 0, tiltDeg: 0, shake: 0 });
  const [zoom, setZoom] = useState(1);
  const [autoCoach, setAutoCoach] = useState(true);
  const [voiceOn, setVoiceOn] = useState(true);
  const [recording, setRecording] = useState(false);
  const [countdown, setCountdown] = useState<number | null>(null);
  const [timerSec, setTimerSec] = useState(0);
  const [status, setStatus] = useState('Point the camera at your face');
  const [nativeCaps, setNativeCaps] = useState<Record<string, boolean>>({});
  const [script, setScript] = useState('');
  const [showScriptEditor, setShowScriptEditor] = useState(false);
  const [prompterSpeed, setPrompterSpeed] = useState(CONFIG.teleprompterDefaultSpeed);

  const device = useCameraDevice(facing);
  const photoOutput = usePhotoOutput();
  const videoOutput = useVideoOutput({ enableAudio: true });
  const cameraRef = useRef<CameraRef>(null);
  const nativeRef = useRef<JarvisNativeCameraRef>(null);
  const recorderRef = useRef<Recorder | null>(null);
  const prompterRef = useRef<ScrollViewInstance>(null);
  const prompterY = useRef(0);
  const lastSpoken = useRef<{ text: string; at: number }>({ text: '', at: 0 });
  const readySince = useRef<number | null>(null);
  const busy = useRef(false);
  const lastAccel = useRef(0);

  const isNativeMode = mode === 'portrait' || mode === 'cinematic';
  const coach = useMemo(
    () => evaluateFrame(face, { width, height }, sensors),
    [face, width, height, sensors],
  );

  useEffect(() => { getNativeCapabilities().then(setNativeCaps); }, []);

  // Sensors: horizon / tilt / shake
  useEffect(() => {
    DeviceMotion.setUpdateInterval(120);
    const sub = DeviceMotion.addListener((d) => {
      const rot = d.rotation;
      const accel = d.accelerationIncludingGravity;
      const mag = accel ? Math.hypot(accel.x, accel.y, accel.z) : 9.81;
      const shake = Math.abs(mag - lastAccel.current);
      lastAccel.current = mag;
      setSensors({
        horizonDeg: rot ? (rot.gamma * 180) / Math.PI : 0,
        tiltDeg: rot ? ((rot.beta * 180) / Math.PI) - 90 : 0,
        shake,
      });
    });
    return () => sub.remove();
  }, []);

  const speak = useCallback((text: string, force = false) => {
    if (!voiceOn && !force) return;
    const now = Date.now();
    if (!force && text === lastSpoken.current.text && now - lastSpoken.current.at < CONFIG.voiceThrottleMs) return;
    if (!force && now - lastSpoken.current.at < 1800) return;
    lastSpoken.current = { text, at: now };
    Speech.stop();
    Speech.speak(text, { language: CONFIG.voiceLanguage, rate: 1.05 });
  }, [voiceOn]);

  // Voice guidance + auto-zoom + auto capture (Photo/Video coach modes)
  useEffect(() => {
    if (isNativeMode || recording || countdown !== null) return;
    setStatus(coach.instruction);
    if (autoCoach) {
      speak(coach.instruction);
      if (coach.zoomDelta !== 0) {
        setZoom((z) => Math.max(CONFIG.zoomMin, Math.min(CONFIG.zoomMax, z + coach.zoomDelta)));
      }
      if (face) {
        cameraRef.current?.focusTo({
          x: face.x + face.width / 2, y: face.y + face.height / 2,
        }).catch(() => undefined);
      }
    }
    if (autoCoach && coach.ready) {
      if (readySince.current === null) readySince.current = Date.now();
      if (Date.now() - readySince.current >= CONFIG.stableMs) {
        readySince.current = null;
        void startCountdownCapture();
      }
    } else {
      readySince.current = null;
    }
    // eslint-disable-next-line react-hooks/exhaustive-deps
  }, [coach, autoCoach, isNativeMode, recording, countdown]);

  // Shake warning during recording
  useEffect(() => {
    if (recording && sensors.shake > CONFIG.maxShake + 0.25) speak('Hold steady');
  }, [recording, sensors.shake, speak]);

  // Teleprompter auto-scroll while recording
  useEffect(() => {
    if (!recording || !script.trim()) return;
    prompterY.current = 0;
    const id = setInterval(() => {
      prompterY.current += prompterSpeed / 10;
      prompterRef.current?.scrollTo({ y: prompterY.current, animated: false });
    }, 100);
    return () => clearInterval(id);
  }, [recording, script, prompterSpeed]);

  const capturePhoto = useCallback(async () => {
    if (busy.current) return;
    busy.current = true;
    try {
      const file = await photoOutput.capturePhotoToFile({ flashMode: 'off' }, {});
      await saveToPhotos(file.filePath);
      await Haptics.notificationAsync(Haptics.NotificationFeedbackType.Success);
      setStatus('Photo saved to Photos');
      speak('Photo saved', true);
    } catch (e) {
      setStatus(`Photo failed: ${String(e)}`);
    } finally {
      busy.current = false;
    }
  }, [photoOutput, speak]);

  const stopVideo = useCallback(async () => {
    try {
      if (mode === 'cinematic') {
        const path = await nativeRef.current?.stopCinematic();
        if (path) await saveToPhotos(path);
        setStatus('Cinematic video saved to Photos');
      } else {
        await recorderRef.current?.stopRecording();
      }
    } catch (e) {
      setStatus(`Stop failed: ${String(e)}`);
    } finally {
      setRecording(false);
      recorderRef.current = null;
    }
  }, [mode]);

  const startVideo = useCallback(async () => {
    if (recording) return;
    try {
      if (mode === 'cinematic') {
        await nativeRef.current?.startCinematic();
      } else {
        const recorder = await videoOutput.createRecorder(
          timerSec > 0 ? { maxDuration: timerSec } : {},
        );
        recorderRef.current = recorder;
        await recorder.startRecording(
          (filePath) => {
            setRecording(false);
            saveToPhotos(filePath)
              .then(() => setStatus('Video saved to Photos'))
              .catch((e) => setStatus(`Save failed: ${String(e)}`));
          },
          (error) => { setRecording(false); setStatus(`Recording error: ${error.message}`); },
        );
      }
      setRecording(true);
      setStatus('Recording…');
      speak('Recording', true);
      if (mode === 'cinematic' && timerSec > 0) {
        setTimeout(() => { void stopVideo(); }, timerSec * 1000);
      }
    } catch (e) {
      setStatus(`Record failed: ${String(e)}`);
    }
  }, [mode, recording, timerSec, videoOutput, speak, stopVideo]);

  const startCountdownCapture = useCallback(async () => {
    if (countdown !== null || recording || busy.current) return;
    for (let n = CONFIG.countdownSeconds; n >= 1; n--) {
      setCountdown(n);
      speak(String(n), true);
      await Haptics.impactAsync(Haptics.ImpactFeedbackStyle.Medium);
      await new Promise((r) => setTimeout(r, 900));
    }
    setCountdown(null);
    if (mode === 'photo') await capturePhoto();
    else if (mode === 'video') await startVideo();
  }, [countdown, recording, mode, capturePhoto, startVideo, speak]);

  const onShutter = useCallback(async () => {
    if (recording) { await stopVideo(); return; }
    if (mode === 'photo') await capturePhoto();
    else if (mode === 'portrait') {
      try {
        const path = await nativeRef.current?.capturePortrait();
        if (path) { await saveToPhotos(path); setStatus('Portrait saved to Photos'); }
      } catch (e) { setStatus(`Portrait failed: ${String(e)}`); }
    } else {
      await startVideo();
    }
  }, [recording, mode, capturePhoto, startVideo, stopVideo]);

  const onFaces = useCallback((faces: Face[]) => {
    const f = faces[0];
    if (!f) { setFace(null); return; }
    setFace({
      x: f.bounds.x, y: f.bounds.y, width: f.bounds.width, height: f.bounds.height,
      pitchAngle: f.pitchAngle, rollAngle: f.rollAngle, yawAngle: f.yawAngle,
      leftEyeOpenProbability: f.leftEyeOpenProbability,
      rightEyeOpenProbability: f.rightEyeOpenProbability,
    });
  }, []);

  if (!cameraPerm.hasPermission || !micPerm.hasPermission) {
    return (
      <View style={styles.permission}>
        <Text style={styles.title}>Jarvis AI Camera</Text>
        <Text style={styles.body}>
          Jarvis coaches your framing on-device (no cloud) and auto-captures when the shot is right.
          It needs camera and microphone permission.
        </Text>
        <Pressable style={styles.bigButton} onPress={async () => {
          await cameraPerm.requestPermission();
          await micPerm.requestPermission();
          await MediaLibrary.requestPermissionsAsync(true);
        }}>
          <Text style={styles.bigButtonText}>Allow camera & microphone</Text>
        </Pressable>
        {!cameraPerm.canRequestPermission && (
          <Text style={styles.body}>Permission was denied earlier — enable Camera for Jarvis in iOS Settings.</Text>
        )}
      </View>
    );
  }

  const cinematicBlocked = mode === 'cinematic' && nativeCaps.available && !nativeCaps.cinematic;

  return (
    <View style={styles.root}>
      {isNativeMode ? (
        JarvisNativeCameraView ? (
          <JarvisNativeCameraView
            ref={nativeRef}
            style={StyleSheet.absoluteFill}
            mode={mode}
            facing={facing}
            aperture={aperture}
            active
          />
        ) : (
          <View style={[StyleSheet.absoluteFill, styles.center]}>
            <Text style={styles.body}>Native Portrait/Cinematic module unavailable in this build.</Text>
          </View>
        )
      ) : device ? (
        <FaceCamera
          ref={cameraRef}
          style={StyleSheet.absoluteFill}
          device={device}
          isActive
          outputs={[photoOutput, videoOutput]}
          zoom={zoom}
          enableNativeTapToFocusGesture
          cameraFacing={facing}
          autoMode
          performanceMode="fast"
          runClassifications
          onFacesDetected={onFaces}
          onError={(e: Error) => setStatus(`Face detection: ${e.message}`)}
        />
      ) : (
        <View style={[StyleSheet.absoluteFill, styles.center]}>
          <Text style={styles.body}>No {facing} camera found.</Text>
        </View>
      )}

      {/* Composition grid (cafe/food + talking-head) */}
      <View pointerEvents="none" style={StyleSheet.absoluteFill}>
        <View style={[styles.gridV, { left: width / 3 }]} />
        <View style={[styles.gridV, { left: (width * 2) / 3 }]} />
        <View style={[styles.gridH, { top: height / 3 }]} />
        <View style={[styles.gridH, { top: (height * 2) / 3 }]} />
        {face && !isNativeMode && (
          <View style={[styles.faceBox, {
            left: face.x, top: face.y, width: face.width, height: face.height,
            borderColor: coach.ready ? '#34d399' : '#fbbf24',
          }]} />
        )}
      </View>

      {/* Top bar: score + status */}
      <View style={styles.topBar}>
        {!isNativeMode && (
          <View style={[styles.score, { backgroundColor: coach.ready ? '#065f46' : '#374151' }]}>
            <Text style={styles.scoreText}>{coach.score}</Text>
          </View>
        )}
        <Text style={styles.status} numberOfLines={2}>
          {cinematicBlocked
            ? 'Cinematic needs iOS 26 and a supported camera (back Dual Wide / front TrueDepth).'
            : status}
        </Text>
        <Pressable style={styles.chip} onPress={() => setFacing(facing === 'back' ? 'front' : 'back')}>
          <Text style={styles.chipText}>{facing === 'back' ? 'Back' : 'Front'}</Text>
        </Pressable>
      </View>

      {countdown !== null && (
        <View pointerEvents="none" style={[StyleSheet.absoluteFill, styles.center]}>
          <Text style={styles.countdown}>{countdown}</Text>
        </View>
      )}

      {/* Teleprompter overlay (not recorded) */}
      {script.trim().length > 0 && (mode === 'video' || mode === 'cinematic') && (
        <View style={styles.prompter} pointerEvents="none">
          <ScrollView ref={prompterRef} showsVerticalScrollIndicator={false}>
            <Text style={styles.prompterText}>{script}</Text>
            <View style={{ height: 160 }} />
          </ScrollView>
        </View>
      )}

      {showScriptEditor && (
        <View style={styles.editor}>
          <Text style={styles.body}>Paste your reel script. It scrolls while recording and is not recorded into the video.</Text>
          <TextInput
            style={styles.input}
            multiline
            value={script}
            onChangeText={setScript}
            placeholder="Paste script here…"
            placeholderTextColor="#9ca3af"
          />
          <View style={styles.row}>
            <Pressable style={styles.chip} onPress={() => setPrompterSpeed(Math.max(10, prompterSpeed - 10))}>
              <Text style={styles.chipText}>Slower</Text>
            </Pressable>
            <Text style={styles.body}>Speed {prompterSpeed}</Text>
            <Pressable style={styles.chip} onPress={() => setPrompterSpeed(prompterSpeed + 10)}>
              <Text style={styles.chipText}>Faster</Text>
            </Pressable>
            <Pressable style={styles.chip} onPress={() => setShowScriptEditor(false)}>
              <Text style={styles.chipText}>Done</Text>
            </Pressable>
          </View>
        </View>
      )}

      {/* Aperture slider: Portrait + Cinematic */}
      {isNativeMode && (
        <View style={styles.apertureBox}>
          <Text style={styles.body}>
            Aperture f/{aperture} {mode === 'cinematic' ? '(real simulated aperture)' : '(baked background blur)'}
          </Text>
          <View style={styles.row}>
            {CONFIG.apertureStops.map((stop) => (
              <Pressable
                key={stop}
                style={[styles.stop, aperture === stop && styles.stopActive]}
                onPress={() => setAperture(stop)}
              >
                <Text style={styles.stopText}>{stop}</Text>
              </Pressable>
            ))}
          </View>
          <Text style={styles.hint}>Lower f = more background blur. iPhone aperture is physically fixed; this is simulated depth of field.</Text>
        </View>
      )}

      {/* Bottom controls */}
      <View style={styles.bottom}>
        <View style={styles.row}>
          {MODES.map((m) => (
            <Pressable
              key={m.id}
              style={[styles.mode, mode === m.id && styles.modeActive]}
              onPress={() => { if (!recording) { setMode(m.id); setFace(null); } }}
            >
              <Text style={styles.modeText}>{m.label}</Text>
            </Pressable>
          ))}
        </View>
        <View style={styles.row}>
          <Pressable style={styles.chip} onPress={() => setAutoCoach(!autoCoach)}>
            <Text style={styles.chipText}>Auto {autoCoach ? 'ON' : 'OFF'}</Text>
          </Pressable>
          <Pressable style={styles.chip} onPress={() => setVoiceOn(!voiceOn)}>
            <Text style={styles.chipText}>Voice {voiceOn ? 'ON' : 'OFF'}</Text>
          </Pressable>
          {(mode === 'video' || mode === 'cinematic') && (
            <>
              <Pressable style={styles.chip} onPress={() => {
                const i = CONFIG.videoTimerOptions.indexOf(timerSec);
                setTimerSec(CONFIG.videoTimerOptions[(i + 1) % CONFIG.videoTimerOptions.length]);
              }}>
                <Text style={styles.chipText}>Timer {timerSec === 0 ? 'Off' : `${timerSec}s`}</Text>
              </Pressable>
              <Pressable style={styles.chip} onPress={() => setShowScriptEditor(true)}>
                <Text style={styles.chipText}>Script</Text>
              </Pressable>
            </>
          )}
          <Pressable style={styles.chip} onPress={() => Alert.alert('Jarvis', 'Solo talking-head first, cafe/food second. Score 85+ stable 1s auto-captures in Photo/Video. Portrait/Cinematic aperture f/1.4–f/16, default f/2.8.')}>
            <Text style={styles.chipText}>?</Text>
          </Pressable>
        </View>
        <Pressable
          style={[styles.shutter, recording && styles.shutterRecording]}
          onPress={() => void onShutter()}
        >
          <Text style={styles.shutterText}>
            {recording ? 'STOP' : mode === 'video' || mode === 'cinematic' ? '● REC' : 'CAPTURE'}
          </Text>
        </Pressable>
      </View>
    </View>
  );
}

const styles = StyleSheet.create({
  root: { flex: 1, backgroundColor: '#000' },
  center: { alignItems: 'center', justifyContent: 'center', padding: 24 },
  permission: { flex: 1, backgroundColor: '#111827', padding: 28, justifyContent: 'center', gap: 18 },
  title: { color: '#fff', fontSize: 30, fontWeight: '700' },
  body: { color: '#e5e7eb', fontSize: 15, lineHeight: 21 },
  hint: { color: '#9ca3af', fontSize: 12 },
  bigButton: { backgroundColor: '#2563eb', borderRadius: 14, padding: 16, alignItems: 'center' },
  bigButtonText: { color: '#fff', fontSize: 17, fontWeight: '600' },
  gridV: { position: 'absolute', top: 0, bottom: 0, width: 1, backgroundColor: 'rgba(255,255,255,0.25)' },
  gridH: { position: 'absolute', left: 0, right: 0, height: 1, backgroundColor: 'rgba(255,255,255,0.25)' },
  faceBox: { position: 'absolute', borderWidth: 3, borderRadius: 12 },
  topBar: {
    position: 'absolute', top: 54, left: 14, right: 14, flexDirection: 'row',
    alignItems: 'center', gap: 10,
  },
  score: { width: 54, height: 54, borderRadius: 27, alignItems: 'center', justifyContent: 'center' },
  scoreText: { color: '#fff', fontSize: 20, fontWeight: '700' },
  status: {
    flex: 1, color: '#fff', fontSize: 16, fontWeight: '600',
    backgroundColor: 'rgba(0,0,0,0.45)', borderRadius: 10, padding: 8, overflow: 'hidden',
  },
  chip: { backgroundColor: 'rgba(31,41,55,0.9)', borderRadius: 999, paddingHorizontal: 12, paddingVertical: 8 },
  chipText: { color: '#fff', fontSize: 13, fontWeight: '600' },
  countdown: { color: '#fff', fontSize: 120, fontWeight: '800', textShadowColor: '#000', textShadowRadius: 12 },
  prompter: {
    position: 'absolute', top: 120, left: 24, right: 24, height: 180,
    backgroundColor: 'rgba(0,0,0,0.55)', borderRadius: 14, padding: 14,
  },
  prompterText: { color: '#fff', fontSize: 26, lineHeight: 36, fontWeight: '600' },
  editor: {
    position: 'absolute', top: 110, left: 16, right: 16, backgroundColor: '#111827',
    borderRadius: 16, padding: 16, gap: 12,
  },
  input: {
    color: '#fff', backgroundColor: '#1f2937', borderRadius: 12, padding: 12,
    minHeight: 140, textAlignVertical: 'top', fontSize: 16,
  },
  apertureBox: {
    position: 'absolute', left: 14, right: 14, bottom: 210, gap: 8,
    backgroundColor: 'rgba(0,0,0,0.55)', borderRadius: 14, padding: 12,
  },
  stop: { flex: 1, alignItems: 'center', paddingVertical: 9, borderRadius: 9, backgroundColor: '#374151' },
  stopActive: { backgroundColor: '#2563eb' },
  stopText: { color: '#fff', fontSize: 13, fontWeight: '700' },
  bottom: { position: 'absolute', left: 12, right: 12, bottom: 34, gap: 12, alignItems: 'center' },
  row: { flexDirection: 'row', gap: 8, alignItems: 'center', justifyContent: 'center', flexWrap: 'wrap' },
  mode: { paddingHorizontal: 14, paddingVertical: 9, borderRadius: 999, backgroundColor: 'rgba(31,41,55,0.9)' },
  modeActive: { backgroundColor: '#f59e0b' },
  modeText: { color: '#fff', fontWeight: '700', fontSize: 14 },
  shutter: {
    width: 92, height: 92, borderRadius: 46, backgroundColor: '#fff',
    alignItems: 'center', justifyContent: 'center', borderWidth: 5, borderColor: '#9ca3af',
  },
  shutterRecording: { backgroundColor: '#dc2626', borderColor: '#fecaca' },
  shutterText: { color: '#111827', fontWeight: '800', fontSize: 14 },
});
