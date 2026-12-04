import argparse
import os
from pathlib import Path
import re
import shutil
import subprocess
import sys

ROOT = Path(__file__).resolve().parents[1]
WINDOWS = sys.platform == "win32"


def run(*args, environment=None):
    subprocess.run([os.fspath(arg) for arg in args], cwd=ROOT, env=environment, check=True)


def module(dlm, output, test):
    output.mkdir(parents=True, exist_ok=True)
    source = ROOT / "source/dlm/game.dlm"
    run(dlm, "check", source, "--allow-unsafe")
    archive = output / "sr2_dlm.a"
    run(dlm, "build", source, "--allow-unsafe", "--target", "staticlib", "-o", archive)
    if WINDOWS:
        run(dlm, "build", source, "--allow-unsafe", "--target", "sharedlib", "-o", output / "sr2_dlm.dll")
        header = (output / "sr2_dlm.a.h").read_text()
        exports = re.findall(r"\b((?:sr2_|dlm_native_)[A-Za-z0-9_]+)\(", header)
        definition = output / "sr2_dlm.def"
        definition.write_text("LIBRARY sr2_dlm.dll\nEXPORTS\n" + "\n".join(sorted(set(exports))) + "\n")
    if test:
        compiler = os.environ.get("CXX", "g++")
        flags = ["-std=c++11", "-O2", "-ffp-contract=off", "-I", output,
                 "-I", ROOT / "source/util/include"]
        mesh = ROOT / "source/game/util/mesh_generation.cpp"
        reference = output / "sphere-reference.o"
        port = output / "sphere-dlm.o"
        run(compiler, *flags, "-DgenerateSphereMesh=referenceSphereMesh", "-c", mesh, "-o", reference)
        run(compiler, *flags, "-DSR2_DLM", "-c", mesh, "-o", port)
        executable = output / ("conformance.exe" if WINDOWS else "conformance")
        libraries = ["-lws2_32", "-lpthread"] if WINDOWS else ["-lpthread", "-ldl", "-lm"]
        run(compiler, *flags, ROOT / "source/dlm/tests/conformance.cpp", reference, port, archive,
            *libraries, "-o", executable)
        run(executable)


def game(output, jobs):
    if WINDOWS:
        run("lib.exe", "/nologo", "/machine:x64", f"/def:{output / 'sr2_dlm.def'}", f"/out:{output / 'sr2_dlm.lib'}")
        run("msbuild", ROOT / "source/msvc/Star Ruler 2/Star Ruler 2.sln", "/m:2",
            "/t:Star_Ruler_2", "/p:Configuration=Non-Steam Release", "/p:Platform=x64",
            "/p:PlatformToolset=v143", "/p:WindowsTargetPlatformVersion=10.0",
            f"/p:ForceImportBeforeCppTargets={ROOT / 'source/dlm/msvc.props'}",
            f"/p:SR2DlmOutput={output}", "/verbosity:minimal")
        destination = ROOT / "bin/win64"
        shutil.copy2(output / "sr2_dlm.dll", destination)
        compiler = Path(shutil.which(os.environ.get("CC", "gcc")))
        for name in ("libgcc_s_seh-1.dll", "libwinpthread-1.dll"):
            dll = compiler.parent / name
            if dll.is_file():
                shutil.copy2(dll, destination)
    else:
        env = dict(os.environ, NLTO="1")
        run("make", "-f", "source/linux/Makefile", f"-j{jobs}", "CC=g++", "NLTO=1",
            f"DLM_LIB={output / 'sr2_dlm.a'}", "compile", environment=env)


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description="Build the original Star Ruler 2 with migrated DLM engine modules")
    parser.add_argument("--dlm", default=os.environ.get("DLM_EXE", "dlm"))
    parser.add_argument("--out", type=Path, default=ROOT / "obj/dlm")
    parser.add_argument("--test", action="store_true")
    parser.add_argument("--game", action="store_true")
    parser.add_argument("--jobs", type=int, default=2)
    options = parser.parse_args()
    executable = shutil.which(options.dlm)
    if not executable:
        parser.error(f"Cannot find the DLM executable {options.dlm}")
    output = options.out.resolve()
    module(Path(executable).resolve(), output, options.test)
    if options.game:
        game(output, options.jobs)
