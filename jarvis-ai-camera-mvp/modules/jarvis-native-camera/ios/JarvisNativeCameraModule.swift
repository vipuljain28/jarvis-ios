import AVFoundation
import ExpoModulesCore

public class JarvisNativeCameraModule: Module {
  public func definition() -> ModuleDefinition {
    Name("JarvisNativeCamera")

    AsyncFunction("getCapabilities") { () -> [String: Bool] in
      var cinematic = false
      if #available(iOS 26.0, *) {
        cinematic = JarvisNativeCameraView.cinematicDevice(position: .back) != nil
          || JarvisNativeCameraView.cinematicDevice(position: .front) != nil
      }
      return ["available": true, "portrait": true, "cinematic": cinematic]
    }

    View(JarvisNativeCameraView.self) {
      Prop("mode") { (view: JarvisNativeCameraView, mode: String) in
        view.mode = mode
        view.reconfigure()
      }
      Prop("facing") { (view: JarvisNativeCameraView, facing: String) in
        view.facing = facing
        view.reconfigure()
      }
      Prop("aperture") { (view: JarvisNativeCameraView, aperture: Double) in
        view.aperture = aperture
        view.applyAperture()
      }
      Prop("active") { (view: JarvisNativeCameraView, active: Bool) in
        view.active = active
        view.reconfigure()
      }
      AsyncFunction("capturePortrait") { (view: JarvisNativeCameraView) async throws -> String in
        try await view.capturePortrait()
      }
      AsyncFunction("startCinematic") { (view: JarvisNativeCameraView) async throws -> Bool in
        try await view.startCinematic()
      }
      AsyncFunction("stopCinematic") { (view: JarvisNativeCameraView) async throws -> String in
        try await view.stopCinematic()
      }
    }
  }
}
