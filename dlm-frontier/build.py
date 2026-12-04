import argparse
import os
from pathlib import Path
import re
import shlex
import shutil
import subprocess
import sys
import zipfile


ROOT = Path(__file__).resolve().parent
WINDOWS = sys.platform == "win32"
SHADERS = ("sky.vert", "sky.frag", "objects.vert", "objects.frag", "particles.comp", "tonemap.frag")


def command(*args, environment=None):
    subprocess.run([os.fspath(arg) for arg in args], cwd=ROOT, env=environment, check=True)


def pkg_config(*args):
    result = subprocess.check_output(["pkg-config", *args, "sdl2", "vulkan"], text=True)
    return shlex.split(result)


def find_executable(option):
    path = shutil.which(os.fspath(option))
    if path:
        return Path(path).resolve()
    sys.exit(f"Cannot find the DLM executable {option}")


def bundle_windows_runtime(binary, compiler):
    objdump = Path(compiler).with_name("objdump.exe")
    if not objdump.is_file():
        objdump = "objdump"
    dll_dirs = [
        binary.parent,
        *(Path(item) for item in os.environ["PATH"].split(os.pathsep) if item),
    ]
    system = {
        "advapi32.dll", "bcrypt.dll", "comctl32.dll", "comdlg32.dll", "crypt32.dll",
        "dinput8.dll", "dwmapi.dll", "dxgi.dll", "gdi32.dll", "imm32.dll", "kernel32.dll",
        "msvcrt.dll", "ntdll.dll", "ole32.dll", "oleaut32.dll", "opengl32.dll", "psapi.dll",
        "secur32.dll", "setupapi.dll", "shell32.dll", "shlwapi.dll", "ucrtbase.dll",
        "user32.dll", "userenv.dll", "version.dll", "vulkan-1.dll", "winmm.dll", "ws2_32.dll",
    }
    scanned = set()
    queue = [binary]
    while queue:
        path = queue.pop()
        if path.name.lower() in scanned:
            continue
        scanned.add(path.name.lower())
        imports = subprocess.check_output([objdump, "-p", path], text=True)
        for name in re.findall(r"DLL Name:\s*([A-Za-z0-9._-]+\.dll)", imports, re.IGNORECASE):
            lowered = name.lower()
            if lowered in scanned or lowered in system or lowered.startswith(("api-ms-", "ext-ms-")):
                continue
            dependency = next((directory / name for directory in dll_dirs if (directory / name).is_file()), None)
            if dependency is None:
                system32 = Path(os.environ.get("SystemRoot", "C:/Windows")) / "System32"
                if (system32 / name).is_file():
                    continue
                sys.exit(f"Runtime dependency missing: {name}")
            artifact = binary.parent / name
            if artifact.resolve() != dependency.resolve():
                shutil.copy2(dependency, artifact)
            queue.append(artifact)


def verify_simulation(dlm, stdlib, work, environment):
    source = ROOT / "src/selftest.dlm"
    executable = work / ("frontier-selftest.exe" if WINDOWS else "frontier-selftest")
    command(dlm, "check", source, "--lib", stdlib, environment=environment)
    command(dlm, "build", source, "--lib", stdlib, "-o", executable, environment=environment)
    command(executable, environment=environment)


def build(options):
    dlm = find_executable(options.dlm)
    stdlib = (options.stdlib or dlm.parent.parent / "lib").resolve()
    if not (stdlib / "std/native_binary.dlm").is_file():
        sys.exit(f"Supply --stdlib with the DLM library directory. Checked {stdlib}")
    out = options.out.resolve()
    out.mkdir(parents=True, exist_ok=True)
    work = out.parent / (out.name + "-objects")
    work.mkdir(parents=True, exist_ok=True)
    compiler = os.environ.get("CC", "gcc")
    environment = dict(os.environ, CC=compiler)
    if options.test or options.test_only:
        verify_simulation(dlm, stdlib, work, environment)
    if options.test_only:
        return

    shader_out = out / "shaders"
    shader_out.mkdir(exist_ok=True)
    for name in SHADERS:
        spv = shader_out / (name + ".spv")
        command("glslangValidator", "-V", "--target-env", "vulkan1.0", ROOT / "shaders" / name, "-o", spv)
        if shutil.which("spirv-val"):
            command("spirv-val", "--target-env", "vulkan1.0", spv)

    objects = []
    flags = pkg_config("--cflags")
    for filename in ("host.c", "vulkan_frame.c"):
        obj = work / (filename + ".o")
        command(compiler, "-std=c11", "-O2", "-Wall", "-Wextra", "-Werror",
                *flags, "-c", ROOT / "platform" / filename, "-o", obj)
        objects += ["--link-object", obj]

    link = []
    for argument in pkg_config("--libs-only-L"):
        link += ["--library-dir", argument[2:]]
    binary = out / ("dlm-frontier.exe" if WINDOWS else "dlm-frontier")
    source = ROOT / "src/main.dlm"
    command(dlm, "check", source, "--lib", stdlib, "--allow-unsafe", environment=environment)
    command(dlm, "build", source, "--lib", stdlib, "--allow-unsafe", "-o", binary,
            *objects, *link, "--library", "SDL2", "--library", "vulkan-1" if WINDOWS else "vulkan",
            environment=environment)
    if WINDOWS:
        bundle_windows_runtime(binary, compiler)
    if options.package:
        options.package.parent.mkdir(parents=True, exist_ok=True)
        with zipfile.ZipFile(options.package, "w", zipfile.ZIP_DEFLATED) as archive:
            for file in sorted(out.rglob("*")):
                if file.is_file():
                    archive.write(file, file.relative_to(out))
            archive.write(ROOT / "README.md", "README.md")
            archive.write(ROOT / "THIRD_PARTY.txt", "THIRD_PARTY.txt")
        with zipfile.ZipFile(options.package) as archive:
            broken = archive.testzip()
            if broken:
                sys.exit(f"Corrupted archive entry: {broken}")
    print(binary)


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description="Build DLM Frontier against SDL2 and Vulkan")
    parser.add_argument("--dlm", default=os.environ.get("DLM_EXE", "dlm"))
    parser.add_argument("--stdlib", type=Path, default=os.environ.get("DLM_STDLIB"))
    parser.add_argument("--out", type=Path, default=ROOT / "build")
    parser.add_argument("--test", action="store_true")
    parser.add_argument("--test-only", action="store_true")
    parser.add_argument("--package", type=Path)
    build(parser.parse_args())
