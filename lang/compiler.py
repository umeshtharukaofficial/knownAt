def compile_feature(feat):
    """Emit knownat Python code for a checked feature."""
    args = []
    if feat.column:
        args.append(repr(feat.column))
    if feat.window:
        args.append(f"window={feat.window!r}")
    return (f"# {feat.name}: dual-clock checked, known_time="
            f"{feat.known_time}\n"
            f"PitFeature({feat.op!r}, {', '.join(args)})")
