import 'package:flutter_test/flutter_test.dart';
import 'package:taggit/features/devices/domain/entities/taggit_device.dart';
import 'package:taggit/features/devices/domain/qr_payload_parser.dart';

void main() {
  const mac = 'DC:0D:30:32:71:50';

  group('QrPayloadParser.parse', () {
    for (final input in [
      'DC:0D:30:32:71:50',
      'dc:0d:30:32:71:50',
      'DC-0D-30-32-71-50',
      'DC0D30327150',
      '  dc0d30327150  ',
      'TAGGIT:DC0D30327150',
      'taggit://DC:0D:30:32:71:50',
    ]) {
      test('plain address "$input"', () {
        expect(QrPayloadParser.parse(input), const TagIdentity(id: mac));
      });
    }

    test('JSON with name', () {
      expect(
        QrPayloadParser.parse('{"mac":"dc0d30327150","name":" Backpack "}'),
        const TagIdentity(id: mac, suggestedName: 'Backpack'),
      );
    });

    test('JSON using "id" key', () {
      expect(
        QrPayloadParser.parse('{"id":"DC:0D:30:32:71:50"}'),
        const TagIdentity(id: mac),
      );
    });

    test('URL with query parameters', () {
      expect(
        QrPayloadParser.parse(
          'https://taggit.app/t?mac=DC0D30327150&name=Keys',
        ),
        const TagIdentity(id: mac, suggestedName: 'Keys'),
      );
    });

    test('the format printed on TAGGITs: MAC:…,NAME:…', () {
      expect(
        QrPayloadParser.parse('MAC:E1:FB:F8:CA:8F:82,NAME:Taggit Bag'),
        const TagIdentity(id: 'E1:FB:F8:CA:8F:82', suggestedName: 'Taggit Bag'),
      );
    });

    for (final (label, input) in [
      (
        'lower-case keys and address',
        'mac:e1:fb:f8:ca:8f:82, name: Taggit Bag',
      ),
      ('semicolons', 'MAC:E1:FB:F8:CA:8F:82;NAME:Taggit Bag;'),
      ('new lines', 'NAME:Taggit Bag\nMAC:E1FBF8CA8F82'),
      ('= instead of :', 'MAC=E1-FB-F8-CA-8F-82|NAME=Taggit Bag'),
    ]) {
      test('MAC/NAME pairs with $label', () {
        expect(
          QrPayloadParser.parse(input),
          const TagIdentity(
            id: 'E1:FB:F8:CA:8F:82',
            suggestedName: 'Taggit Bag',
          ),
        );
      });
    }

    test('MAC pair without a name, and a name with a comma', () {
      expect(
        QrPayloadParser.parse('MAC:E1:FB:F8:CA:8F:82'),
        const TagIdentity(id: 'E1:FB:F8:CA:8F:82'),
      );
      expect(
        QrPayloadParser.parse('MAC:E1:FB:F8:CA:8F:82,NAME:Keys, house'),
        const TagIdentity(
          id: 'E1:FB:F8:CA:8F:82',
          suggestedName: 'Keys, house',
        ),
      );
    });

    for (final input in [
      null,
      '',
      'hello',
      'NAME:Taggit Bag',
      'MAC:not-an-address,NAME:Bag',
      'DC:0D:30:32:71',
      'DC0D3032715G',
      '{"name":"no id"}',
      '{broken json',
      'https://example.com/?q=1',
      '4006381333931',
    ]) {
      test('rejects "$input"', () {
        expect(QrPayloadParser.parse(input), isNull);
      });
    }
  });
}
