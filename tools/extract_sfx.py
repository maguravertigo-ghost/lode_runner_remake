#!/usr/bin/env python3
"""Extract clean sound effects from in-game recordings. v2.

The recordings (ASSETS/SOUND/RECORDED) carry the NES bass under every
effect. The bass notes repeat ("about the same sound and intervals") and
the recordings begin with pure bass - so v2 learns a waveform MASK of
each bass note from that intro and subtracts matched templates from the
whole recording. Short effects that fall between bass hits are cut from
the clean gaps; synth-made effects (fall, floor shot) are resynthesized
from their measured pitch/envelope contours - exactly as they are built
in the game: a square sweep with attack-hold-release.

Every exported file is level-matched to step_A.ogg (the reference).

Usage:
    python3 tools/extract_sfx.py analyze ASSETS/SOUND/RECORDED /tmp/sfx_work
    python3 tools/extract_sfx.py export  /tmp/sfx_work ASSETS/SOUND/SFX

SELECTION: recording -> output name -> {"event": index} or {"synth": true}.
"""

import sys
import os
import json

import numpy as np
import soundfile as sf
from scipy import ndimage, signal

# Recording name (without extension) -> {output name: spec}.
SELECTION = {
    # Tube steps alternate A,B,A,B: consecutive events differ, skip-one
    # events match (verified by cross-correlation).
    "tube_walk": {"tube_walk_A": {"event": 5}, "tube_walk_B": {"event": 6}},
    "get_gold_record": {"get_gold": {"event": 8}},
    # Synth-made effects: resynthesized from measured contours.
    "floor_shoot": {"floor_shoot": {"synth": True}},
    "falling_down": {"falling_down": {"synth": True}},
}

# Takes averaged into the resynthesis contours (full-length takes only).
SYNTH_TAKES = {
    "floor_shoot": [36],
    "falling_down": [5, 9, 13, 18],
}

REF_LEVEL_PATH = "os.path.join(os.path.dirname(__file__), '..', 'ASSETS', 'SOUND', 'SFX', 'step_A.ogg')"
FADE_MS = 3.0


def ref_rms():
    path = os.path.normpath(os.path.join(
        os.path.dirname(os.path.abspath(__file__)), "..", "ASSETS", "SOUND", "SFX", "step_A.ogg"))
    x, _ = sf.read(path)
    return float(np.sqrt(np.mean(np.asarray(x, dtype=np.float64) ** 2)))


# ---------------------------------------------------------------- loading

def load_mono(path):
    data, sr = sf.read(path, always_2d=True)
    if data.shape[1] > 1:
        data = data.mean(axis=1)
    else:
        data = data[:, 0]
    return np.ascontiguousarray(data, dtype=np.float64), sr


# ------------------------------------------------------- bass mask (v2)

def _low_env(x, sr, cutoff=700.0):
    sos = signal.butter(4, cutoff / (sr / 2.0), btype="lowpass", output="sos")
    low = signal.sosfilt(sos, x)
    env = np.abs(signal.hilbert(low))
    win = max(1, int(0.011 * sr))
    return np.convolve(env, np.ones(win) / win, mode="same")


def _runs(mask, sr, merge_s=0.06, min_s=0.03, max_s=0.30):
    runs, start = [], None
    for i, on in enumerate(mask):
        if on and start is None:
            start = i
        elif not on and start is not None:
            runs.append((start, i))
            start = None
    if start is not None:
        runs.append((start, len(mask)))
    merged = []
    for a, b in runs:
        if merged and a - merged[-1][1] < merge_s * sr:
            merged[-1][1] = b
        else:
            merged.append([a, b])
    return [(a, b) for a, b in merged if min_s * sr <= (b - a) <= max_s * sr]


def _f0_estimate(seg, sr, lo_hz=80.0, hi_hz=900.0):
    n = min(4096, len(seg))
    if n < 512:
        return 0.0
    s = seg[:n] - np.mean(seg[:n])
    ac = signal.correlate(s, s, mode="full")[n - 1:]
    ac /= (ac[0] + 1e-12)
    lo, hi = int(sr / hi_hz), int(sr / lo_hz)
    if hi <= lo:
        return 0.0
    k = lo + int(np.argmax(ac[lo:hi]))
    return float(sr / k)


def learn_bass_templates(x, sr, intro_s=10.0):
    """Per-note waveform templates from the pure-bass intro."""
    env = _low_env(x, sr)
    intro_end = min(len(x), int(intro_s * sr))
    thr = float(np.percentile(env[:intro_end], 55))
    hits = _runs(env[:intro_end] > thr, sr)
    # windows with attack and decay margins
    segs = []
    for a, b in hits:
        s = max(0, a - int(0.010 * sr))
        e = min(len(x), b + int(0.045 * sr))
        segs.append(x[s:e])
    f0s = [_f0_estimate(seg, sr) for seg in segs]

    # cluster notes by f0 (3% tolerance)
    clusters = []
    for seg, f0 in zip(segs, f0s):
        if f0 <= 0:
            continue
        placed = False
        for cl in clusters:
            if abs(cl["f0"] - f0) <= 0.03 * cl["f0"]:
                cl["members"].append(seg)
                cl["f0"] = (cl["f0"] * (len(cl["members"]) - 1) + f0) / len(cl["members"])
                placed = True
                break
        if not placed:
            clusters.append({"f0": f0, "members": [seg]})

    templates = []
    for cl in clusters:
        members = cl["members"]
        # align every hit to the longest member, then average
        base = max(members, key=len)
        aligned = []
        for seg in members:
            shift = _best_shift(seg, base)
            aligned.append(_roll_to(seg, base, shift))
        tpl = np.mean(aligned, axis=0)
        tpl = tpl / (np.linalg.norm(tpl) + 1e-12)
        templates.append({"f0": cl["f0"], "wave": tpl})
    return templates


def _best_shift(seg, ref):
    n = min(len(seg), len(ref))
    a = seg[:n] - np.mean(seg[:n])
    b = ref[:n] - np.mean(ref[:n])
    corr = signal.correlate(a, b, mode="full")
    return int(np.argmax(corr)) - (n - 1)


def _roll_to(seg, ref, shift):
    out = np.zeros(len(ref))
    if shift >= 0:
        n = min(len(seg), len(ref) - shift)
        out[shift:shift + n] = seg[:n]
    else:
        n = min(len(seg) + shift, len(ref))
        out[:n] = seg[-shift:-shift + n]
    return out


def subtract_bass(x, sr, templates, passes=2):
    """Find bass hits everywhere (low-band runs), fit each matched
    template by least squares (fine shift + gain) and subtract it.
    Repeats: the first pass reveals hits hidden under effects."""
    x_clean = x.copy()
    hits = []
    if not templates:
        return x_clean, hits
    for _ in range(passes):
        env = _low_env(x_clean, sr)
        thr = float(np.percentile(env, 52))
        regions = _runs(env > thr, sr)
        for a, b in regions:
            f0 = _f0_estimate(x_clean[max(0, a - int(0.01 * sr)):b + int(0.02 * sr)], sr)
            best = None
            for tpl in templates:
                if best is None or abs(tpl["f0"] - f0) < abs(best["f0"] - f0):
                    best = tpl
            if best is None or abs(best["f0"] - f0) > 0.12 * best["f0"]:
                continue  # unknown note: leave it
            wave = best["wave"]
            s = max(0, a - int(0.010 * sr))
            e = min(len(x_clean), s + len(wave))
            if e - s < len(wave) // 2:
                continue
            window = x_clean[s:e]
            shift = _best_shift(window, wave)
            tpl = _roll_to(wave, window, shift) if shift != 0 else wave[:len(window)]
            if len(tpl) < len(window):
                tpl = np.pad(tpl, (0, len(window) - len(tpl)))
            tpl = tpl[:len(window)]
            denom = float(np.dot(tpl, tpl)) + 1e-12
            gain = float(np.dot(window, tpl)) / denom
            if gain > 0.15:  # only subtract an actual presence
                x_clean[s:e] = window - gain * tpl
                hits.append((s / sr, e / sr))
    return x_clean, hits


# --------------------------------------------------- v1 pieces (kept)

def strip_background(x, sr, win_s=0.22, alpha=1.5, floor=0.015):
    nperseg = 2048
    noverlap = 1536
    freqs, times, spec = signal.stft(x, fs=sr, nperseg=nperseg, noverlap=noverlap)
    mag = np.abs(spec)
    phase = np.angle(spec)
    hop = (nperseg - noverlap) / float(sr)
    win = int(round(win_s / hop)) | 1
    background = ndimage.median_filter(mag, size=(1, win), mode="nearest")
    cleaned = np.maximum(mag - alpha * background, floor * mag)
    _, x_clean = signal.istft(
        cleaned * np.exp(1j * phase), fs=sr, nperseg=nperseg, noverlap=noverlap
    )
    return x_clean, (freqs, times, mag, cleaned, background)


def rms_envelope(x, sr, frame_s=0.010, hop_s=0.005):
    frame = max(1, int(frame_s * sr))
    hop = max(1, int(hop_s * sr))
    count = 1 + max(0, (len(x) - frame) // hop)
    rms = np.empty(count)
    for i in range(count):
        seg = x[i * hop: i * hop + frame]
        rms[i] = np.sqrt(np.mean(seg * seg)) if seg.size else 0.0
    return rms, hop / float(sr)


def detect_events(x, sr, high_hz=1800.0):
    sos = signal.butter(4, high_hz / (sr / 2.0), btype="highpass", output="sos")
    x_high = signal.sosfilt(sos, x)
    rms, hop_s = rms_envelope(x_high, sr)
    med = float(np.median(rms))
    mad = float(np.median(np.abs(rms - med))) + 1e-12
    thresh = med + 5.0 * mad
    active = rms > thresh

    gap_max = int(round(0.08 / hop_s))
    min_len = int(round(0.03 / hop_s))
    pad_pre = int(round(0.04 / hop_s))
    pad_post = int(round(0.10 / hop_s))

    runs = []
    start = None
    for i, on in enumerate(active):
        if on and start is None:
            start = i
        elif not on and start is not None:
            runs.append([start, i])
            start = None
    if start is not None:
        runs.append([start, len(active)])

    merged = []
    for run in runs:
        if merged and run[0] - merged[-1][1] <= gap_max:
            merged[-1][1] = run[1]
        else:
            merged.append(list(run))

    events = []
    for a, b in merged:
        if b - a < min_len:
            continue
        a = max(0, a - pad_pre)
        b = min(len(active), b + pad_post)
        s = int(a * hop_s * sr)
        e = min(len(x), int(b * hop_s * sr))
        seg = x[s:e]
        if seg.size < int(0.03 * sr):
            continue
        events.append({"start": s, "end": e, "t0": s / sr, "dur": (e - s) / sr})
    return events


def polish_event(seg, sr):
    """Final cleanup of a cut event: stationary leftovers (bass tails)
    go via short-window spectral median; edges are trimmed to the bright
    part of the sound so neighbouring bass never rides along."""
    cleaned, _ = strip_background(seg, sr, win_s=0.10, alpha=1.6, floor=0.01)
    sos = signal.butter(4, 1200.0 / (sr / 2.0), btype="highpass", output="sos")
    bright = signal.sosfilt(sos, cleaned)
    env, _ = rms_envelope(bright, sr)
    peak = float(np.max(env)) + 1e-12
    active = np.where(env > 0.10 * peak)[0]
    if active.size:
        hop = max(1, int(0.005 * sr))  # rms_envelope hop: frame index -> samples
        a = max(0, (active[0] - 1) * hop)  # 5 ms margin before the onset
        b = min(len(cleaned), (active[-1] + 2) * hop)
        cleaned = cleaned[a:b]
    return cleaned


def save_event(seg, sr, path, rms_target=None):
    if rms_target is None:
        rms_target = ref_rms()
    peak = float(np.max(np.abs(seg))) + 1e-12
    rms = float(np.sqrt(np.mean(seg * seg))) + 1e-12
    gain = rms_target / rms
    if peak * gain > 0.95:
        gain = 0.95 / peak
    seg = seg * gain
    fade = int(FADE_MS / 1000.0 * sr)
    if fade > 1 and seg.size > 2 * fade:
        ramp = np.linspace(0.0, 1.0, fade)
        seg[:fade] *= ramp
        seg[-fade:] *= ramp[::-1]
    sf.write(path, seg, sr, format="OGG", subtype="VORBIS")


# ------------------------------------------------------------- resynth

def pitch_and_amp(seg, sr, fmin=150, fmax=9500):
    f, t, X = signal.stft(seg, fs=sr, nperseg=2048, noverlap=1792)
    mag = np.abs(X)
    band = (f >= fmin) & (f <= fmax)
    idx = np.argmax(mag[band, :], axis=0)
    return t, f[band][idx], mag[band, :][idx, np.arange(mag.shape[1])]


def resynthesize(work_dir, base, dur_hint=None):
    """Square sweep with attack-hold-release, rebuilt from the median
    pitch and amplitude contours of the takes (the game builds these
    sounds on a synth: rise, hold, release)."""
    takes = SYNTH_TAKES[base]
    f_curves, a_curves, durs = [], [], []
    grid = np.linspace(0.0, 1.0, 128)
    for take in takes:
        seg, sr = sf.read(os.path.join(work_dir, base, "event_%02d.wav" % take))
        seg = np.asarray(seg, dtype=np.float64)
        t, fq, am = pitch_and_amp(seg, sr)
        # keep the longest contiguous clean run of the pitch track:
        # the edges glitch (tracker floor/ceiling) past the real sound
        sm = ndimage.median_filter(fq, size=9, mode="nearest")
        ok = np.abs(np.log(fq + 1) - np.log(sm + 1)) < 0.20
        best_a, best_b, run_a = 0, 0, None
        for i, good in enumerate(ok):
            if good and run_a is None:
                run_a = i
            elif not good and run_a is not None:
                if i - run_a > best_b - best_a:
                    best_a, best_b = run_a, i
                run_a = None
        if run_a is not None and len(ok) - run_a > best_b - best_a:
            best_a, best_b = run_a, len(ok)
        t, fq, am = t[best_a:best_b], fq[best_a:best_b], am[best_a:best_b]
        # both sweeps descend after the short attack: cut where the
        # contour breaks the trend (tracker jumped to a harmonic or a
        # neighbouring sound). The sweep peak sits in the first third.
        sm2 = ndimage.median_filter(fq, size=5, mode="nearest")
        anchor = int(np.argmax(sm2[:max(1, len(sm2) // 3)]))
        run_min = float(sm2[anchor])
        end_i = anchor
        off = 0
        for i in range(anchor + 1, len(sm2)):
            v = float(sm2[i])
            if v <= run_min * 1.06 and v >= run_min / 1.18:
                run_min = min(run_min, v)
                off = 0
                end_i = i
            else:
                off += 1
                if off >= 3:
                    break
        t, fq, am = t[:end_i + 1], fq[:end_i + 1], am[:end_i + 1]
        tau = t / (t[-1] + 1e-12)
        f_curves.append(np.interp(grid, tau, fq))
        a_curves.append(np.interp(grid, tau, am))
        durs.append(float(t[-1]))
    f_med = ndimage.median_filter(np.median(f_curves, axis=0), size=7, mode="nearest")
    a_med = ndimage.median_filter(np.median(a_curves, axis=0), size=5, mode="nearest")
    dur = float(np.mean(durs)) if dur_hint is None else dur_hint
    sr = 44100
    n = int(dur * sr)
    tau_n = np.linspace(0.0, 1.0, n)
    f_t = np.interp(tau_n, grid, f_med)
    a_t = np.interp(tau_n, grid, a_med)
    phase = 2.0 * np.pi * np.cumsum(f_t) / sr
    # square wave: odd harmonics 1/n (h2, h4 sit ~80 dB below in the source)
    out = np.zeros(n)
    for n_h in (1, 3, 5):
        out += np.sin(n_h * phase) / n_h
    out *= a_t / (np.max(np.abs(out)) + 1e-12)
    # trim the leading/trailing near-silence carried in from the take pads
    loud = np.where(np.abs(out) > 0.02 * np.max(np.abs(out)))[0]
    if loud.size:
        s = max(0, loud[0] - int(0.005 * sr))
        e = min(len(out), loud[-1] + int(0.010 * sr))
        out = out[s:e]
    return out, sr, {"f0_start": float(f_med[16]), "f0_end": float(f_med[100]), "dur": len(out) / sr}


# ------------------------------------------------------------- analyze

def analyze(rec_dir, work_dir):
    os.makedirs(work_dir, exist_ok=True)
    report = {}
    for name in sorted(os.listdir(rec_dir)):
        if not name.lower().endswith(".ogg"):
            continue
        base = os.path.splitext(name)[0]
        x, sr = load_mono(os.path.join(rec_dir, name))
        templates = learn_bass_templates(x, sr)
        x_sub, hits = subtract_bass(x, sr, templates)
        x_clean, _ = strip_background(x_sub, sr)
        events = detect_events(x_clean, sr)

        rec_work = os.path.join(work_dir, base)
        os.makedirs(rec_work, exist_ok=True)
        sf.write(os.path.join(rec_work, "clean.wav"), x_clean, sr)
        for i, ev in enumerate(events):
            seg = x_clean[ev["start"]: ev["end"]]
            save_event(seg, sr, os.path.join(rec_work, "event_%02d.wav" % i))

        report[base] = {
            "sr": sr,
            "seconds": len(x) / sr,
            "templates": [round(tpl["f0"], 1) for tpl in templates],
            "bass_hits": len(hits),
            "events": [
                {"index": i, "t0": round(ev["t0"], 3), "dur": round(ev["dur"], 3)}
                for i, ev in enumerate(events)
            ],
        }
        print("%s: %d bass hits subtracted (%d note templates), %d events in %.1fs"
              % (base, len(hits), len(templates), len(events), len(x) / sr))
        for i, ev in enumerate(events):
            print("   #%02d  t=%7.3fs  dur=%.3fs" % (i, ev["t0"], ev["dur"]))
        try:
            make_figure(x, x_clean, sr, events, hits,
                        os.path.join(rec_work, "report.png"))
        except Exception as exc:  # matplotlib optional
            print("   (figure skipped: %s)" % exc)

    with open(os.path.join(work_dir, "report.json"), "w") as fh:
        json.dump(report, fh, indent=1)


def make_figure(x, x_clean, sr, events, hits, path):
    import matplotlib
    matplotlib.use("Agg")
    import matplotlib.pyplot as plt

    fig, axes = plt.subplots(2, 1, figsize=(14, 7))
    t_x = np.arange(len(x)) / sr
    axes[0].plot(t_x, x, linewidth=0.3)
    for ev in events:
        axes[0].axvspan(ev["t0"], ev["t0"] + ev["dur"], color="red", alpha=0.25)
    for a, b in hits:
        axes[0].axvspan(a, b, color="blue", alpha=0.10)
    axes[0].set_title("original + events (red) + subtracted bass hits (blue)")

    nperseg, noverlap = 2048, 1536
    f, t, X = signal.stft(x_clean, fs=sr, nperseg=nperseg, noverlap=noverlap)
    db = 20.0 * np.log10(np.abs(X) + 1e-10)
    axes[1].pcolormesh(t, f, db, shading="auto", vmin=-90, vmax=0, cmap="magma")
    axes[1].set_ylim(0, 8000)
    axes[1].set_title("after bass-template subtraction")
    fig.tight_layout()
    fig.savefig(path, dpi=80)
    plt.close(fig)


# --------------------------------------------------------------- export

def export(work_dir, out_dir):
    report_path = os.path.join(work_dir, "report.json")
    with open(report_path) as fh:
        report = json.load(fh)
    os.makedirs(out_dir, exist_ok=True)
    rms_target = ref_rms()
    print("level target: step_A rms = %.5f" % rms_target)
    for base, mapping in SELECTION.items():
        for out_name, spec in mapping.items():
            dst = os.path.join(out_dir, out_name + ".ogg")
            if "synth" in spec:
                out, sr, info = resynthesize(work_dir, base)
                save_event(out, sr, dst, rms_target)
                print("wrote %s <- synth %s (sweep %.0f->%.0f Hz, %.2fs)"
                      % (dst, base, info["f0_start"], info["f0_end"], info["dur"]))
            else:
                index = spec["event"]
                seg_path = os.path.join(work_dir, base, "event_%02d.wav" % index)
                x, sr = sf.read(seg_path)
                cut = polish_event(np.asarray(x, dtype=np.float64), sr)
                save_event(cut, sr, dst, rms_target)
                print("wrote %s <- %s event #%d (%.3fs)"
                      % (dst, base, index, report[base]["events"][index]["dur"]))


if __name__ == "__main__":
    if len(sys.argv) < 2:
        print(__doc__)
        sys.exit(1)
    cmd = sys.argv[1]
    if cmd == "analyze":
        analyze(sys.argv[2], sys.argv[3])
    elif cmd == "export":
        export(sys.argv[2], sys.argv[3])
    else:
        print(__doc__)
        sys.exit(1)
