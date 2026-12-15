# Agent integration boundary

The pure Swift tool contracts and policy engine live in the `JarvisCore` Swift package (`Sources/JarvisCore`). Add this package as a local Swift Package dependency to the eventual Xcode app target. Keep iOS framework adapters in `JarvisApp/Agent` and never duplicate the core contract types here.

The current app screen is deliberately a non-functional shell until microphone capture, local inference, speech recognition and the policy/confirmation UI are connected and device-tested.
