// SPDX-FileCopyrightText: Copyright (C) 2024-2025 沉默の金 <cmzj@cmzj.org>
// SPDX-License-Identifier: GPL-3.0-only
//
// 3DES (DES-EDE-EDE) ECB single-block decryption for QQ Music cloud QRC.
//
// Source: `LDDC\core\decryptor\__init__.py:qrc_decrypt(QrcType.CLOUD)` and
// `LDDC\core\decryptor\tripledes.py:tripledes_crypt`.
//
// IMPORTANT: QQ Music's cloud QRC ciphertext is NOT standard FIPS 3DES-EDE
// This is a faithful port of LDDC's pure-Python `tripledes.py` implementation.

import 'dart:convert';
import 'dart:typed_data';

/// Default QQ cloud QRC key (24 bytes, DES-EDE-EDE).
final List<int> qrcCloudKey = utf8.encode(r'!@#)(*$%123ZXC!@!@#)(NHL');

const int _desBlockSize = 8;

const List<List<int>> _sbox = <List<int>>[
  <int>[
    14, 4, 13, 1, 2, 15, 11, 8, 3, 10, 6, 12, 5, 9, 0, 7,
    0, 15, 7, 4, 14, 2, 13, 1, 10, 6, 12, 11, 9, 5, 3, 8,
    4, 1, 14, 8, 13, 6, 2, 11, 15, 12, 9, 7, 3, 10, 5, 0,
    15, 12, 8, 2, 4, 9, 1, 7, 5, 11, 3, 14, 10, 0, 6, 13,
  ],
  <int>[
    15, 1, 8, 14, 6, 11, 3, 4, 9, 7, 2, 13, 12, 0, 5, 10,
    3, 13, 4, 7, 15, 2, 8, 15, 12, 0, 1, 10, 6, 9, 11, 5,
    0, 14, 7, 11, 10, 4, 13, 1, 5, 8, 12, 6, 9, 3, 2, 15,
    13, 8, 10, 1, 3, 15, 4, 2, 11, 6, 7, 12, 0, 5, 14, 9,
  ],
  <int>[
    10, 0, 9, 14, 6, 3, 15, 5, 1, 13, 12, 7, 11, 4, 2, 8,
    13, 7, 0, 9, 3, 4, 6, 10, 2, 8, 5, 14, 12, 11, 15, 1,
    13, 6, 4, 9, 8, 15, 3, 0, 11, 1, 2, 12, 5, 10, 14, 7,
    1, 10, 13, 0, 6, 9, 8, 7, 4, 15, 14, 3, 11, 5, 2, 12,
  ],
  <int>[
    7, 13, 14, 3, 0, 6, 9, 10, 1, 2, 8, 5, 11, 12, 4, 15,
    13, 8, 11, 5, 6, 15, 0, 3, 4, 7, 2, 12, 1, 10, 14, 9,
    10, 6, 9, 0, 12, 11, 7, 13, 15, 1, 3, 14, 5, 2, 8, 4,
    3, 15, 0, 6, 10, 10, 13, 8, 9, 4, 5, 11, 12, 7, 2, 14,
  ],
  <int>[
    2, 12, 4, 1, 7, 10, 11, 6, 8, 5, 3, 15, 13, 0, 14, 9,
    14, 11, 2, 12, 4, 7, 13, 1, 5, 0, 15, 10, 3, 9, 8, 6,
    4, 2, 1, 11, 10, 13, 7, 8, 15, 9, 12, 5, 6, 3, 0, 14,
    11, 8, 12, 7, 1, 14, 2, 13, 6, 15, 0, 9, 10, 4, 5, 3,
  ],
  <int>[
    12, 1, 10, 15, 9, 2, 6, 8, 0, 13, 3, 4, 14, 7, 5, 11,
    10, 15, 4, 2, 7, 12, 9, 5, 6, 1, 13, 14, 0, 11, 3, 8,
    9, 14, 15, 5, 2, 8, 12, 3, 7, 0, 4, 10, 1, 13, 11, 6,
    4, 3, 2, 12, 9, 5, 15, 10, 11, 14, 1, 7, 6, 0, 8, 13,
  ],
  <int>[
    4, 11, 2, 14, 15, 0, 8, 13, 3, 12, 9, 7, 5, 10, 6, 1,
    13, 0, 11, 7, 4, 9, 1, 10, 14, 3, 5, 12, 2, 15, 8, 6,
    1, 4, 11, 13, 12, 3, 7, 14, 10, 15, 6, 8, 0, 5, 9, 2,
    6, 11, 13, 8, 1, 4, 10, 7, 9, 5, 0, 15, 14, 2, 3, 12,
  ],
  <int>[
    13, 2, 8, 4, 6, 15, 11, 1, 10, 9, 3, 14, 5, 0, 12, 7,
    1, 15, 13, 8, 10, 3, 7, 4, 12, 5, 6, 11, 0, 14, 9, 2,
    7, 11, 4, 1, 9, 12, 14, 2, 0, 6, 10, 13, 15, 3, 5, 8,
    2, 1, 14, 7, 4, 10, 8, 13, 15, 12, 9, 0, 3, 5, 6, 11,
  ],
];

const List<int> _initialPermutation = <int>[
  57, 49, 41, 33, 25, 17, 9, 1,
  59, 51, 43, 35, 27, 19, 11, 3,
  61, 53, 45, 37, 29, 21, 13, 5,
  63, 55, 47, 39, 31, 23, 15, 7,
  56, 48, 40, 32, 24, 16, 8, 0,
  58, 50, 42, 34, 26, 18, 10, 2,
  60, 52, 44, 36, 28, 20, 12, 4,
  62, 54, 46, 38, 30, 22, 14, 6,
];

const List<int> _keyPermC = <int>[
  56, 48, 40, 32, 24, 16, 8, 0,
  57, 49, 41, 33, 25, 17, 9, 1,
  58, 50, 42, 34, 26, 18, 10, 2,
  59, 51, 43, 35,
];

const List<int> _keyPermD = <int>[
  62, 54, 46, 38, 30, 22, 14, 6,
  61, 53, 45, 37, 29, 21, 13, 5,
  60, 52, 44, 36, 28, 20, 12, 4,
  27, 19, 11, 3,
];

const List<int> _keyCompression = <int>[
  13, 16, 10, 23, 0, 4, 2, 27,
  14, 5, 20, 9, 22, 18, 11, 3,
  25, 7, 15, 6, 26, 19, 12, 1,
  40, 51, 30, 36, 46, 54, 29, 39,
  50, 44, 32, 47, 43, 48, 38, 55,
  33, 52, 45, 41, 49, 35, 28, 31,
];

const List<int> _keyRoundShift = <int>[
  1, 1, 2, 2, 2, 2, 2, 2, 1, 2, 2, 2, 2, 2, 2, 1,
];

/// Reads bit [b] (0-indexed) from [a] using LDDC's 4-byte word layout.
int _bitnum(List<int> a, int b, int c) {
  final byteIndex = (b ~/ 32) * 4 + 3 - (b % 32) ~/ 8;
  return ((a[byteIndex] >> (7 - b % 8)) & 1) << c;
}

int _bitnumIntr(int a, int b, int c) => ((a >> (31 - b)) & 1) << c;

int _bitnumIntl(int a, int b, int c) => ((a << b) & 0x80000000) >> c;

int _sboxBit(int a) => (a & 32) | ((a & 31) >> 1) | ((a & 1) << 4);

(int, int) _initialPermutationOf(List<int> input) {
  var s0 = 0;
  var s1 = 0;
  for (var i = 0; i < 32; i++) {
    s0 |= _bitnum(input, _initialPermutation[i], 31 - i);
  }
  for (var i = 0; i < 32; i++) {
    s1 |= _bitnum(input, _initialPermutation[32 + i], 31 - i);
  }
  return (s0, s1);
}

List<int> _inversePermutation(int s0, int s1) {
  final data = List<int>.filled(8, 0);
  data[3] =
      _bitnumIntr(s1, 7, 7) |
      _bitnumIntr(s0, 7, 6) |
      _bitnumIntr(s1, 15, 5) |
      _bitnumIntr(s0, 15, 4) |
      _bitnumIntr(s1, 23, 3) |
      _bitnumIntr(s0, 23, 2) |
      _bitnumIntr(s1, 31, 1) |
      _bitnumIntr(s0, 31, 0);
  data[2] =
      _bitnumIntr(s1, 6, 7) |
      _bitnumIntr(s0, 6, 6) |
      _bitnumIntr(s1, 14, 5) |
      _bitnumIntr(s0, 14, 4) |
      _bitnumIntr(s1, 22, 3) |
      _bitnumIntr(s0, 22, 2) |
      _bitnumIntr(s1, 30, 1) |
      _bitnumIntr(s0, 30, 0);
  data[1] =
      _bitnumIntr(s1, 5, 7) |
      _bitnumIntr(s0, 5, 6) |
      _bitnumIntr(s1, 13, 5) |
      _bitnumIntr(s0, 13, 4) |
      _bitnumIntr(s1, 21, 3) |
      _bitnumIntr(s0, 21, 2) |
      _bitnumIntr(s1, 29, 1) |
      _bitnumIntr(s0, 29, 0);
  data[0] =
      _bitnumIntr(s1, 4, 7) |
      _bitnumIntr(s0, 4, 6) |
      _bitnumIntr(s1, 12, 5) |
      _bitnumIntr(s0, 12, 4) |
      _bitnumIntr(s1, 20, 3) |
      _bitnumIntr(s0, 20, 2) |
      _bitnumIntr(s1, 28, 1) |
      _bitnumIntr(s0, 28, 0);
  data[7] =
      _bitnumIntr(s1, 3, 7) |
      _bitnumIntr(s0, 3, 6) |
      _bitnumIntr(s1, 11, 5) |
      _bitnumIntr(s0, 11, 4) |
      _bitnumIntr(s1, 19, 3) |
      _bitnumIntr(s0, 19, 2) |
      _bitnumIntr(s1, 27, 1) |
      _bitnumIntr(s0, 27, 0);
  data[6] =
      _bitnumIntr(s1, 2, 7) |
      _bitnumIntr(s0, 2, 6) |
      _bitnumIntr(s1, 10, 5) |
      _bitnumIntr(s0, 10, 4) |
      _bitnumIntr(s1, 18, 3) |
      _bitnumIntr(s0, 18, 2) |
      _bitnumIntr(s1, 26, 1) |
      _bitnumIntr(s0, 26, 0);
  data[5] =
      _bitnumIntr(s1, 1, 7) |
      _bitnumIntr(s0, 1, 6) |
      _bitnumIntr(s1, 9, 5) |
      _bitnumIntr(s0, 9, 4) |
      _bitnumIntr(s1, 17, 3) |
      _bitnumIntr(s0, 17, 2) |
      _bitnumIntr(s1, 25, 1) |
      _bitnumIntr(s0, 25, 0);
  data[4] =
      _bitnumIntr(s1, 0, 7) |
      _bitnumIntr(s0, 0, 6) |
      _bitnumIntr(s1, 8, 5) |
      _bitnumIntr(s0, 8, 4) |
      _bitnumIntr(s1, 16, 3) |
      _bitnumIntr(s0, 16, 2) |
      _bitnumIntr(s1, 24, 1) |
      _bitnumIntr(s0, 24, 0);
  return data;
}

int _f(int state, List<int> key) {
  final t1 =
      _bitnumIntl(state, 31, 0) |
      ((state & 0xf0000000) >> 1) |
      _bitnumIntl(state, 4, 5) |
      _bitnumIntl(state, 3, 6) |
      ((state & 0x0f000000) >> 3) |
      _bitnumIntl(state, 8, 11) |
      _bitnumIntl(state, 7, 12) |
      ((state & 0x00f00000) >> 5) |
      _bitnumIntl(state, 12, 17) |
      _bitnumIntl(state, 11, 18) |
      ((state & 0x000f0000) >> 7) |
      _bitnumIntl(state, 16, 23);

  final t2 =
      _bitnumIntl(state, 15, 0) |
      ((state & 0x0000f000) << 15) |
      _bitnumIntl(state, 20, 5) |
      _bitnumIntl(state, 19, 6) |
      ((state & 0x00000f00) << 13) |
      _bitnumIntl(state, 24, 11) |
      _bitnumIntl(state, 23, 12) |
      ((state & 0x000000f0) << 11) |
      _bitnumIntl(state, 28, 17) |
      _bitnumIntl(state, 27, 18) |
      ((state & 0x0000000f) << 9) |
      _bitnumIntl(state, 0, 23);

  final lrgstate = <int>[
    ((t1 >> 24) & 0x000000ff) ^ key[0],
    ((t1 >> 16) & 0x000000ff) ^ key[1],
    ((t1 >> 8) & 0x000000ff) ^ key[2],
    ((t2 >> 24) & 0x000000ff) ^ key[3],
    ((t2 >> 16) & 0x000000ff) ^ key[4],
    ((t2 >> 8) & 0x000000ff) ^ key[5],
  ];

  final out =
      (_sbox[0][_sboxBit(lrgstate[0] >> 2)] << 28) |
      (_sbox[1][_sboxBit(((lrgstate[0] & 0x03) << 4) | (lrgstate[1] >> 4))]
          << 24) |
      (_sbox[2][_sboxBit(((lrgstate[1] & 0x0f) << 2) | (lrgstate[2] >> 6))]
          << 20) |
      (_sbox[3][_sboxBit(lrgstate[2] & 0x3f)] << 16) |
      (_sbox[4][_sboxBit(lrgstate[3] >> 2)] << 12) |
      (_sbox[5][_sboxBit(((lrgstate[3] & 0x03) << 4) | (lrgstate[4] >> 4))]
          << 8) |
      (_sbox[6][_sboxBit(((lrgstate[4] & 0x0f) << 2) | (lrgstate[5] >> 6))]
          << 4) |
      _sbox[7][_sboxBit(lrgstate[5] & 0x3f)];

  return _bitnumIntl(out, 15, 0) |
      _bitnumIntl(out, 6, 1) |
      _bitnumIntl(out, 19, 2) |
      _bitnumIntl(out, 20, 3) |
      _bitnumIntl(out, 28, 4) |
      _bitnumIntl(out, 11, 5) |
      _bitnumIntl(out, 27, 6) |
      _bitnumIntl(out, 16, 7) |
      _bitnumIntl(out, 0, 8) |
      _bitnumIntl(out, 14, 9) |
      _bitnumIntl(out, 22, 10) |
      _bitnumIntl(out, 25, 11) |
      _bitnumIntl(out, 4, 12) |
      _bitnumIntl(out, 17, 13) |
      _bitnumIntl(out, 30, 14) |
      _bitnumIntl(out, 9, 15) |
      _bitnumIntl(out, 1, 16) |
      _bitnumIntl(out, 7, 17) |
      _bitnumIntl(out, 23, 18) |
      _bitnumIntl(out, 13, 19) |
      _bitnumIntl(out, 31, 20) |
      _bitnumIntl(out, 26, 21) |
      _bitnumIntl(out, 2, 22) |
      _bitnumIntl(out, 8, 23) |
      _bitnumIntl(out, 18, 24) |
      _bitnumIntl(out, 12, 25) |
      _bitnumIntl(out, 29, 26) |
      _bitnumIntl(out, 5, 27) |
      _bitnumIntl(out, 21, 28) |
      _bitnumIntl(out, 10, 29) |
      _bitnumIntl(out, 3, 30) |
      _bitnumIntl(out, 24, 31);
}

List<int> _crypt(List<int> inputData, List<List<int>> key) {
  var (s0, s1) = _initialPermutationOf(inputData);
  for (var idx = 0; idx < 15; idx++) {
    final previousS1 = s1;
    s1 = _f(s1, key[idx]) ^ s0;
    s0 = previousS1;
  }
  s0 = _f(s1, key[15]) ^ s0;
  return _inversePermutation(s0, s1);
}

List<List<int>> _keySchedule(List<int> key, bool encrypt) {
  final schedule = <List<int>>[
    for (var i = 0; i < 16; i++) List<int>.filled(6, 0),
  ];
  var c = 0;
  for (var i = 0; i < 28; i++) {
    c += _bitnum(key, _keyPermC[i], 31 - i);
  }
  var d = 0;
  for (var i = 0; i < 28; i++) {
    d += _bitnum(key, _keyPermD[i], 31 - i);
  }

  for (var i = 0; i < 16; i++) {
    final shift = _keyRoundShift[i];
    c = ((c << shift) | (c >> (28 - shift))) & 0xfffffff0;
    d = ((d << shift) | (d >> (28 - shift))) & 0xfffffff0;

    final togen = encrypt ? i : 15 - i;
    final round = schedule[togen];
    for (var j = 0; j < 24; j++) {
      round[j ~/ 8] |= _bitnumIntr(c, _keyCompression[j], 7 - (j % 8));
    }
    for (var j = 24; j < 48; j++) {
      round[j ~/ 8] |= _bitnumIntr(
        d,
        _keyCompression[j] - 27,
        7 - (j % 8),
      );
    }
  }
  return schedule;
}

List<List<List<int>>> _tripledesKeySetup(List<int> key, bool encrypt) {
  final k1 = key.sublist(0, 8);
  final k2 = key.sublist(8, 16);
  final k3 = key.length == 24 ? key.sublist(16, 24) : k1;
  if (encrypt) {
    return <List<List<int>>>[
      _keySchedule(k1, true),
      _keySchedule(k2, false),
      _keySchedule(k3, true),
    ];
  }
  return <List<List<int>>>[
    _keySchedule(k3, false),
    _keySchedule(k2, true),
    _keySchedule(k1, false),
  ];
}

Uint8List _expandAndValidateKey(List<int> key, List<int> input, String what) {
  if (key.length != 24 && key.length != 16) {
    throw ArgumentError('3DES key must be 16 or 24 bytes (got ${key.length})');
  }
  if (input.length % _desBlockSize != 0) {
    throw ArgumentError(
      '3DES-ECB $what payload length must be a multiple of 8 bytes '
      '(got ${input.length})',
    );
  }
  if (key.length == 16) {
    // Expand 2-key 3DES to EDE3 with K3 = K1.
    return Uint8List.fromList(<int>[...key, ...key.sublist(0, 8)]);
  }
  return Uint8List.fromList(key);
}

List<int> _transform(List<int> input, List<int> key, bool encrypt) {
  final schedules = _tripledesKeySetup(key, encrypt);
  final out = List<int>.filled(input.length, 0);
  for (var offset = 0; offset < input.length; offset += _desBlockSize) {
    var block = List<int>.from(input.sublist(offset, offset + _desBlockSize));
    for (final schedule in schedules) {
      block = _crypt(block, schedule);
    }
    out.setRange(offset, offset + _desBlockSize, block);
  }
  return out;
}

/// Decrypts a buffer encrypted under QQ's DES-EDE-EDE-ECB variant using [key].
///
/// [key] must be 16 or 24 bytes.
Uint8List tripledesEcbDecrypt(List<int> input, List<int> key) {
  final expanded = _expandAndValidateKey(key, input, 'decrypt');
  return Uint8List.fromList(_transform(input, expanded, false));
}

/// Encrypts a buffer under QQ's DES-EDE-EDE-ECB variant using [key].
///
/// Exposed for round-trip tests and tooling; QQ lyrics only need decryption.
Uint8List tripledesEcbEncrypt(List<int> input, List<int> key) {
  final expanded = _expandAndValidateKey(key, input, 'encrypt');
  return Uint8List.fromList(_transform(input, expanded, true));
}
