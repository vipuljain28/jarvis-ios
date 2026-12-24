import AVFoundation
import CoreImage
import ExpoModulesCore
import UIKit

// Portrait (depth + Portrait Effects matte, aperture = baked blur strength)
// and Cinematic video (iOS 26 Cinematic Video API, aperture = simulatedAperture).
// Deliberately simple AVFoundation patterns; compiles only in CI (no Mac locally).
public class JarvisNativeCameraView: ExpoView {
  var mode: String = "portrait"
  var facing: String = "back"
  var aperture: Double = 2.8
  var active: Bool = true

  private let session = AVCaptureSession()
  private let sessionQueue = DispatchQueue(label: "jarvis.native.camera")
  private var previewLayer: AVCaptureVideoPreviewLayer?
  private var videoInput: AVCaptureDeviceInput?
  private let photoOutput = AVCapturePhotoOutput()
  private let movieOutput = AVCaptureMovieFileOutput()
  private var photoDelegate: PhotoDelegate?
  private var movieDelegate: MovieDelegate?
  private var configuredKey: String = ""

  required public init(appContext: AppContext? = nil) {
    super.init(appContext: appContext)
    backgroundColor = .black
    let layer = AVCaptureVideoPreviewLayer(session: session)
    layer.videoGravity = .resizeAspectFill
    previewLayer = layer
    self.layer.addSublayer(layer)
  }

  public override func layoutSubviews() {
    super.layoutSubviews()
    previewLayer?.frame = bounds
    if let connection = previewLayer?.connection {
      if #available(iOS 17.0, *) {
        if connection.isVideoRotationAngleSupported(90) {
          connection.videoRotationAngle = 90
        }
      } else if connection.isVideoOrientationSupported {
        connection.videoOrientation = .portrait
      }
    }
  }

  // MARK: - Device selection

  @available(iOS 26.0, *)
  static func cinematicDevice(position: AVCaptureDevice.Position) -> AVCaptureDevice? {
    let types: [AVCaptureDevice.DeviceType] = position == .back
      ? [.builtInDualWideCamera]
      : [.builtInTrueDepthCamera]
    let discovery = AVCaptureDevice.DiscoverySession(
      deviceTypes: types, mediaType: .video, position: position)
    return discovery.devices.first { device in
      device.formats.contains { $0.isCinematicVideoCaptureSupported }
    }
  }

  private func portraitDevice(position: AVCaptureDevice.Position) -> AVCaptureDevice? {
    let types: [AVCaptureDevice.DeviceType] = position == .back
      ? [.builtInDualWideCamera, .builtInDualCamera, .builtInWideAngleCamera]
      : [.builtInTrueDepthCamera, .builtInWideAngleCamera]
    let discovery = AVCaptureDevice.DiscoverySession(
      deviceTypes: types, mediaType: .video, position: position)
    // Prefer a device that can deliver depth data.
    return discovery.devices.first { !$0.activeFormat.supportedDepthDataFormats.isEmpty }
      ?? discovery.devices.first
  }

  // MARK: - Session setup

  func reconfigure() {
    let key = "\(mode)-\(facing)-\(active)"
    guard key != configuredKey else { return }
    configuredKey = key
    sessionQueue.async { [weak self] in
      guard let self else { return }
      if !self.active {
        if self.session.isRunning { self.session.stopRunning() }
        return
      }
      self.configureSession()
      if !self.session.isRunning { self.session.startRunning() }
      self.applyAperture()
    }
  }

  private func configureSession() {
    session.beginConfiguration()
    defer { session.commitConfiguration() }
    session.inputs.forEach { session.removeInput($0) }
    session.outputs.forEach { session.removeOutput($0) }
    videoInput = nil

    let position: AVCaptureDevice.Position = facing == "front" ? .front : .back
    var device: AVCaptureDevice?
    if mode == "cinematic" {
      if #available(iOS 26.0, *) {
        device = Self.cinematicDevice(position: position)
      }
    } else {
      device = portraitDevice(position: position)
    }
    guard let device else { return }

    // Pick a cinematic-capable format before creating the input (iOS 26).
    if mode == "cinematic", #available(iOS 26.0, *) {
      if let format = device.formats.first(where: { $0.isCinematicVideoCaptureSupported }) {
        try? device.lockForConfiguration()
        device.activeFormat = format
        device.unlockForConfiguration()
      }
    }

    guard let input = try? AVCaptureDeviceInput(device: device),
          session.canAddInput(input) else { return }
    session.addInput(input)
    videoInput = input

    if let mic = AVCaptureDevice.default(for: .audio),
       let micInput = try? AVCaptureDeviceInput(device: mic),
       session.canAddInput(micInput) {
      session.addInput(micInput)
    }

    if mode == "cinematic" {
      if #available(iOS 26.0, *), input.isCinematicVideoCaptureSupported {
        input.isCinematicVideoCaptureEnabled = true
      }
      if session.canAddOutput(movieOutput) { session.addOutput(movieOutput) }
    } else {
      if session.canAddOutput(photoOutput) {
        session.addOutput(photoOutput)
        photoOutput.isDepthDataDeliveryEnabled = photoOutput.isDepthDataDeliverySupported
        if #available(iOS 12.0, *) {
          photoOutput.isPortraitEffectsMatteDeliveryEnabled =
            photoOutput.isPortraitEffectsMatteDeliverySupported
        }
      }
    }
  }

  func applyAperture() {
    sessionQueue.async { [weak self] in
      guard let self, self.mode == "cinematic", !self.movieOutput.isRecording else { return }
      if #available(iOS 26.0, *), let input = self.videoInput,
         input.isCinematicVideoCaptureEnabled {
        let format = input.device.activeFormat
        let minA = format.minSimulatedAperture
        let maxA = format.maxSimulatedAperture
        guard minA > 0, maxA >= minA else { return }
        input.simulatedAperture = min(max(Float(self.aperture), minA), maxA)
      }
    }
  }

  // MARK: - Portrait capture

  func capturePortrait() async throws -> String {
    try await withCheckedThrowingContinuation { continuation in
      sessionQueue.async { [weak self] in
        guard let self else {
          continuation.resume(throwing: NSError(domain: "Jarvis", code: 1))
          return
        }
        let settings = AVCapturePhotoSettings()
        settings.isDepthDataDeliveryEnabled = self.photoOutput.isDepthDataDeliverySupported
        if #available(iOS 12.0, *) {
          settings.isPortraitEffectsMatteDeliveryEnabled =
            self.photoOutput.isPortraitEffectsMatteDeliverySupported
        }
        let delegate = PhotoDelegate(aperture: self.aperture) { result in
          continuation.resume(with: result)
        }
        self.photoDelegate = delegate
        self.photoOutput.capturePhoto(with: settings, delegate: delegate)
      }
    }
  }

  // MARK: - Cinematic recording

  func startCinematic() async throws -> Bool {
    guard #available(iOS 26.0, *) else {
      throw NSError(domain: "Jarvis", code: 2,
                    userInfo: [NSLocalizedDescriptionKey: "Cinematic needs iOS 26 or later."])
    }
    return try await withCheckedThrowingContinuation { continuation in
      sessionQueue.async { [weak self] in
        guard let self, let input = self.videoInput,
              input.isCinematicVideoCaptureSupported else {
          continuation.resume(throwing: NSError(
            domain: "Jarvis", code: 3,
            userInfo: [NSLocalizedDescriptionKey: "Cinematic is not supported on this camera."]))
          return
        }
        if !input.isCinematicVideoCaptureEnabled {
          input.isCinematicVideoCaptureEnabled = true
        }
        self.applyAperture()
        let url = FileManager.default.temporaryDirectory
          .appendingPathComponent("jarvis-cinematic-\(Int(Date().timeIntervalSince1970)).mov")
        let delegate = MovieDelegate()
        self.movieDelegate = delegate
        self.movieOutput.startRecording(to: url, recordingDelegate: delegate)
        continuation.resume(returning: true)
      }
    }
  }

  func stopCinematic() async throws -> String {
    guard let delegate = movieDelegate, movieOutput.isRecording else {
      throw NSError(domain: "Jarvis", code: 4,
                    userInfo: [NSLocalizedDescriptionKey: "Not recording."])
    }
    return try await withCheckedThrowingContinuation { continuation in
      delegate.onFinish = { result in continuation.resume(with: result) }
      movieOutput.stopRecording()
    }
  }
}

// MARK: - Delegates

private final class PhotoDelegate: NSObject, AVCapturePhotoCaptureDelegate {
  private let aperture: Double
  private let completion: (Result<String, Error>) -> Void
  init(aperture: Double, completion: @escaping (Result<String, Error>) -> Void) {
    self.aperture = aperture
    self.completion = completion
  }

  func photoOutput(_ output: AVCapturePhotoOutput,
                   didFinishProcessingPhoto photo: AVCapturePhoto,
                   error: Error?) {
    if let error { completion(.failure(error)); return }
    let url = FileManager.default.temporaryDirectory
      .appendingPathComponent("jarvis-portrait-\(Int(Date().timeIntervalSince1970)).jpg")

    // Baked background blur: gaussian blur blended by the Portrait Effects
    // matte. Radius maps from aperture: f/1.4 = strong blur, f/16 = ~none.
    if #available(iOS 12.0, *),
       let matte = photo.portraitEffectsMatte,
       let cgImage = photo.cgImageRepresentation() {
      let radius = max(0.0, (16.0 - aperture) / 16.0) * 28.0
      if radius > 0.5,
         let blurred = Self.blurred(cgImage: cgImage, matte: matte, radius: radius),
         let data = UIImage(cgImage: blurred).jpegData(compressionQuality: 0.92) {
        do {
          try data.write(to: url)
          completion(.success(url.path))
          return
        } catch {
          completion(.failure(error))
          return
        }
      }
    }
    // Fallback: original photo (depth data embedded by AVFoundation when
    // delivered, so Photos can still adjust portrait blur later).
    guard let data = photo.fileDataRepresentation() else {
      completion(.failure(NSError(domain: "Jarvis", code: 5)))
      return
    }
    do {
      try data.write(to: url)
      completion(.success(url.path))
    } catch {
      completion(.failure(error))
    }
  }

  @available(iOS 12.0, *)
  private static func blurred(cgImage: CGImage,
                              matte: AVPortraitEffectsMatte,
                              radius: Double) -> CGImage? {
    let context = CIContext()
    let original = CIImage(cgImage: cgImage)
    guard let blurFilter = CIFilter(name: "CIGaussianBlur") else { return nil }
    blurFilter.setValue(original.clampedToExtent(), forKey: kCIInputImageKey)
    blurFilter.setValue(radius, forKey: kCIInputRadiusKey)
    guard let blurred = blurFilter.outputImage?.cropped(to: original.extent) else { return nil }

    let matteImage = CIImage(cvPixelBuffer: matte.mattingImage)
    let scaleX = original.extent.width / matteImage.extent.width
    let scaleY = original.extent.height / matteImage.extent.height
    let scaledMatte = matteImage.transformed(by: CGAffineTransform(scaleX: scaleX, y: scaleY))

    guard let blend = CIFilter(name: "CIBlendWithMask") else { return nil }
    blend.setValue(original, forKey: kCIInputImageKey)
    blend.setValue(blurred, forKey: kCIInputBackgroundImageKey)
    blend.setValue(scaledMatte, forKey: kCIInputMaskImageKey)
    guard let output = blend.outputImage else { return nil }
    return context.createCGImage(output, from: original.extent)
  }
}

private final class MovieDelegate: NSObject, AVCaptureFileOutputRecordingDelegate {
  var onFinish: ((Result<String, Error>) -> Void)?
  func fileOutput(_ output: AVCaptureFileOutput,
                  didFinishRecordingTo outputFileURL: URL,
                  from connections: [AVCaptureConnection],
                  error: Error?) {
    if let error {
      // AVFoundation may report an error yet still produce a usable file.
      if FileManager.default.fileExists(atPath: outputFileURL.path) {
        onFinish?(.success(outputFileURL.path))
      } else {
        onFinish?(.failure(error))
      }
    } else {
      onFinish?(.success(outputFileURL.path))
    }
    onFinish = nil
  }
}
