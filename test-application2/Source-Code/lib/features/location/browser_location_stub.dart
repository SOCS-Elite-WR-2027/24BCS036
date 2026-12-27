import 'geolocator_location_service.dart';
import 'location_models.dart';

LocationService createPlatformLocationService() =>
    const GeolocatorLocationService();
