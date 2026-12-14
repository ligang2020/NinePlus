#!/usr/bin/env python3
"""Convert the credited Highland GLB into the mobile SceneKit resource.

Use the source link in docs/highland-asset.md. This converter is specific to
that asset, whose meshes are grouped by material rather than by moving part.
"""
import hashlib
import json
import math
import struct
import sys
from pathlib import Path

source, destination = map(Path, sys.argv[1:])
raw = source.read_bytes()
assert raw[:4] == b'glTF'
header_length = struct.unpack_from('<I', raw, 12)[0]
gltf = json.loads(raw[20:20 + header_length])
binary = memoryview(raw)[28 + header_length:]
source_hash = hashlib.sha256(raw).hexdigest()
if source_hash != '6ef6933d93ee0812d4049446a38e9b46273cab03b21be1e2ef1d502eccdb684b':
    raise ValueError('Use the original GLB revision linked in docs/highland-asset.md.')


def view(index):
    item = gltf['bufferViews'][index]
    offset = item.get('byteOffset', 0)
    return binary[offset:offset + item['byteLength']]


def accessor(index, fmt):
    item = gltf['accessors'][index]
    stride = gltf['bufferViews'][item['bufferView']].get('byteStride', struct.calcsize(fmt))
    data = view(item['bufferView'])
    return [struct.unpack_from(fmt, data, item.get('byteOffset', 0) + i * stride)
            for i in range(item['count'])]


scale = 4.72 / (3.49033 + 14.0234)
wheels = [(-10.4285, -12.921), (-10.4295, -6.938), (0.2325, -12.895), (0.2315, -6.970)]


def point(x, y, z):
    return [(x + 5.2665) * scale, z * scale, -(y + 9.9304) * scale]


payload = bytearray()
hinges = {
    'frontLeft': (0.90, 0.59, -0.83),
    'frontRight': (0.90, 0.59, 0.83),
    'rearLeft': (-0.22, 0.59, -0.85),
    'rearRight': (-0.22, 0.59, 0.85),
    'frunk': (1.14, 0.86, 0),
    'trunk': (-1.92, 1.09, 0),
}
manifest = {'mesh': [], 'textures': [], 'pivots': [point(x, y, 1.28056) for x, y in wheels],
            'hinges': hinges}


def components(vertices, faces, weld_digits=None):
    """Assign a connected-component ID to each triangle in source order."""
    parents = list(range(len(faces)))

    def root(i):
        while parents[i] != i:
            parents[i] = parents[parents[i]]
            i = parents[i]
        return i

    keys = (range(len(vertices)) if weld_digits is None else
            [tuple(round(c, weld_digits) for c in vertex) for vertex in vertices])
    seen = {}
    for i, face in enumerate(faces):
        for vertex in face:
            other = seen.setdefault(keys[vertex], i)
            parents[root(other)] = root(i)
    numbered = {}
    return [numbered.setdefault(root(i), len(numbered)) for i in range(len(faces))]


# Source mesh IDs and welded component IDs from the pinned model. Explicit
# assignment preserves the window seals, handles and door cards across materials.
MOVING_COMPONENTS = {
    3: {'rearLeft': (0,), 'rearRight': (1,)},
    4: {'rearLeft': (0, 1, 2), 'rearRight': (3, 4, 5),
        'frontLeft': (6, 7, 8, 9), 'frontRight': (10, 11, 12, 13)},
    5: {'rearLeft': (0,), 'frontLeft': (1,)},
    6: {'frontLeft': (0,), 'frontRight': (1,)},
    7: {'rearRight': (0,), 'frontRight': (1,)},
    9: {'frunk': (0,), 'rearLeft': (3, 7), 'frontLeft': (10, 11),
        'frontRight': (14,)},
    10: {'frunk': (0, 1), 'frontLeft': (2,), 'frontRight': (3,), 'trunk': (8, 11)},
    11: {'frunk': (105,), 'rearLeft': (239,), 'rearRight': (237,),
         'frontLeft': (259, 266, 267), 'frontRight': (235, 236, 268)},
    14: {'trunk': (0, 1, 2, 3, 6, 7, 8)},
    15: {'trunk': (2, 5)},
}

# The lid and rear surround touch at several vertices in the source. Use
# unwelded UV islands for the deck, lip and outer face below the lip.
TRUNK_SHELL = {326, 327, 328, 329, 330, 351, 352, 397, 398, 401}



def append(data):
    extent = [len(payload), len(data)]
    payload.extend(data)
    return extent


for texture in gltf['textures']:
    manifest['textures'].append(append(view(gltf['images'][texture['source']]['bufferView'])))

for mesh_id, mesh in enumerate(gltf['meshes']):
    for primitive in mesh['primitives']:
        attributes = primitive['attributes']
        positions = accessor(attributes['POSITION'], '<3f')
        normals = accessor(attributes['NORMAL'], '<3f')
        index_type = gltf['accessors'][primitive['indices']]['componentType']
        values = [v[0] for v in accessor(primitive['indices'], {5121: '<B', 5123: '<H', 5125: '<I'}[index_type])]
        faces = [values[i:i + 3] for i in range(0, len(values), 3)]
        normalized = [point(*p) for p in positions]
        part_map = {component: part for part, ids in MOVING_COMPONENTS.get(mesh_id, {}).items()
                    for component in ids}
        welded = components(normalized, faces, 4) if part_map else [None] * len(faces)
        fine = components(normalized, faces, 6) if mesh_id == 9 else None
        islands = components(normalized, faces) if mesh_id == 9 else None
        texcoords = accessor(attributes['TEXCOORD_0'], '<2f') if 'TEXCOORD_0' in attributes else None
        material = primitive['material']
        groups = {}
        for i, face in enumerate(faces):
            x, y, z = (sum(positions[j][axis] for j in face) / 3 for axis in range(3))
            wheel = (2 if x > -5.35 else 0) + (1 if y > -9.93 else 0)
            cx, cy = wheels[wheel]
            within_wheel = abs(y - cy) < 0.62 and (x - cx)**2 + (z - 1.28056)**2 < 1.22**2
            part = f'wheel{wheel}' if material in (12, 16) or (material == 11 and within_wheel) else 'body'
            part = part_map.get(welded[i], part)
            if mesh_id == 9:
                if fine[i] == 14:
                    part = 'frontRight'
                elif fine[i] == 6:
                    part = 'rearRight'
                elif islands[i] in TRUNK_SHELL:
                    part = 'trunk'
            if mesh_id == 11 and x < -12.45 and 0.61 < z * scale < 0.74:
                # Lettering follows the face of the lid. Keep bumper and trim fixed.
                if welded[i] in range(12, 24):
                    part = 'trunk'
            if mesh_id == 15 and part == 'trunk':
                part = 'taillight'
            if mesh_id == 1:
                part = 'screen'
            if mesh_id == 7 and welded[i] not in (0, 1, 2, 5):
                part = 'headlightLens'
            if material == 15 and x > 1.42 and abs(y + 9.93) > 1.75 and z > 2.07:
                part = 'headlight'
            groups.setdefault(part, []).extend(face)

        for part, indices in groups.items():
            remap = {old: new for new, old in enumerate(dict.fromkeys(indices))}
            origin = manifest['pivots'][int(part[-1])] if part.startswith('wheel') else hinges.get(part, (0, 0, 0))
            assert len(remap) <= 65536
            vertices = bytearray()
            for index in remap:
                x, y, z = normalized[index]
                nx, ny, nz = normals[index]
                u, v = texcoords[index] if texcoords else (0, 0)
                if material == 9:
                    # Map original body-space coordinates before subtracting hinge pivots.
                    # The hood lies near v=0.5 and both flanks are mirrored about it.
                    u = x / 4.8 + 0.5
                    v = math.atan2(z, max(0.03, y - 0.25)) / math.pi * 0.48 + 0.5
                vertices.extend(struct.pack('<8f', x - origin[0], y - origin[1], z - origin[2], nx, nz, -ny, u, v))
            faces = struct.pack(f'<{len(indices)}H', *(remap[i] for i in indices))
            manifest['mesh'].append({'part': part, 'material': material,
                                     'vertices': append(vertices), 'indices': append(faces)})

manifest['materials'] = gltf['materials']
metadata = json.dumps(manifest, separators=(',', ':')).encode()
destination.parent.mkdir(parents=True, exist_ok=True)
destination.write_bytes(struct.pack('<I', len(metadata)) + metadata + payload)
print(f'{destination}: {len(manifest["mesh"])} parts, {destination.stat().st_size:,} bytes')
print(f'Source SHA-256: {hashlib.sha256(raw).hexdigest()}')
