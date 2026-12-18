import 'web_fx_bridge_stub.dart'
    if (dart.library.js_interop) 'web_fx_bridge_web.dart';

class WebAudioFxBridge {
  static void setReverb(bool enabled) => setWebReverb(enabled);
  static void setBassBoost(bool enabled) => setWebBassBoost(enabled);
  static void setTapePitch(bool enabled) => setWebTapePitch(enabled);
  static void setEqBand(int index, double gainDb) => setWebEqBand(index, gainDb);
}
