import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:zinemaker/data/db/app_database.dart';
import 'package:zinemaker/data/repositories/image_files.dart';
import 'package:zinemaker/data/repositories/zine_repository.dart';
import 'package:zinemaker/domain/core/config.dart';
import 'package:zinemaker/domain/core/model.dart';
import 'package:zinemaker/platform/images/images.dart';

import 'support/host_sqlite.dart';

Zine _zine(String id, {int at = 1000, String name = 'Zine'}) => createZine(
      CreateZineOptions(format: ZineFormat.mini, pageCount: 8, paper: Paper.a4, name: name),
      ModelDeps(now: () => at, newId: () => id),
    );

ImageRecord _image(String id, String zineId) => ImageRecord(
      id: id,
      zineId: zineId,
      bytes: Uint8List.fromList([1, 2, 3]),
      preview: Uint8List.fromList([4, 5]),
      w: 3000,
      h: 2000,
      pw: 1600,
      ph: 1067,
      createdAt: 1,
    );

void main() {
  late AppDatabase db;
  late Directory dir;
  late ZineRepository repo;
  late FileImageStore images;

  setUp(() async {
    db = memoryDatabase();
    dir = await tempDir();
    images = FileImageStore(db, dir);
    repo = ZineRepository(db, images);
  });

  tearDown(() async {
    await db.close();
    await dir.delete(recursive: true);
  });

  test('a zine round-trips through the database as the same JSON', () async {
    final z = _zine('z1');
    await repo.put(z);
    final back = await repo.get('z1');
    expect(back!.toJson(), z.toJson());
  });

  test('put replaces and bumps the revision', () async {
    final z = _zine('z1');
    await repo.put(z);
    await repo.put(z.copyWith(name: 'Renamed', updatedAt: 2000));
    expect((await repo.get('z1'))!.name, 'Renamed');
    expect(await repo.revisionOf('z1'), 2);
    expect(await repo.all(), hasLength(1));
  });

  test('all lists zines oldest first', () async {
    await repo.put(_zine('b', at: 2000));
    await repo.put(_zine('a', at: 1000));
    expect([for (final z in await repo.all()) z.id], ['a', 'b']);
  });

  test('photos are files on disk with a row each', () async {
    await images.putImage(_image('i1', 'z1'));
    final files = dir.listSync(recursive: true).whereType<File>().toList();
    expect(files, hasLength(2));
    final rec = await images.getImage('i1');
    expect(rec!.bytes, [1, 2, 3]);
    expect(rec.preview, [4, 5]);
    expect((rec.w, rec.h, rec.pw, rec.ph), (3000, 2000, 1600, 1067));
  });

  test('deleting a zine deletes its photos too', () async {
    await repo.put(_zine('z1'));
    await images.putImage(_image('i1', 'z1'));
    await images.putImage(_image('i2', 'other'));
    await repo.delete('z1');
    expect(await repo.get('z1'), isNull);
    expect(await images.getImage('i1'), isNull);
    expect(await images.getImage('i2'), isNotNull);
    expect(dir.listSync(recursive: true).whereType<File>(), hasLength(2));
  });

  test('deleteUnused removes photos no page points at', () async {
    await images.putImage(_image('keep', 'z1'));
    await images.putImage(_image('drop', 'z1'));
    await images.deleteUnused('z1', {'keep'});
    expect(await images.getImage('keep'), isNotNull);
    expect(await images.getImage('drop'), isNull);
  });

  test('copyImage duplicates a photo for another zine', () async {
    await images.putImage(_image('i1', 'z1'));
    final id = await images.copyImage('i1', 'z2');
    final copy = await images.getImage(id!);
    expect(copy!.zineId, 'z2');
    expect(copy.bytes, [1, 2, 3]);
    expect(id, isNot('i1'));
  });

  test('meta values persist', () async {
    expect(await repo.getMeta('seeded'), isNull);
    await repo.setMeta('seeded', true);
    await repo.setMeta('proDemo', false);
    expect(await repo.getMeta('seeded'), true);
    expect(await repo.getMeta('proDemo'), false);
  });
}
