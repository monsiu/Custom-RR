import 'dart:convert';

import 'package:custom_rr/data/catalog_repository.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('CatalogRepository.readLimitedResponse', () {
    test('returns content at or below the limit', () async {
      final List<int>? result = await CatalogRepository.readLimitedResponse(
        Stream<List<int>>.fromIterable(<List<int>>[
          utf8.encode('{"devices":'),
          utf8.encode('[]}'),
        ]),
        32,
      );
      expect(utf8.decode(result!), '{"devices":[]}');
    });

    test('rejects an over-limit response as soon as the next chunk arrives', () async {
      bool readPastLimit = false;
      Stream<List<int>> chunks() async* {
        yield <int>[1, 2, 3];
        yield <int>[4, 5];
        readPastLimit = true;
        yield <int>[6];
      }

      final List<int>? result = await CatalogRepository.readLimitedResponse(
        chunks(),
        4,
      );
      expect(result, isNull);
      expect(readPastLimit, isFalse);
    });
  });
}
