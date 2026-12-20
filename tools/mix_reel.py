"""Score a silent match reel with the samples exported by tools/cues.gd.

python3 tools/mix_reel.py silent.mp4 reel.mp4 0.1:rise 0.3:sweep:0.6 1.2:blast 2.1:catch
The original video stream is copied. Existing audio is replaced. Timings are seconds.
"""
import argparse
import math
from pathlib import Path
import subprocess

SAMPLES = Path("/tmp/cup-audio")
GAINS = {"sweep": 0.40, "rise": 0.64, "storm": 0.61, "blast": 0.89,
         "catch": 0.80, "wind": 0.43, "flurry": 0.61, "cheer": 0.62}


def cue(spec):
    try:
        when, name, *values = spec.split(":")
        seconds = float(when)
        scale = float(values[0]) if values else 1.0
        if len(values) > 1 or name not in GAINS or not (0 <= scale <= 10):
            raise ValueError
        if not math.isfinite(seconds) or seconds < 0:
            raise ValueError
    except ValueError as exc:
        raise argparse.ArgumentTypeError(f"Expected seconds:cue[:gain], got {spec}") from exc
    return seconds, name, scale * GAINS[name]


def main():
    cli = argparse.ArgumentParser(description=__doc__, epilog="Cues: " + ", ".join(GAINS))
    cli.add_argument("video", type=Path)
    cli.add_argument("output", type=Path)
    cli.add_argument("cues", type=cue, nargs="*", metavar="seconds:cue[:gain]")
    args = cli.parse_args()
    if args.video.resolve() == args.output.resolve():
        cli.error("Use a separate output path")
    length = float(subprocess.check_output([
        "ffprobe", "-v", "error", "-select_streams", "v:0", "-show_entries",
        "stream=duration", "-of", "csv=p=0", str(args.video)], text=True).strip())
    if not math.isfinite(length) or length <= 0:
        cli.error("Missing video duration")
    paths = {"cheer": 1}
    for when, name, _ in args.cues:
        if when >= length:
            cli.error(f"{name} at {when}s is outside the {length:.3f}s clip")
        paths.setdefault(name, len(paths)+1)
    command = ["ffmpeg", "-hide_banner", "-loglevel", "error", "-nostdin", "-y",
               "-i", str(args.video)]
    for name in paths:
        path = SAMPLES / f"{name}.wav"
        if not path.exists():
            cli.error(f"Missing {path}. Run Godot --headless --script tools/cues.gd")
        command += ["-i", str(path)]

    # Two time-offset, pitch-shifted banks blend into a quiet diffuse crowd.
    filters = []
    tracks = []
    for i, (rate, offset) in enumerate([(12200, 1.7), (14300, 3.8)]):
        filters.append(
            f"[1:a]asetrate={rate},aloop=loop=-1:size=74400,aresample=48000,"
            f"atrim=start={offset}:duration={length},asetpts=PTS-STARTPTS,"
            f"highpass=f=115,lowpass=f=1350,volume=0.072[bank{i}]")
        tracks.append(f"[bank{i}]")
    for i, (when, name, gain) in enumerate(args.cues):
        filters.append(f"[{paths[name]}:a]aresample=48000,volume={gain},"
                       f"adelay={round(when*48000)}S:all=1[cue{i}]")
        tracks.append(f"[cue{i}]")
    fade = min(length * 0.18, 0.35)
    filters.append("".join(tracks) + f"amix=inputs={len(tracks)}:duration=first:normalize=0,"
                   f"alimiter=limit=0.91:level=0:latency=1,afade=t=in:d=0.025,"
                   f"afade=t=out:st={length-fade}:d={fade}[mix]")
    subprocess.run(command + ["-filter_complex", ";".join(filters),
                   "-map", "0:v:0", "-map", "[mix]", "-c:v", "copy",
                   "-c:a", "aac", "-b:a", "192k", "-movflags", "+faststart",
                   str(args.output)], check=True)


if __name__ == "__main__":
    main()
