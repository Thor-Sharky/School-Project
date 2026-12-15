"""Generates every Dungeonbound sound effect and music track (original, synthesized).

Usage: python3 tools/audio/make_audio.py
Writes Assets/Audio/SFX/*.wav and Assets/Audio/Music/*.wav (22.05 kHz mono)
and docs/AUDIO.md.
"""
import os
import sys

import numpy as np

sys.path.insert(0, os.path.dirname(__file__))
from synth import (RATE, t_axis, freq_of, square, triangle, sine, noise, sweep, env, exp_decay,  # noqa: E402
                   lowpass, highpass, vibrato, mix, echo, bitcrush, write_wav)

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", ".."))
SFX_DIR = os.path.join(ROOT, "Assets", "Audio", "SFX")
MUSIC_DIR = os.path.join(ROOT, "Assets", "Audio", "Music")


# ====================================================================== SFX
def sfx_sword_swing():
    d = 0.16
    n = noise(d, 1)
    sig = lowpass(highpass(n, 900), sweep(5200, 1400, d, 0.7)) * env(n, 0.01, 0.0, 1.0, 0.11)
    return sig + 0.15 * square(sweep(900, 300, d), d, 0.3) * exp_decay(int(d * RATE), 0.03)


def sfx_sword_swing2():
    """Back-slash: heavier, lower whoosh than the opening slash."""
    d = 0.2
    n = noise(d, 31)
    sig = lowpass(highpass(n, 600), sweep(3400, 900, d, 0.8)) * env(n, 0.02, 0.0, 1.0, 0.13)
    return sig + 0.2 * square(sweep(520, 170, d), d, 0.3) * exp_decay(int(d * RATE), 0.04)


def sfx_roll():
    """Dodge roll: a cloth/armour tumble whoosh with a soft clank on landing."""
    d = 0.3
    n = noise(d, 32)
    whoosh = lowpass(highpass(n, 300), sweep(1400, 500, d)) * env(n, 0.03, 0.0, 1.0, 0.18)
    clank = highpass(noise(0.05, 33), 2500) * exp_decay(int(0.05 * RATE), 0.01)
    ring = sine(1900, 0.08) * exp_decay(int(0.08 * RATE), 0.02) * 0.25
    return mix(whoosh * 0.8, (clank * 0.45, 0.22), (ring, 0.22))


def sfx_footstep():
    """A short, dull boot tap on stone (played quietly, pitch varied)."""
    d = 0.06
    tap = lowpass(noise(d, 34), 900) * exp_decay(int(d * RATE), 0.012)
    thud = sine(sweep(140, 70, d), d) * exp_decay(int(d * RATE), 0.015)
    return mix(tap, thud * 0.6)


def sfx_enemy_hit():
    d = 0.12
    body = square(sweep(260, 90, d, 0.6), d, 0.5) * exp_decay(int(d * RATE), 0.035)
    click = highpass(noise(0.03, 2), 2000) * exp_decay(int(0.03 * RATE), 0.006)
    return mix(body * 0.8, click)


def sfx_hit_dummy():
    d = 0.14
    body = triangle(sweep(190, 95, d), d) * exp_decay(int(d * RATE), 0.04)
    knock = lowpass(noise(0.05, 3), 1800) * exp_decay(int(0.05 * RATE), 0.01)
    return mix(body, knock * 0.8)


def sfx_player_hurt():
    d = 0.28
    tone = square(vibrato(sweep(420, 150, d), d, 28, 0.06), d, 0.35) * env(int(d * RATE), 0.004, 0.06, 0.6, 0.12)
    grit = lowpass(noise(d, 4), 2500) * exp_decay(int(d * RATE), 0.05)
    return bitcrush(mix(tone * 0.7, grit * 0.5), 20)


def sfx_player_death():
    parts = []
    for i, m in enumerate([69, 65, 62, 57, 50]):
        dd = 0.22 if i < 4 else 0.7
        parts.append((square(vibrato(freq_of(m), dd, 6, 0.01), dd, 0.4) * env(int(dd * RATE), 0.005, 0.05, 0.5, 0.1), i * 0.17))
    thud = lowpass(noise(0.4, 5), 400) * exp_decay(int(0.4 * RATE), 0.12)
    return echo(mix(*parts, (thud, 0.68)), 0.16, 0.3, 0.25, 0.5)


def sfx_enemy_die():
    d = 0.4
    pop = square(sweep(520, 60, d, 0.5), d, 0.25) * exp_decay(int(d * RATE), 0.09)
    burst = lowpass(noise(0.3, 6), sweep(5000, 300, 0.3)) * exp_decay(int(0.3 * RATE), 0.07)
    return mix(pop * 0.6, burst)


def sfx_slime_hop():
    d = 0.13
    f = np.concatenate([sweep(140, 330, 0.07), sweep(330, 240, d - 0.07)])
    return sine(f, d) * env(int(d * RATE), 0.005, 0.0, 1.0, 0.06) * 0.8


def sfx_skeleton_windup():
    clicks = []
    for i in range(5):
        c = highpass(noise(0.02, 10 + i), 1500) * exp_decay(int(0.02 * RATE), 0.004)
        clicks.append((c, i * 0.045 + (0.01 if i % 2 else 0)))
    rise = square(sweep(180, 420, 0.25), 0.25, 0.15) * env(int(0.25 * RATE), 0.05, 0, 1, 0.05) * 0.25
    return mix(*clicks, rise)


def sfx_urn_break():
    parts = [(lowpass(noise(0.35, 20), 3500) * exp_decay(int(0.35 * RATE), 0.06), 0.0)]
    for i in range(6):
        f = 1800 + 700 * ((i * 37) % 5)
        shard = sine(f, 0.06) * exp_decay(int(0.06 * RATE), 0.012)
        parts.append((shard * 0.5, 0.03 + i * 0.035))
    return mix(*parts)


# ---------------------------------------------------------------- v2 additions
def sfx_enemy_notice():
    """Short two-note rise: an enemy has spotted the knight."""
    a = square(freq_of(76), 0.05, 0.25) * exp_decay(int(0.05 * RATE), 0.03)
    b = square(freq_of(83), 0.08, 0.25) * exp_decay(int(0.08 * RATE), 0.04)
    return mix(a * 0.6, (b * 0.6, 0.05))


def sfx_slime_tell():
    """Wet squelch as a slime squashes before a hop."""
    d = 0.3
    f = sweep(220, 120, d)
    body = sine(vibrato(f, d, 18, 0.1), d) * env(int(d * RATE), 0.02, 0.0, 1.0, 0.1)
    wet = lowpass(noise(d, 60), 900) * env(int(d * RATE), 0.05, 0, 0.6, 0.1)
    return mix(body * 0.7, wet * 0.4)


def sfx_acid_hiss():
    d = 0.45
    hiss = highpass(noise(d, 61), 3000) * env(int(d * RATE), 0.01, 0.0, 0.8, 0.3)
    pops = [(sine(900 + 200 * i, 0.03) * exp_decay(int(0.03 * RATE), 0.008), 0.05 + i * 0.09)
            for i in range(4)]
    return mix(hiss * 0.5, *pops)


def sfx_blade_glint():
    """Metallic 'shing': a blade catching the light before a strike."""
    d = 0.32
    ring = sine(np.full(int(d * RATE), 3150.0), d) * exp_decay(int(d * RATE), 0.09)
    ring2 = sine(np.full(int(d * RATE), 4720.0), d) * exp_decay(int(d * RATE), 0.06)
    scrape = highpass(noise(0.06, 62), 4000) * exp_decay(int(0.06 * RATE), 0.02)
    return mix(ring * 0.45, ring2 * 0.25, scrape * 0.5)


def sfx_bow_draw():
    """Creaking bow limbs and a tightening string (0.55 s)."""
    d = 0.55
    creak = lowpass(square(vibrato(sweep(90, 140, d), d, 31, 0.12), d, 0.15), 1400)
    return creak * env(int(d * RATE), 0.08, 0.0, 0.8, 0.08) * 0.6


def sfx_arrow_shot():
    twang = triangle(sweep(420, 180, 0.12), 0.12) * exp_decay(int(0.12 * RATE), 0.04)
    whoosh = lowpass(highpass(noise(0.15, 63), 1200), 5000) * env(int(0.15 * RATE), 0.01, 0, 1, 0.1)
    return mix(twang * 0.8, (whoosh * 0.4, 0.02))


def sfx_arrow_hit():
    thunk = triangle(sweep(260, 120, 0.07), 0.07) * exp_decay(int(0.07 * RATE), 0.02)
    tick = highpass(noise(0.02, 64), 2500) * exp_decay(int(0.02 * RATE), 0.005)
    return mix(thunk, tick * 0.6)


def sfx_bat_screech():
    d = 0.3
    f = vibrato(sweep(2600, 3400, d), d, 40, 0.05)
    tone = square(f, d, 0.3) * env(int(d * RATE), 0.01, 0.0, 1.0, 0.12)
    return bitcrush(lowpass(tone, 6000) * 0.5, 24)


def sfx_boss_roar():
    d = 1.0
    f = vibrato(sweep(95, 70, d), d, 11, 0.08)
    growl = square(f, d, 0.4) * env(int(d * RATE), 0.1, 0.0, 1.0, 0.35)
    breath = lowpass(noise(d, 65), 1300) * env(int(d * RATE), 0.15, 0, 0.8, 0.4)
    return bitcrush(mix(lowpass(growl, 900) * 0.8, breath * 0.5), 28)


def sfx_boss_slam():
    d = 0.7
    boom = sine(sweep(90, 35, d), d) * exp_decay(int(d * RATE), 0.2)
    crack = lowpass(noise(0.25, 66), 2400) * exp_decay(int(0.25 * RATE), 0.06)
    debris = [(highpass(noise(0.04, 67 + i), 1500) * exp_decay(int(0.04 * RATE), 0.01) * 0.3,
               0.12 + i * 0.07) for i in range(5)]
    return mix(boom, crack * 0.8, *debris)


def sfx_boss_windup():
    """Grinding scrape of the Warden's cleaver being dragged back."""
    d = 0.55
    grind = lowpass(highpass(noise(d, 70), 400), sweep(900, 2600, d)) * env(int(d * RATE), 0.08, 0, 1, 0.1)
    return grind * 0.7


def sfx_boss_die():
    d = 1.6
    fall = square(sweep(140, 40, d, 0.7), d, 0.45) * exp_decay(int(d * RATE), 0.6)
    rattle = [(highpass(noise(0.05, 80 + i), 1800) * exp_decay(int(0.05 * RATE), 0.01) * 0.4,
               0.1 + i * 0.09) for i in range(12)]
    return echo(mix(lowpass(fall, 800) * 0.7, *rattle), 0.15, 0.35, 0.3, 0.8)


def sfx_shrine():
    """Prayer at a shrine: a soft bell chord (healing + progress saved)."""
    parts = [(sine(freq_of(m), 1.0) * exp_decay(int(1.0 * RATE), 0.35) * 0.35, i * 0.07)
             for i, m in enumerate([69, 76, 81, 88])]
    shimmer = sine(sweep(1800, 3600, 0.8), 0.8) * exp_decay(int(0.8 * RATE), 0.25) * 0.12
    return echo(mix(*parts, (shimmer, 0.1)), 0.14, 0.4, 0.4, 0.8)


def sfx_lever():
    clunk = triangle(sweep(180, 90, 0.12), 0.12) * exp_decay(int(0.12 * RATE), 0.04)
    chain = [(highpass(noise(0.03, 90 + i), 2200) * exp_decay(int(0.03 * RATE), 0.008) * 0.4,
              0.1 + i * 0.05) for i in range(8)]
    return mix(clunk, *chain)


def sfx_wall_break():
    d = 0.8
    crash = lowpass(noise(d, 95), 1800) * exp_decay(int(d * RATE), 0.2)
    thud = sine(sweep(110, 45, 0.4), 0.4) * exp_decay(int(0.4 * RATE), 0.12)
    stones = [(triangle(300 + 90 * (i % 4), 0.05) * exp_decay(int(0.05 * RATE), 0.015) * 0.35,
               0.15 + i * 0.06) for i in range(8)]
    return mix(crash * 0.8, thud, *stones)


def sfx_brazier_light():
    d = 0.6
    whoosh = lowpass(noise(d, 97), sweep(600, 2400, d)) * env(int(d * RATE), 0.04, 0, 0.9, 0.3)
    crackle = [(highpass(noise(0.015, 98 + i), 3000) * 0.3, 0.15 + i * 0.07) for i in range(6)]
    return mix(whoosh * 0.8, *crackle)


def sfx_secret():
    """A short rising discovery motif (secret found, puzzle solved)."""
    parts = [(triangle(freq_of(m), 0.25) * exp_decay(int(0.25 * RATE), 0.09), i * 0.09)
             for i, m in enumerate([67, 71, 74, 79, 83])]
    return echo(mix(*parts), 0.11, 0.3, 0.3, 0.4)


def sfx_heart_container():
    lead = [(square(freq_of(m), dur, 0.3) * env(int(dur * RATE), 0.005, 0.03, 0.6, 0.05), t)
            for m, t, dur in ((72, 0.0, 0.1), (76, 0.1, 0.1), (79, 0.2, 0.1), (84, 0.3, 0.5))]
    return echo(mix(*lead) * 0.6, 0.12, 0.3, 0.3, 0.5)


def sfx_map_open():
    d = 0.25
    rustle = highpass(lowpass(noise(d, 99), 5000), 900) * env(int(d * RATE), 0.02, 0, 0.7, 0.12)
    return rustle * 0.6


def _blip(m, d, duty=0.5, decay=None):
    s = square(freq_of(m), d, duty)
    return s * (exp_decay(len(s), decay) if decay else env(len(s), 0.002, 0, 1, d * 0.4))


def sfx_ui_move():
    return _blip(84, 0.045, 0.25)


def sfx_ui_select():
    return mix((_blip(81, 0.06, 0.25), 0.0), (_blip(88, 0.1, 0.25), 0.055))


def sfx_ui_back():
    return mix((_blip(81, 0.06, 0.25), 0.0), (_blip(74, 0.1, 0.25), 0.055))


def sfx_pause():
    return mix((_blip(72, 0.07, 0.5), 0.0), (_blip(79, 0.07, 0.5), 0.07), (_blip(84, 0.12, 0.5), 0.14)) * 0.8


def sfx_coin():
    return mix((_blip(83, 0.07, 0.5), 0.0), (_blip(88, 0.2, 0.5, 0.06), 0.06))


def sfx_heart():
    parts = [(triangle(freq_of(m), 0.25) * exp_decay(int(0.25 * RATE), 0.08), i * 0.07)
             for i, m in enumerate([72, 76, 79, 84])]
    return echo(mix(*parts), 0.09, 0.3, 0.3, 0.2)


def sfx_key_get():
    parts = [(square(freq_of(m), 0.18, 0.25) * exp_decay(int(0.18 * RATE), 0.06), i * 0.06)
             for i, m in enumerate([74, 78, 81, 86, 90])]
    shimmer = sine(sweep(2400, 4200, 0.4), 0.4) * exp_decay(int(0.4 * RATE), 0.12) * 0.2
    return echo(mix(*parts, (shimmer, 0.25)), 0.11, 0.35, 0.35, 0.4)


def sfx_key_appear():
    d = 0.7
    tone = sine(sweep(600, 2400, d, 1.4), d) * (0.5 + 0.5 * sine(np.full(int(d * RATE), 14.0), d))
    return echo(tone * env(int(d * RATE), 0.05, 0, 1, 0.25) * 0.7, 0.12, 0.4, 0.4, 0.5)


def sfx_chest_open():
    d = 0.35
    creak = lowpass(square(vibrato(sweep(110, 170, d), d, 23, 0.08), d, 0.2), 1200) * env(int(d * RATE), 0.03, 0, 1, 0.1)
    chime = [(triangle(freq_of(m), 0.3) * exp_decay(int(0.3 * RATE), 0.1), 0.33 + i * 0.08)
             for i, m in enumerate([79, 83, 86, 91])]
    return echo(mix(creak * 0.6, *chime), 0.1, 0.3, 0.3, 0.4)


def sfx_door_unlock():
    click = highpass(noise(0.03, 30), 2500) * exp_decay(int(0.03 * RATE), 0.006)
    clunk = triangle(sweep(150, 80, 0.15), 0.15) * exp_decay(int(0.15 * RATE), 0.05)
    d = 0.6
    slide = lowpass(noise(d, 31), 700) * env(int(d * RATE), 0.08, 0, 0.7, 0.2)
    return mix(click, (click, 0.07), (clunk, 0.12), (slide * 0.6, 0.22))


def sfx_gate_open():
    d = 1.1
    grind = lowpass(noise(d, 40), 500) * env(int(d * RATE), 0.1, 0, 0.8, 0.3)
    rumble = square(vibrato(np.full(int(d * RATE), 55.0), d, 9, 0.05), d, 0.5) * env(int(d * RATE), 0.1, 0, 0.5, 0.3)
    clinks = [(sine(2600 + 300 * (i % 3), 0.05) * exp_decay(int(0.05 * RATE), 0.01) * 0.4, 0.1 + i * 0.16)
              for i in range(6)]
    return mix(grind, lowpass(rumble, 300) * 0.5, *clinks)


def sfx_locked():
    def thunk():
        return triangle(sweep(130, 90, 0.08), 0.08) * exp_decay(int(0.08 * RATE), 0.025)
    rattle = highpass(noise(0.05, 50), 1800) * exp_decay(int(0.05 * RATE), 0.01) * 0.5
    return mix(thunk(), (rattle, 0.02), (thunk() * 0.8, 0.11))


def sfx_room_clear():
    parts = [(triangle(freq_of(m), 0.35) * exp_decay(int(0.35 * RATE), 0.12), i * 0.1)
             for i, m in enumerate([74, 81, 86])]
    return echo(mix(*parts), 0.12, 0.35, 0.35, 0.4)


def sfx_victory():
    lead = [(74, 0.0, 0.12), (78, 0.12, 0.12), (81, 0.24, 0.12), (86, 0.36, 0.9)]
    harm = [(66, 0.36, 0.9), (69, 0.36, 0.9), (62, 0.36, 0.9)]
    parts = []
    for m, st, d in lead:
        parts.append((square(vibrato(freq_of(m), d, 6, 0.008), d, 0.5) * env(int(d * RATE), 0.005, 0.05, 0.7, 0.2), st))
    for m, st, d in harm:
        parts.append((square(freq_of(m), d, 0.25) * env(int(d * RATE), 0.01, 0.1, 0.5, 0.3) * 0.5, st))
    parts.append((triangle(freq_of(50), 1.2) * env(int(1.2 * RATE), 0.01, 0.2, 0.6, 0.4), 0.36))
    return echo(mix(*parts), 0.14, 0.3, 0.3, 0.6)


def sfx_game_over():
    notes = [(69, 0.0, 0.35), (65, 0.35, 0.35), (62, 0.7, 0.35), (61, 1.05, 0.35), (62, 1.4, 1.0)]
    parts = [(triangle(freq_of(m), d) * env(int(d * RATE), 0.01, 0.05, 0.7, 0.15), st) for m, st, d in notes]
    parts += [(square(freq_of(m - 12), d, 0.125) * env(int(d * RATE), 0.02, 0.1, 0.4, 0.2) * 0.4, st)
              for m, st, d in notes]
    return echo(mix(*parts), 0.25, 0.35, 0.35, 1.0)


SFX = {
    # name: (generator, peak) — peak sets the relative loudness
    "sword_swing": (sfx_sword_swing, 0.55),
    "sword_swing2": (sfx_sword_swing2, 0.55),
    "roll": (sfx_roll, 0.45),
    "footstep": (sfx_footstep, 0.3),
    "enemy_notice": (sfx_enemy_notice, 0.35),
    "slime_tell": (sfx_slime_tell, 0.35),
    "acid_hiss": (sfx_acid_hiss, 0.4),
    "blade_glint": (sfx_blade_glint, 0.5),
    "bow_draw": (sfx_bow_draw, 0.45),
    "arrow_shot": (sfx_arrow_shot, 0.55),
    "arrow_hit": (sfx_arrow_hit, 0.5),
    "bat_screech": (sfx_bat_screech, 0.4),
    "boss_roar": (sfx_boss_roar, 0.8),
    "boss_slam": (sfx_boss_slam, 0.85),
    "boss_windup": (sfx_boss_windup, 0.55),
    "boss_die": (sfx_boss_die, 0.8),
    "shrine": (sfx_shrine, 0.6),
    "lever": (sfx_lever, 0.6),
    "wall_break": (sfx_wall_break, 0.75),
    "brazier_light": (sfx_brazier_light, 0.55),
    "secret": (sfx_secret, 0.55),
    "heart_container": (sfx_heart_container, 0.6),
    "map_open": (sfx_map_open, 0.4),
    "enemy_hit": (sfx_enemy_hit, 0.7),
    "hit_dummy": (sfx_hit_dummy, 0.6),
    "player_hurt": (sfx_player_hurt, 0.75),
    "player_death": (sfx_player_death, 0.7),
    "enemy_die": (sfx_enemy_die, 0.65),
    "slime_hop": (sfx_slime_hop, 0.35),
    "skeleton_windup": (sfx_skeleton_windup, 0.55),
    "urn_break": (sfx_urn_break, 0.6),
    "ui_move": (sfx_ui_move, 0.3),
    "ui_select": (sfx_ui_select, 0.4),
    "ui_back": (sfx_ui_back, 0.35),
    "pause": (sfx_pause, 0.3),
    "coin": (sfx_coin, 0.4),
    "heart": (sfx_heart, 0.55),
    "key_get": (sfx_key_get, 0.6),
    "key_appear": (sfx_key_appear, 0.55),
    "chest_open": (sfx_chest_open, 0.6),
    "door_unlock": (sfx_door_unlock, 0.7),
    "gate_open": (sfx_gate_open, 0.75),
    "locked": (sfx_locked, 0.6),
    "room_clear": (sfx_room_clear, 0.55),
    "victory": (sfx_victory, 0.7),
    "game_over": (sfx_game_over, 0.7),
}


# ===================================================================== MUSIC
def _note(instr, m, dur, vel):
    f = freq_of(m)
    n = int(dur * RATE)
    if instr == "bass":
        s = triangle(f, dur) * env(n, 0.004, 0.05, 0.8, min(0.05, dur * 0.3))
    elif instr == "pad":
        s = (square(f, dur, 0.125) + square(f * 1.004, dur, 0.125)) * 0.5
        s = lowpass(s, 1400) * env(n, 0.25, 0.2, 0.7, min(0.4, dur * 0.4))
    elif instr == "arp":
        s = square(f, dur, 0.25) * env(n, 0.002, 0.03, 0.35, dur * 0.5)
    elif instr == "lead":
        s = square(vibrato(f, dur, 5.0, 0.008), dur, 0.5) * env(n, 0.01, 0.08, 0.6, min(0.12, dur * 0.3))
        s = lowpass(s, 2600)
    elif instr == "bell":
        s = (sine(f, dur) + 0.35 * sine(f * 2.01, dur) + 0.15 * sine(f * 3.0, dur)) * exp_decay(n, 0.45)
        s *= env(n, 0.003, 0, 1, min(0.1, dur * 0.3))
    elif instr == "kick":
        s = sine(sweep(140, 45, dur, 0.5), dur) * exp_decay(n, 0.06)
    elif instr == "hat":
        s = highpass(noise(dur, int(m)), 6000) * exp_decay(n, 0.012)
    elif instr == "snare":
        s = (highpass(noise(dur, int(m)), 1200) * 0.8 + triangle(180, dur) * 0.4) * exp_decay(n, 0.05)
    else:
        raise ValueError(instr)
    return s * vel


def render_track(bpm, bars, voices, wet=0.25, delay_beats=0.75, feedback=0.35, loop=True):
    beat = 60.0 / bpm
    total = int(bars * 4 * beat * RATE)
    out = np.zeros(total)
    for instr, vol, notes in voices:
        for start, m, length, vel in notes:
            s = _note(instr, m, length * beat, vel) * vol
            i = int(start * beat * RATE)
            end = i + len(s)
            if end <= total:
                out[i:end] += s
            else:   # wrap the overflow to the start so the loop is seamless
                k = total - i
                out[i:] += s[:k]
                out[:len(s) - k] += s[k:]
    return echo(out, delay_beats * beat, feedback, wet, loop=loop)


MINOR, MAJOR = (0, 3, 7), (0, 4, 7)


def music_dungeon():
    # D minor, 92 BPM, 16 bars: i - VI - VII - v | i - iv - V - V (twice, building up)
    prog = [(50, MINOR), (46, MAJOR), (48, MAJOR), (45, MINOR),
            (50, MINOR), (43, MINOR), (45, MAJOR), (45, MAJOR)] * 2
    bass, pad, arp, drums_k, drums_h, drums_s, lead, bell = [], [], [], [], [], [], [], []
    for b, (root, q) in enumerate(prog):
        t0 = b * 4
        for i, iv in enumerate([0, 0, 12, 0, 0, 0, 12, 7]):
            bass.append((t0 + i * 0.5, root - 12 + iv, 0.45, 0.9 if i % 2 == 0 else 0.6))
        for iv in q:
            pad.append((t0, root + 12 + iv, 4.0, 0.5))
        if b >= 4:
            tones = [root + 12 + q[0], root + 12 + q[1], root + 12 + q[2], root + 24 + q[0]]
            for i in range(16):
                arp.append((t0 + i * 0.25, tones[[0, 1, 2, 3, 2, 1, 2, 3][i % 8]], 0.22, 0.5 if i % 4 else 0.7))
            drums_k += [(t0, 0, 0.4, 1.0), (t0 + 2, 0, 0.4, 0.9), (t0 + 3.5, 0, 0.4, 0.6)]
            drums_h += [(t0 + 0.5 + i, 100 + b * 4 + i, 0.1, 0.35) for i in range(4)]
        if b >= 8:
            drums_s += [(t0 + 1, 200 + b, 0.25, 0.45), (t0 + 3, 300 + b, 0.25, 0.45)]
    melody = [  # (beat, midi, length) for bars 9-16
        (32, 69, 1), (33, 74, 1), (34, 77, 1.5), (35.5, 76, 0.5),
        (36, 74, 2), (38, 72, 1), (39, 70, 1),
        (40, 72, 1.5), (41.5, 74, 0.5), (42, 76, 1), (43, 79, 1),
        (44, 76, 3),
        (48, 77, 1), (49, 76, 1), (50, 74, 1), (51, 69, 1),
        (52, 70, 1.5), (53.5, 69, 0.5), (54, 67, 1), (55, 70, 1),
        (56, 69, 1), (57, 73, 1), (58, 76, 1), (59, 79, 1),
        (60, 81, 2), (62, 76, 1), (63, 73, 1),
    ]
    lead = [(s, m, length * 0.95, 0.8) for s, m, length in melody]
    bell = [(0, 74, 3, 0.7), (8, 76, 3, 0.6), (16, 77, 3, 0.7), (24, 73, 3, 0.6)]
    voices = [("bass", 0.55, bass), ("pad", 0.22, pad), ("arp", 0.16, arp), ("kick", 0.55, drums_k),
              ("hat", 0.18, drums_h), ("snare", 0.22, drums_s), ("lead", 0.3, lead), ("bell", 0.35, bell)]
    return render_track(92, 16, voices, wet=0.22, delay_beats=0.75, feedback=0.3)


def music_title():
    # A minor, 70 BPM, 8 bars: slow pads, a bell melody, distant wind
    prog = [(45, MINOR), (41, MAJOR), (48, MAJOR), (43, MAJOR), (45, MINOR), (41, MAJOR), (40, MAJOR), (40, MAJOR)]
    pad, bass = [], []
    for b, (root, q) in enumerate(prog):
        for iv in q:
            pad.append((b * 4, root + 12 + iv, 4.0, 0.6))
        bass.append((b * 4, root - 12, 3.8, 0.8))
    melody = [(0, 76, 2), (2, 72, 1), (3, 69, 1), (4, 77, 3), (7, 76, 1), (8, 79, 2), (10, 76, 2),
              (12, 74, 4), (16, 76, 2), (18, 81, 1), (19, 79, 1), (20, 77, 2), (22, 76, 1), (23, 74, 1),
              (24, 76, 1), (25, 71, 1), (26, 74, 1), (27, 68, 1), (28, 64, 4)]
    bell = [(s, m, length + 1.0, 0.8) for s, m, length in melody]
    track = render_track(70, 8, [("pad", 0.3, pad), ("bass", 0.4, bass), ("bell", 0.5, bell)],
                         wet=0.4, delay_beats=1.0, feedback=0.45)
    n = len(track)
    raw = noise(n / RATE, 77)[:n]
    wind = lowpass(np.concatenate([raw, raw]), 500)[n:]          # second pass = circular, loops cleanly
    wind *= (0.5 + 0.5 * np.sin(2 * np.pi * np.arange(n) / n * 3)) * 0.25
    return track + wind


def music_ending():
    # D major, 104 BPM, 8 bars: bright and warm
    prog = [(50, MAJOR), (45, MAJOR), (47, MINOR), (43, MAJOR), (50, MAJOR), (45, MAJOR), (43, MAJOR), (50, MAJOR)]
    bass, pad, arp = [], [], []
    for b, (root, q) in enumerate(prog):
        t0 = b * 4
        for i, iv in enumerate([0, 7, 12, 7]):
            bass.append((t0 + i, root - 12 + iv, 0.9, 0.8))
        for iv in q:
            pad.append((t0, root + 12 + iv, 4.0, 0.45))
        tones = [root + 24 + q[0], root + 24 + q[1], root + 24 + q[2], root + 36]
        for i in range(8):
            arp.append((t0 + i * 0.5, tones[[0, 1, 2, 3, 2, 1, 2, 1][i]], 0.45, 0.6))
    melody = [(0, 78, 1), (1, 81, 1), (2, 86, 2), (4, 85, 1), (5, 83, 1), (6, 81, 2),
              (8, 83, 1.5), (9.5, 81, 0.5), (10, 78, 1), (11, 74, 1), (12, 79, 3), (15, 83, 1),
              (16, 81, 1), (17, 78, 1), (18, 74, 1), (19, 78, 1), (20, 76, 2), (22, 81, 2),
              (24, 79, 1), (25, 78, 1), (26, 76, 1), (27, 73, 1), (28, 74, 4)]
    lead = [(s, m - 12, length * 0.95, 0.8) for s, m, length in melody]
    return render_track(104, 8, [("bass", 0.5, bass), ("pad", 0.2, pad), ("arp", 0.14, arp), ("lead", 0.3, lead)],
                        wet=0.2, delay_beats=0.5, feedback=0.3)


def music_gameover():
    # D minor, 60 BPM, 4 bars: sparse and low
    prog = [(50, MINOR), (46, MAJOR), (43, MINOR), (45, MAJOR)]
    pad, bass = [], []
    for b, (root, q) in enumerate(prog):
        for iv in q:
            pad.append((b * 4, root + iv, 4.0, 0.6))
        bass.append((b * 4, root - 12, 3.9, 0.8))
    bell = [(0, 69, 2, 0.7), (2, 65, 2, 0.6), (4, 62, 3, 0.6), (8, 67, 2, 0.6), (10, 70, 2, 0.5),
            (12, 69, 2, 0.6), (14, 61, 2, 0.5)]
    return render_track(60, 4, [("pad", 0.3, pad), ("bass", 0.45, bass), ("bell", 0.5, bell)],
                        wet=0.4, delay_beats=1.0, feedback=0.4)


MUSIC = {
    "title": (music_title, "Main menu — A minor, 70 BPM, 8 bars, slow pads, bell melody, wind"),
    "dungeon": (music_dungeon, "Gameplay — D minor, 92 BPM, 16 bars; arpeggios and drums join in bar 5, "
                               "lead melody in bar 9"),
    "ending": (music_ending, "Victory screen — D major, 104 BPM, 8 bars"),
    "gameover": (music_gameover, "Game over screen — D minor, 60 BPM, 4 bars"),
}


def main():
    os.makedirs(SFX_DIR, exist_ok=True)
    os.makedirs(MUSIC_DIR, exist_ok=True)
    lines = ["# Audio", "", "All audio is original and synthesized by `tools/audio/make_audio.py` "
             "(numpy oscillators, envelopes, filters, echo). 22.05 kHz, 16-bit mono WAV.", "",
             "## Sound effects (`Assets/Audio/SFX`)", "", "| Name | Length (s) |", "|---|---|"]
    for name, (fn, peak) in SFX.items():
        length = write_wav(os.path.join(SFX_DIR, name + ".wav"), fn(), peak)
        lines.append(f"| `{name}` | {length:.2f} |")
    lines += ["", "## Music (`Assets/Audio/Music`, seamless loops)", "", "| Track | Length (s) | Notes |",
              "|---|---|---|"]
    for name, (fn, desc) in MUSIC.items():
        length = write_wav(os.path.join(MUSIC_DIR, name + ".wav"), fn(), 0.7, fade=False)
        lines.append(f"| `{name}` | {length:.1f} | {desc} |")
        print(f"music {name}: {length:.1f}s")
    with open(os.path.join(ROOT, "docs", "AUDIO.md"), "w") as f:
        f.write("\n".join(lines) + "\n")
    print(f"wrote {len(SFX)} sfx, {len(MUSIC)} music tracks")


if __name__ == "__main__":
    main()
