import argparse
from pathlib import Path
import shutil
import struct
import subprocess
import tempfile

ROOT = Path(__file__).resolve().parents[1]


def build(compiler):
    output = "module vulkan_shaders\nimport vulkan_abi\n\nnative {\n"
    sources = (("mesh.vert", "vert", False), ("mesh.frag", "frag", False),
               ("material.vert", "material_vertex", True), ("material.frag", "material_fragment", True))
    with tempfile.TemporaryDirectory(prefix="sr2-shaders-") as temporary:
        for name, function, module in sources:
            path = Path(temporary) / (name + ".spv")
            subprocess.run([compiler, "-V", "-Os", str(ROOT / "source/dlm/shaders" / name),
                            "-o", str(path)], check=True)
            data = path.read_bytes()
            if len(data) % 4 or data[:4] != b"\x03\x02\x23\x07":
                raise RuntimeError(f"Invalid SPIR-V generated for {name}")
            words = struct.unpack("<" + "I" * (len(data) // 4), data)
            array = f"Array<U32,{len(words)}>"
            if module:
                output += f"    unsafe fn sr2_vk_{function}(loader: OpaqueHandle, device: OpaqueHandle, target: Ptr<U64>) -> I32 {{\n"
                output += f"        let mut code: {array} = array<{array}>(\n"
            else:
                output += f"    fn sr2_vk_{function}_code() -> {array} {{\n        return array<{array}>(\n"
            for offset in range(0, len(words), 8):
                output += "            " + ", ".join(f"U32({hex(word)})" for word in words[offset:offset+8])
                output += ("," if offset + 8 < len(words) else "") + "\n"
            output += "        );\n"
            if module:
                output += "        let mut info: VkShaderModuleCreateInfo = zero<VkShaderModuleCreateInfo>();\n"
                output += "        info.sType = 16;\n        info.codeSize = len(&code) * 4;\n        info.pCode = data(&mut code);\n"
                output += "        return sr2_vkCreateShaderModule(loader, device, as_raw(borrowed_ptr(&mut info)), null<U8>(), target);\n"
            output += "    }\n\n"
    output += "}\n"
    with (ROOT / "source/dlm/vulkan_shaders.dlm").open("w", encoding="utf-8", newline="\n") as source:
        source.write(output)


if __name__ == "__main__":
    parser = argparse.ArgumentParser()
    parser.add_argument("--compiler", default="glslangValidator")
    options = parser.parse_args()
    compiler = shutil.which(options.compiler)
    if not compiler:
        parser.error(f"Cannot find {options.compiler}")
    build(compiler)
