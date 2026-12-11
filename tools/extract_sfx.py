#!/usr/bin/env python3
"""Extract clean sound effects from in-game recordings.

The recordings (ASSETS/SOUND/RECORDED) carry the NES triangle bass under
every effect. The bass is a sustained component while the effects are
transients, so a time-median estimate of the spectrogram tracks the bass;
subtracting that estimate leaves the effects clean. Detected events are
trimmed, faded and exported as standalone ogg files.

Usage:
    python3 tools/extract_sfx.py analyze ASSETS/SOUND/RECORDED /tmp/sfx_work
    python3 tools/extract_sfx.py export  /tmp/sfx_work ASSETS/SOUND/SFX

The export step uses SELECTION below: recording name -> output name and
the event index picked from the analysis report.
"""

import sys
import os
import json

import numpy as np
import soundfile as sf
from scipy import ndimage, signal

# Recording name (without extension) -> {output file name: event index}.
# Filled from the analyze report; -1 picks the event closest to the median
# duration (the most typical take).
SELECTION = {
    # Tube steps alternate A,B,A,B in the recording: consecutive events
    # differ (corr ~0.1), skip-one events match (corr ~0.5).
    "tube_walk": {"tube_walk_A": 5, "tube_walk_B": 6},
    "get_gold_record": {"get_gold": 7},
    "floor_shoot": {"floor_shoot": 25},
    "falling_down": {"falling_down": 5},
}

TARGET_PEAK_DB = -3.0
FADE_MS = 3.0


def load_mono(path):
    data, sr = sf.read(path, always_2d=True)
    if data.shape[1] > 1:
        data = data.mean(axis=1)
    else:
        data = data[:, 0]
    return np.ascontiguousarray(data, dtype=np.float64), sr


def strip_background(x, sr, win_s=0.22, alpha=1.5, floor=0.015):
    """Remove sustained components (the bass, hiss) via time-median
    spectral subtraction. The bass line moves from note to note, so the
    median window must fit inside one note (~0.25 s) to estimate it;
    transient effects survive."""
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
    """Energy events: runs above an adaptive threshold on the high band
    (the bass lives below ~1.5 kHz, the effects spread to 8 kHz), short
    gaps merged, tiny blips dropped. Cuts come from the full signal."""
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
        events.append((a, b))

    out = []
    for a, b in events:
        s = int(a * hop_s * sr)
        e = min(len(x), int(b * hop_s * sr))
        seg = x[s:e]
        if seg.size < int(0.03 * sr):
            continue
        out.append({"start": s, "end": e, "t0": s / sr, "dur": (e - s) / sr})
    return out, rms, hop_s, thresh


def save_event(seg, sr, path):
    peak = float(np.max(np.abs(seg))) + 1e-12
    gain = (10.0 ** (TARGET_PEAK_DB / 20.0)) / peak
    seg = seg * gain
    fade = int(FADE_MS / 1000.0 * sr)
    if fade > 1 and seg.size > 2 * fade:
        ramp = np.linspace(0.0, 1.0, fade)
        seg[:fade] *= ramp
        seg[-fade:] *= ramp[::-1]
    sf.write(path, seg, sr, format="OGG", subtype="VORBIS")


def analyze(rec_dir, work_dir):
    os.makedirs(work_dir, exist_ok=True)
    report = {}
    for name in sorted(os.listdir(rec_dir)):
        if not name.lower().endswith(".ogg"):
            continue
        base = os.path.splitext(name)[0]
        x, sr = load_mono(os.path.join(rec_dir, name))
        x_clean, (freqs, times, mag, cleaned, background) = strip_background(x, sr)
        events, rms, hop_s, thresh = detect_events(x_clean, sr)

        rec_work = os.path.join(work_dir, base)
        os.makedirs(rec_work, exist_ok=True)
        sf.write(os.path.join(rec_work, "clean.wav"), x_clean, sr)
        for i, ev in enumerate(events):
            seg = x_clean[ev["start"]: ev["end"]]
            save_event(seg, sr, os.path.join(rec_work, "event_%02d.wav" % i))

        report[base] = {
            "sr": sr,
            "seconds": len(x) / sr,
            "thresh": thresh,
            "events": [
                {"index": i, "t0": round(ev["t0"], 3), "dur": round(ev["dur"], 3)}
                for i, ev in enumerate(events)
            ],
        }
        make_figure(x, x_clean, sr, events, mag, cleaned, background, freqs, times,
                    os.path.join(rec_work, "report.png"))
        print("%s: %d events in %.1fs @ %dHz" % (base, len(events), len(x) / sr, sr))
        for i, ev in enumerate(events):
            print("   #%02d  t=%7.3fs  dur=%.3fs" % (i, ev["t0"], ev["dur"]))

    with open(os.path.join(work_dir, "report.json"), "w") as fh:
        json.dump(report, fh, indent=1)


def make_figure(x, x_clean, sr, events, mag, cleaned, background, freqs, times, path):
    import matplotlib
    matplotlib.use("Agg")
    import matplotlib.pyplot as plt

    fig, axes = plt.subplots(3, 1, figsize=(14, 9))
    t_x = np.arange(len(x)) / sr
    axes[0].plot(t_x, x, linewidth=0.3)
    for ev in events:
        axes[0].axvspan(ev["t0"], ev["t0"] + ev["dur"], color="red", alpha=0.25)
    axes[0].set_title("original waveform + detected events")

    def spec(ax, m, title):
        db = 20.0 * np.log10(m + 1e-10)
        ax.pcolormesh(times, freqs, db, shading="auto", vmin=-90, vmax=0, cmap="magma")
        ax.set_ylim(0, 8000)
        ax.set_title(title)

    spec(axes[1], mag, "original spectrogram (bass visible)")
    spec(axes[2], cleaned, "cleaned spectrogram (bass suppressed)")
    fig.tight_layout()
    fig.savefig(path, dpi=80)
    plt.close(fig)


def export(work_dir, out_dir):
    report_path = os.path.join(work_dir, "report.json")
    with open(report_path) as fh:
        report = json.load(fh)
    os.makedirs(out_dir, exist_ok=True)
    for base, mapping in SELECTION.items():
        events = report[base]["events"]
        for out_name, index in mapping.items():
            if index < 0:
                durs = [ev["dur"] for ev in events]
                med = float(np.median(durs)) if durs else 0.0
                index = int(np.argmin([abs(ev["dur"] - med) for ev in events]))
            seg_path = os.path.join(work_dir, base, "event_%02d.wav" % index)
            x, sr = sf.read(seg_path)
            dst = os.path.join(out_dir, out_name + ".ogg")
            save_event(np.asarray(x, dtype=np.float64), sr, dst)
            print("wrote %s <- %s event #%d (%.3fs)"
                  % (dst, base, index, events[index]["dur"]))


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
