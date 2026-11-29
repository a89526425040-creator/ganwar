import { NodeIO } from "@gltf-transform/core";
import { ALL_EXTENSIONS } from "@gltf-transform/extensions";
import { dequantize } from "@gltf-transform/functions";
import { MeshoptDecoder } from "meshoptimizer";

const files = [
  "assets/maps/tactical-hill-town.glb",
  "assets/weapons/assault-rifle.glb",
  "assets/weapons/service-pistol.glb",
  "assets/characters/counter-terrorist.glb",
  "assets/characters/terrorist.glb",
];

await MeshoptDecoder.ready;

const io = new NodeIO()
  .registerExtensions(ALL_EXTENSIONS)
  .registerDependencies({ "meshopt.decoder": MeshoptDecoder });

for (const path of files) {
  const document = await io.read(path);

  // Decode Meshopt data on read, then remove the extension metadata.
  for (const extension of document.getRoot().listExtensionsUsed()) {
    if (extension.extensionName === "EXT_meshopt_compression") {
      extension.dispose();
    }
  }

  // Convert quantized vertex attributes back to standard glTF float attributes.
  await document.transform(dequantize());
  await io.write(path, document);

  // Read the result again and fail early if unsupported compression remains.
  const verified = await io.read(path);
  const remaining = verified.getRoot().listExtensionsUsed()
    .map((extension) => extension.extensionName)
    .filter((name) =>
      name === "EXT_meshopt_compression" || name === "KHR_mesh_quantization"
    );

  if (remaining.length > 0) {
    throw new Error(`Unsupported glTF extensions remain in ${path}: ${remaining.join(", ")}`);
  }

  console.log(`Godot-compatible GLB: ${path}`);
}
