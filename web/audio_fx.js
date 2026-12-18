(function () {
  let ctx = null;
  const hookedElements = new WeakSet();
  const activeMedia = new Set();
  const nodes = [];

  const state = {
    reverb: false,
    bassBoost: false,
    tapePitch: true,
    eqGains: [0, 0, 0, 0, 0],
  };

  function ensureContext() {
    if (!ctx) {
      const AudioCtx = window.AudioContext || window.webkitAudioContext;
      if (AudioCtx) {
        ctx = new AudioCtx();
      }
    }
    if (ctx && ctx.state === 'suspended') {
      ctx.resume().catch(() => {});
    }
    return ctx;
  }

  function createWarmHallImpulse(audioCtx, duration, decay) {
    const rate = audioCtx.sampleRate;
    const length = Math.floor(rate * duration);
    const preDelaySamples = Math.floor(rate * 0.02);
    const impulse = audioCtx.createBuffer(2, length, rate);

    for (let ch = 0; ch < 2; ch++) {
      const data = impulse.getChannelData(ch);
      let lp = 0;
      const alpha = 0.22;
      for (let i = 0; i < length; i++) {
        if (i < preDelaySamples) {
          data[i] = 0;
          continue;
        }
        const t = (i - preDelaySamples) / (length - preDelaySamples);
        const env = Math.pow(1 - t, decay) * Math.min(1, (i - preDelaySamples) / (rate * 0.015));
        const noise = Math.random() * 2 - 1;
        lp = lp + alpha * (noise - lp);
        data[i] = lp * env;
      }
    }
    return impulse;
  }

  function applyPitchModeToElement(el) {
    if (!el) return;
    const preserve = !state.tapePitch;
    try {
      if ('preservesPitch' in el) el.preservesPitch = preserve;
      if ('mozPreservesPitch' in el) el.mozPreservesPitch = preserve;
      if ('webkitPreservesPitch' in el) el.webkitPreservesPitch = preserve;
    } catch (_) {}
  }

  function hookAudioElement(el) {
    if (!el || !(el instanceof HTMLMediaElement)) return;
    activeMedia.add(el);
    applyPitchModeToElement(el);
    if (hookedElements.has(el)) return;

    const audioCtx = ensureContext();
    if (!audioCtx) return;

    try {
      if (!el.crossOrigin && el.src && !el.src.startsWith('blob:') && !el.src.startsWith('data:')) {
        el.crossOrigin = 'anonymous';
      }
      const source = audioCtx.createMediaElementSource(el);

      const freqs = [60, 230, 910, 3600, 14000];
      const eqFilters = freqs.map((f, idx) => {
        const filter = audioCtx.createBiquadFilter();
        filter.type = idx === 0 ? 'lowshelf' : idx === freqs.length - 1 ? 'highshelf' : 'peaking';
        filter.frequency.value = f;
        filter.Q.value = 0.9;
        filter.gain.value = state.eqGains[idx] || 0;
        return filter;
      });

      const bassFilter = audioCtx.createBiquadFilter();
      bassFilter.type = 'lowshelf';
      bassFilter.frequency.value = 95;
      bassFilter.gain.value = state.bassBoost ? 6.5 : 0;

      const reverbDamping = audioCtx.createBiquadFilter();
      reverbDamping.type = 'lowpass';
      reverbDamping.frequency.value = 2000;
      reverbDamping.Q.value = 0.7;

      const dryGain = audioCtx.createGain();
      const wetGain = audioCtx.createGain();
      const convolver = audioCtx.createConvolver();
      convolver.buffer = createWarmHallImpulse(audioCtx, 2.6, 3.0);

      dryGain.gain.value = state.reverb ? 0.88 : 1.0;
      wetGain.gain.value = state.reverb ? 0.34 : 0.0;

      let prev = source;
      for (const f of eqFilters) {
        prev.connect(f);
        prev = f;
      }
      prev.connect(bassFilter);

      bassFilter.connect(dryGain);
      dryGain.connect(audioCtx.destination);

      bassFilter.connect(convolver);
      convolver.connect(reverbDamping);
      reverbDamping.connect(wetGain);
      wetGain.connect(audioCtx.destination);

      hookedElements.add(el);
      nodes.push({ el, eqFilters, bassFilter, dryGain, wetGain });
    } catch (e) {
      console.debug('[Monoton AudioFX] Native fallback:', e);
    }
  }

  const origPlay = HTMLMediaElement.prototype.play;
  HTMLMediaElement.prototype.play = function () {
    ensureContext();
    hookAudioElement(this);
    return origPlay.apply(this, arguments);
  };

  window.monotonAudioFX = {
    setReverb: function (enabled) {
      state.reverb = !!enabled;
      ensureContext();
      activeMedia.forEach(hookAudioElement);
      nodes.forEach((n) => {
        n.wetGain.gain.setTargetAtTime(state.reverb ? 0.34 : 0.0, ctx.currentTime, 0.08);
        n.dryGain.gain.setTargetAtTime(state.reverb ? 0.88 : 1.0, ctx.currentTime, 0.08);
      });
    },
    setBassBoost: function (enabled) {
      state.bassBoost = !!enabled;
      ensureContext();
      activeMedia.forEach(hookAudioElement);
      nodes.forEach((n) => {
        n.bassFilter.gain.setTargetAtTime(state.bassBoost ? 6.5 : 0.0, ctx.currentTime, 0.08);
      });
    },
    setTapePitch: function (enabled) {
      state.tapePitch = !!enabled;
      activeMedia.forEach(applyPitchModeToElement);
      document.querySelectorAll('audio').forEach(applyPitchModeToElement);
    },
    setEqBand: function (index, gainDb) {
      if (index < 0 || index >= 5) return;
      state.eqGains[index] = gainDb;
      ensureContext();
      activeMedia.forEach(hookAudioElement);
      nodes.forEach((n) => {
        if (n.eqFilters[index]) {
          n.eqFilters[index].gain.setTargetAtTime(gainDb, ctx.currentTime, 0.05);
        }
      });
    },
  };
})();
