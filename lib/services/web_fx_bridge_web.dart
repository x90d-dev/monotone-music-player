import 'dart:js_interop';

@JS('monotonAudioFX.setReverb')
external void _jsSetReverb(JSBoolean enabled);

@JS('monotonAudioFX.setBassBoost')
external void _jsSetBassBoost(JSBoolean enabled);

@JS('monotonAudioFX.setTapePitch')
external void _jsSetTapePitch(JSBoolean enabled);

@JS('monotonAudioFX.setEqBand')
external void _jsSetEqBand(JSNumber index, JSNumber gainDb);

void setWebReverb(bool enabled) {
  try {
    _jsSetReverb(enabled.toJS);
  } catch (_) {}
}

void setWebBassBoost(bool enabled) {
  try {
    _jsSetBassBoost(enabled.toJS);
  } catch (_) {}
}

void setWebTapePitch(bool enabled) {
  try {
    _jsSetTapePitch(enabled.toJS);
  } catch (_) {}
}

void setWebEqBand(int index, double gainDb) {
  try {
    _jsSetEqBand(index.toJS, gainDb.toJS);
  } catch (_) {}
}
