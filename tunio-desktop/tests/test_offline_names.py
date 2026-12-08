"""Offline songs on the PC get readable names ("Artist - Title [id].m4a") and are still found by their id."""
import os
import tempfile

os.environ.setdefault("TUNIO_DATA_DIR", tempfile.mkdtemp())
os.environ.setdefault("TUNIO_CACHE_DIR", tempfile.mkdtemp())

from tunio_desktop import engine  # noqa: E402
from tunio_desktop.core import Track  # noqa: E402


def test_names_and_lookup():
    t = Track(id="yt_abcdefghijk", source="YOUTUBE", title='Made: Up / Song?', artist="Some Band")
    name = engine.nice_name(t, "m4a")
    assert name == "Some Band - Made Up Song [yt_abcdefghijk].m4a"
    assert engine.file_key(name) == "yt_abcdefghijk"
    assert engine.file_key("yt_abcdefghijk.webm") == "yt_abcdefghijk"
    d = tempfile.mkdtemp()
    for f in (name, "yt_other00000.m4a"):
        open(os.path.join(d, f), "wb").write(b"x" * 10)
    assert engine.find_audio(d, "yt_abcdefghijk").endswith(name)
    assert engine.find_audio(d, "yt_other00000").endswith("yt_other00000.m4a")
    assert engine.find_audio(d, "yt_missing000") is None
