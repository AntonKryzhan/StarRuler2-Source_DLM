import argparse
import os
from pathlib import Path
import re
import shutil
import subprocess
import sys
import zipfile

ROOT = Path(__file__).resolve().parents[1]
WINDOWS = sys.platform == "win32"


def run(*args, environment=None):
    subprocess.run([os.fspath(arg) for arg in args], cwd=ROOT, env=environment, check=True)


def module(dlm, output, test):
    output.mkdir(parents=True, exist_ok=True)
    source = ROOT / "source/dlm/game.dlm"
    run(dlm, "check", source, "--allow-unsafe")
    include = os.environ.get("VULKAN_INCLUDE", "")
    vulkan_flags = ["-I", include] if include else []
    loader = output / "vulkan-loader.o"
    run(os.environ.get("CC", "gcc"), "-std=c11", "-O2", *([] if WINDOWS else ["-fPIC"]),
        *vulkan_flags, "-c", ROOT / "source/dlm/vulkan_loader.c", "-o", loader)
    archive = output / "sr2_dlm.a"
    run(dlm, "build", source, "--allow-unsafe", "--target", "staticlib", "--link-object", loader, "-o", archive)
    if WINDOWS:
        run(dlm, "build", source, "--allow-unsafe", "--target", "sharedlib", "--link-object", loader, "-o", output / "sr2_dlm.dll")
        header = (output / "sr2_dlm.a.h").read_text()
        exports = re.findall(r"\b((?:sr2_|dlm_native_)[A-Za-z0-9_]+)\(", header)
        definition = output / "sr2_dlm.def"
        definition.write_text("LIBRARY sr2_dlm.dll\nEXPORTS\n" + "\n".join(sorted(set(exports))) + "\n")
    if test:
        compiler = os.environ.get("CXX", "g++")
        flags = ["-std=gnu++11", "-O2", "-ffp-contract=off", "-I", output,
                 "-I", ROOT / "source/util/include", "-I", ROOT / "source/game",
                 "-I", ROOT / "source/os/include", *vulkan_flags]
        mesh = ROOT / "source/game/util/mesh_generation.cpp"
        reference = output / "sphere-reference.o"
        port = output / "sphere-dlm.o"
        run(compiler, *flags, "-DgenerateSphereMesh=referenceSphereMesh", "-c", mesh, "-o", reference)
        run(compiler, *flags, "-DSR2_DLM", "-c", mesh, "-o", port)
        camera = ROOT / "source/game/render/camera.cpp"
        camera_reference = output / "camera-reference.o"
        camera_port = output / "camera-dlm.o"
        camera_test = output / "camera-test.o"
        shutil.copyfile(ROOT / "source/game/render/camera.h", output / "camera-reference.h")
        run(compiler, *flags, "-DCamera=ReferenceCamera", "-c", camera, "-o", camera_reference)
        run(compiler, *flags, "-DSR2_DLM", "-c", camera, "-o", camera_port)
        run(compiler, *flags, "-DSR2_DLM", "-c", ROOT / "source/dlm/tests/camera.cpp", "-o", camera_test)
        executable = output / ("conformance.exe" if WINDOWS else "conformance")
        libraries = ["-lws2_32", "-lpthread"] if WINDOWS else ["-lpthread", "-ldl", "-lm"]
        run(compiler, *flags, ROOT / "source/dlm/tests/conformance.cpp", reference, port,
            camera_reference, camera_port, camera_test, ROOT / "source/dlm/tests/vulkan_abi.cpp",
            ROOT / "source/dlm/tests/vulkan.cpp", ROOT / "source/dlm/tests/materials.cpp",
            ROOT / "source/dlm/tests/vulkan_resources.cpp", archive,
            *libraries, "-o", executable)
        run(executable)


def game(output, jobs):
    if WINDOWS:
        run("lib.exe", "/nologo", "/machine:x64", f"/def:{output / 'sr2_dlm.def'}", f"/out:{output / 'sr2_dlm.lib'}")
        run("msbuild", ROOT / "source/msvc/Star Ruler 2/Star Ruler 2.sln", "/m:2",
            "/t:Build", "/p:Configuration=Non-Steam Release", "/p:Platform=x64",
            "/p:PlatformToolset=v143", "/p:WindowsTargetPlatformVersion=10.0",
            f"/p:ForceImportBeforeCppTargets={ROOT / 'source/dlm/msvc.props'}",
            f"/p:SR2DlmOutput={output}", "/verbosity:minimal")
        destination = ROOT / "bin/win64"
        shutil.copy2(output / "sr2_dlm.dll", destination)
        compiler = Path(shutil.which(os.environ.get("CC", "gcc")))
        directories = [compiler.parent, Path(os.environ["SystemRoot"]) / "System32"]
        for name in ("libgcc_s_seh-1.dll", "libwinpthread-1.dll", "msvcr100.dll", "msvcp100.dll", "vcruntime140.dll"):
            source = next((directory / name for directory in directories if (directory / name).is_file()), None)
            if source:
                shutil.copy2(source, destination)
    else:
        env = dict(os.environ, NLTO="1")
        run("make", "-f", "source/linux/Makefile", f"-j{jobs}", "CC=g++", "NLTO=1",
            f"DLM_LIB={output / 'sr2_dlm.a'}", "compile", environment=env)


def package_runtime(destination):
    runtime = "bin/win64" if WINDOWS else "bin/lin64"
    executable = "Star Ruler 2.exe" if WINDOWS else "StarRuler2.bin"
    if not (ROOT / runtime / executable).is_file():
        raise RuntimeError("The complete original game has not been built")
    files = []
    for directory in ("data", "scripts", "maps", "mods", "locales", runtime):
        files.extend(p for p in (ROOT / directory).rglob("*") if p.is_file())
    launcher = "Star Ruler 2.exe" if WINDOWS else "StarRuler2.sh"
    files.extend(ROOT / name for name in (launcher, "COPYING", "credits.txt"))
    files.extend(p for p in (ROOT / "source").rglob("*")
                 if p.is_file() and p.name.lower().startswith(("license", "copying")))
    destination = destination.resolve()
    destination.parent.mkdir(parents=True, exist_ok=True)
    with zipfile.ZipFile(destination, "w", zipfile.ZIP_DEFLATED, compresslevel=6) as archive:
        for path in sorted(set(files)):
            archive.write(path, path.relative_to(ROOT))
    with zipfile.ZipFile(destination) as archive:
        broken = archive.testzip()
        if broken:
            raise RuntimeError(f"Corrupt game archive entry {broken}")
        for required in (f"{runtime}/{executable}", launcher, "data/game_config.txt", "scripts/server/game_start.as"):
            archive.getinfo(required)
    print(f"Verified complete game archive {destination}")


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description="Build the original Star Ruler 2 with migrated DLM engine modules")
    parser.add_argument("--dlm", default=os.environ.get("DLM_EXE", "dlm"))
    parser.add_argument("--out", type=Path, default=ROOT / "obj/dlm")
    parser.add_argument("--test", action="store_true")
    parser.add_argument("--game", action="store_true")
    parser.add_argument("--jobs", type=int, default=2)
    parser.add_argument("--package", type=Path)
    options = parser.parse_args()
    executable = shutil.which(options.dlm)
    if not executable:
        parser.error(f"Cannot find the DLM executable {options.dlm}")
    output = options.out.resolve()
    module(Path(executable).resolve(), output, options.test)
    if options.game:
        game(output, options.jobs)
    if options.package:
        package_runtime(options.package)
