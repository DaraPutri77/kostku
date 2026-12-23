import 'package:flutter_test/flutter_test.dart';
import 'package:kostku/core/services/device_location_service.dart';
import 'package:kostku/modules/tenant/location/location_accuracy.dart';

void main() {
  test('invalid or missing map coordinates cannot become pins', () {
    expect(isMapCoordinate(null, 112), isFalse);
    expect(isMapCoordinate(double.nan, 112), isFalse);
    expect(isMapCoordinate(0, 181), isFalse);
    expect(isMapCoordinate(-7.54, 112.23), isTrue);
  });
  test('valid estimates remain selectable while quality is classified', () {
    const good = DeviceLocation(
      latitude: -7.54,
      longitude: 112.23,
      accuracy: 50,
    );
    const bad = DeviceLocation(
      latitude: -6.2,
      longitude: 106.8,
      accuracy: 200000,
    );
    expect(isNearbyLocationUsable(good), isTrue);
    expect(hasMapLocation(bad), isTrue);
    expect(isNearbyLocationUsable(bad), isTrue);
    expect(isPreciseDeviceLocation(good), isTrue);
    expect(isPreciseDeviceLocation(bad), isFalse);
    expect(needsBroadPreview(bad), isTrue);
    expect(locationMapZoom(good), greaterThan(locationMapZoom(bad)));
  });
}
