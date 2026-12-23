// The community's rules against the web app's core.js: test/fixtures/community_vectors.json is what core.js
// returns for odd and good inputs (tools/gen_community_vectors.cjs).
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:nafas/core/community.dart';

/// A feed doc as written, without cleaning (trimFeed runs on what a change made).
FeedDoc feedOf(Map<String, Object?> j) => FeedDoc(
      nick: j['nick'] as String,
      last: j['last'] as num,
      bio: j['bio'] as String,
      av: j['av'] as String,
      since: j['since'] as num,
      posts: [
        for (final p in (j['posts'] as List).cast<Map<String, Object?>>())
          Post(id: p['id'] as String, at: p['at'] as num, text: p['text'] as String, img: p['img'] as String?,
              mood: p['mood'] as String?, day: p['day'] as int?),
      ],
      stories: [
        for (final s in (j['stories'] as List).cast<Map<String, Object?>>())
          Story(id: s['id'] as String, at: s['at'] as num, text: s['text'] as String, img: s['img'] as String?,
              bg: s['bg'] as int),
      ],
      follow: [
        for (final f in (j['follow'] as List).cast<Map<String, Object?>>()) Follow(f['u'] as String, f['at'] as num),
      ],
      replies: [
        for (final r in (j['replies'] as List).cast<Map<String, Object?>>())
          Reply(id: r['id'] as String, to: r['to'] as String, at: r['at'] as num, text: r['text'] as String),
      ],
      hearts: (j['hearts'] as List).cast<String>(),
    );

DmDoc dmOf(Map<String, Object?> j) => DmDoc(
      pub: (j['pub'] as Map?)?.cast<String, String>(),
      out: [
        for (final m in (j['out'] as List).cast<Map<String, Object?>>())
          DmMsg(id: m['id'] as String, to: m['to'] as String, at: m['at'] as num, iv: m['iv'] as String,
              ct: m['ct'] as String),
      ],
    );

void main() {
  final vectors = (jsonDecode(File('test/fixtures/community_vectors.json').readAsStringSync()) as List)
      .cast<Map<String, Object?>>();

  test('every vector matches core.js', () {
    expect(vectors, hasLength(66));
    for (final (i, v) in vectors.indexed) {
      final input = v['in'];
      final j = input is Map<String, Object?> ? input : const <String, Object?>{};
      final Object? got = switch (v['fn']) {
        'cleanFeed' => cleanFeed(input).toJson(),
        'trimFeed' => trimFeed(feedOf(j)).toJson(),
        'cleanMod' => cleanMod(input).toJson(),
        'cleanApply' => cleanApply(input)?.toJson(),
        'cleanReport' => cleanReport(input),
        'cleanDm' => cleanDm(input).toJson(),
        'trimDm' => trimDm(dmOf(j)).toJson(),
        'buildFeed' => [for (final p in buildFeed(j['docs']! as Map<String, Object?>, j['mod'])) p.toJson()],
        'buildPeople' => {
            for (final e
                in buildPeople(j['docs']! as Map<String, Object?>, j['mod'], (j['now']! as num).toInt()).entries)
              e.key: e.value.toJson(),
          },
        'hashN' => hashN(input! as String),
        _ => throw StateError('unknown ${v['fn']}'),
      };
      expect(got, equals(v['out']), reason: 'vector $i (${v['fn']})');
    }
  });

  test('newItemId is always a valid item id and never repeats', () {
    final ids = {for (var i = 0; i < 1000; i++) newItemId(1766400000000)};
    expect(ids, hasLength(1000));
    for (final id in ids) {
      expect(pidOk(id), isTrue, reason: id);
    }
  });

  test('cleanStr trims like JavaScript, not like Dart', () {
    expect(cleanStr(' \u0085x\u0085 ', 10), '\u0085x\u0085');
    expect(cleanStr('\u3000\ufeff x \u2029', 10), 'x');
    expect(cleanStr(5, 10), '');
  });
  test('picturesIn finds the profile picture and every post\'s and story\'s, only the person\'s own', () {
    final raw = {
      'av': 'u1_av1',
      'posts': [
        {'id': 'p1', 'img': 'u1_p1'},
        {'id': 'p2'},
        {'id': 'p3', 'img': 'u2_x'},
        'junk',
        {'img': 5},
      ],
      'stories': [
        for (var i = 0; i < 20; i++) {'id': 's$i', 'img': 'u1_s$i'},
      ],
    };
    expect(picturesIn(raw, 'u1'), {'u1_av1', 'u1_p1', for (var i = 0; i < 20; i++) 'u1_s$i'},
        reason: 'all of them, not cut to the 15 stories shown');
    expect(picturesIn(raw, 'u2'), {'u2_x'});
    expect(picturesIn(null, 'u1'), isEmpty);
    expect(picturesIn({'av': '../x', 'posts': 'no', 'stories': null}, 'u1'), isEmpty);
  });
}
