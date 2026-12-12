"""Create the ready-to-use Windows release zip from built artifacts."""
import hashlib
from pathlib import Path
from zipfile import ZIP_DEFLATED, ZipFile

root = Path(__file__).resolve().parents[1]
files = {
    "KidsIOS.ipa": root / "dist/KidsIOS.ipa",
    "KidsHome.deb": root / "dist/KidsHome.deb",
    "KidsIOS.cmd": root / "windows/KidsIOS.cmd",
    "kidsios.py": root / "windows/kidsios.py",
    "安装说明.txt": root / "windows/安装说明.txt",
    "packages/Socket.ipa": root / "windows/packages/Socket.ipa",
    "packages/Substrate.deb": root / "windows/packages/Substrate.deb",
    "packages/SafeMode.deb": root / "windows/packages/SafeMode.deb",
    "packages/AppSyncUnified.deb": root / "windows/packages/AppSyncUnified.deb",
}
for source in files.values():
    if not source.is_file():
        raise SystemExit(f"Missing release file: {source}")
checksums = {
    "packages/Socket.ipa": "10a291182941a2623cb6e1e0dc7ada5c81087bf06cfae55270482b5a09ea66f1",
    "packages/Substrate.deb": "8dc91a066f088632409fecf65613831b8d6802e3b799f2dc87563c3ea2ed06ca",
    "packages/SafeMode.deb": "86515cb9f6832247dbeae8427b996099dc8759bb1ef1d719c293123f2f531ee1",
    "packages/AppSyncUnified.deb": "0036f28fcbdb165d4f58968a237ca9fe7b6ed33fea25b9a5eb1fc141f6bf5a09",
}
for name, expected in checksums.items():
    if hashlib.sha256(files[name].read_bytes()).hexdigest() != expected:
        raise SystemExit(f"Checksum mismatch: {name}")
output = root / "dist/KidsIOS-Windows.zip"
with ZipFile(output, "w", ZIP_DEFLATED) as archive:
    for name, source in files.items():
        archive.write(source, name)
print(f"Built {output}")
