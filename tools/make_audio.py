"""Renders every sound in assets/audio for Junkbot Garage.

All audio is synthesised from scratch by tools/audiokit.py (no samples, no
third-party recordings), so it is original and reproducible:

    python3 tools/make_audio.py          # needs numpy, scipy, soundfile

Sound effects are 16-bit mono WAV; the music loop is stereo Ogg Vorbis.
"""
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import numpy as np

import audiokit as ak

OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "assets", "audio")
KEY = 70  # B-flat 4 - the workshop tune is in B-flat major, so every jingle agrees with the music
fx = ak.SFX(key=KEY, voice="xylo", scale="major")
low = ak.SFX(key=KEY - 12, voice="pizz", scale="major")
bell = ak.SFX(key=KEY, voice="bell", scale="major")


def mono(parts):
    return ak._mono(parts)


SOUNDS = {
    # --- interface (tap layer)
    "tap": (low.tap(), dict(loud_db=-19)),
    "back": (low.back(), dict(loud_db=-19)),
    "toggle_on": (low.toggle(True), dict(loud_db=-19, max_len=0.25)),
    "toggle_off": (low.toggle(False), dict(loud_db=-19, max_len=0.25)),
    "pick": (fx.pop(2), dict(loud_db=-20, max_len=0.2)),
    "fit": (mono([(fx.thud(), 0.0, 0.0), (fx.tick(), 0.02, -2.0), (fx.pop(4), 0.06, -4.0)]), dict(loud_db=-17, max_len=0.4)),
    "unfit": (mono([(fx.tick(), 0.0, 0.0), (low.back(), 0.03, -3.0)]), dict(loud_db=-19, max_len=0.35)),
    "buy": (bell.unlock(), dict(loud_db=-16, verb=0.2)),
    "start": (mono([(fx.mallet(0), 0.0, 0.0), (fx.mallet(4), 0.08, 0.0), (fx.mallet(7), 0.16, 0.0)]), dict(loud_db=-17, max_len=0.6)),
    # --- on the course
    "boost": (fx.whoosh(True), dict(loud_db=-16, max_len=0.6)),
    "boing": (mono([(fx.pop(0), 0.0, 0.0), (fx.pop(4), 0.05, -2.0), (fx.pop(7), 0.1, -4.0)]), dict(loud_db=-16, max_len=0.5)),
    "jet": (mono([(fx.whoosh(True), 0.0, 0.0), (fx.crumble(), 0.02, -10.0)]), dict(loud_db=-16, max_len=0.8)),
    "bolt": (bell.coin(), dict(loud_db=-18, verb=0.1)),
    "whoosh": (fx.whoosh(False), dict(loud_db=-21, max_len=0.5)),
    "clang": (mono([(fx.thud(), 0.0, 0.0), (bell.chime(0), 0.01, -10.0)]), dict(loud_db=-18, max_len=0.5)),
    "powerdown": (low.lose(), dict(loud_db=-18, max_len=0.8)),
    # --- endings: success is bright, failure is silly, never harsh
    "finish": (bell.win(), dict(loud_db=-15, verb=0.3)),
    "medal": (bell.success(), dict(loud_db=-16, verb=0.25)),
    "crash": (mono([(fx.crumble(), 0.0, 0.0), (fx.thud(), 0.05, -2.0), (fx.pop(5), 0.18, -6.0), (fx.pop(2), 0.24, -8.0)]), dict(loud_db=-16, max_len=0.9)),
    "sad": (low.lose(), dict(loud_db=-19, max_len=0.9)),
    "nope": (low.error(), dict(loud_db=-22, max_len=0.3)),
}

# Ambience layer: a bouncy workshop shuffle.
THEME = dict(
    bpm=118, root=46, mode="major", bars=16, seed=1111, prog=[0, 3, 4, 0, 5, 1, 4, 4],
    reverb=dict(decay=0.9, bright=0.6, wet_db=-12), peak_db=-5.0,
    tracks=[
        dict(type="pad", gain=-28, send=0.35, kw=dict(cutoff=1500.0)),
        dict(type="bass", pattern="rootfifth", gain=-13),
        dict(type="arp", inst="pizz", pattern="broken8", gain=-19, oct=1, send=0.2),
        dict(type="melody", inst="xylo", style="calm", gain=-18, oct=1, send=0.25),
        dict(type="drums", pattern="shaker", gain=-19),
    ],
)


def main():
    os.makedirs(OUT, exist_ok=True)
    print(f"{'sound':16s} {'sec':>5s} {'peak':>7s} {'rms':>7s} {'centroid':>9s}")
    for name, (raw, opts) in SOUNDS.items():
        x = ak.finish_sfx(raw, **opts)
        assert np.isfinite(x).all() and len(x) > 200, name
        ak.save_wav(os.path.join(OUT, name + ".wav"), x)
        st = ak.stats(x)
        print(f"{name:16s} {st['sec']:5.2f} {st['peak_db']:7.1f} {st['rms_db']:7.1f} {st['centroid_hz']:9d}")
    song = ak.Song(THEME).render()
    assert np.isfinite(song).all()
    ak.save_ogg(os.path.join(OUT, "theme.ogg"), song)
    st = ak.stats(song)
    print(f"{'theme (music)':16s} {st['sec']:5.2f} {st['peak_db']:7.1f} {st['rms_db']:7.1f} {st['centroid_hz']:9d}")


if __name__ == "__main__":
    main()
