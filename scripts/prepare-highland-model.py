#!/usr/bin/env python3
"""Convert the credited Highland GLB into the mobile SceneKit resource.

Use the source link in docs/highland-asset.md. This converter is specific to
that asset, whose meshes are grouped by material rather than by moving part.
"""
import hashlib
import json
import struct
import sys
from pathlib import Path

source, destination = map(Path, sys.argv[1:])
raw = source.read_bytes()
assert raw[:4] == b'glTF'
header_length = struct.unpack_from('<I', raw, 12)[0]
gltf = json.loads(raw[20:20 + header_length])
binary = memoryview(raw)[28 + header_length:]
assert gltf['asset']['extras']['title'] == '2024 Tesla Model 3'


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
manifest = {'mesh': [], 'textures': [], 'pivots': [point(x, y, 1.28056) for x, y in wheels]}


def append(data):
    extent = [len(payload), len(data)]
    payload.extend(data)
    return extent


for texture in gltf['textures']:
    manifest['textures'].append(append(view(gltf['images'][texture['source']]['bufferView'])))

for mesh in gltf['meshes']:
    for primitive in mesh['primitives']:
        attributes = primitive['attributes']
        positions = accessor(attributes['POSITION'], '<3f')
        normals = accessor(attributes['NORMAL'], '<3f')
        values = accessor(primitive['indices'], '<I')
        texcoords = accessor(attributes['TEXCOORD_0'], '<2f') if 'TEXCOORD_0' in attributes else None
        material = primitive['material']
        groups = {}
        for i in range(0, len(values), 3):
            face = tuple(value[0] for value in values[i:i + 3])
            x, y, z = (sum(positions[j][axis] for j in face) / 3 for axis in range(3))
            wheel = (2 if x > -5.35 else 0) + (1 if y > -9.93 else 0)
            cx, cy = wheels[wheel]
            within_wheel = abs(y - cy) < 0.62 and (x - cx)**2 + (z - 1.28056)**2 < 1.22**2
            part = f'wheel{wheel}' if material in (12, 16) or (material == 11 and within_wheel) else 'body'
            if material == 15 and x > 1.42 and abs(y + 9.93) > 1.75 and z > 2.07:
                part = 'headlight'
            groups.setdefault(part, []).extend(face)

        for part, indices in groups.items():
            remap = {old: new for new, old in enumerate(dict.fromkeys(indices))}
            origin = manifest['pivots'][int(part[-1])] if part.startswith('wheel') else (0, 0, 0)
            assert len(remap) <= 65536
            vertices = bytearray()
            for index in remap:
                x, y, z = point(*positions[index])
                nx, ny, nz = normals[index]
                u, v = texcoords[index] if texcoords else (0, 0)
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
