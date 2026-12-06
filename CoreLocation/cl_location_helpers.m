/*
 * Hand-written CoreLocation helpers for `_LocationEssentials` symbols
 * (`CLLocation`, `CLLocationSourceInformation`, `CLLocationCoordinate2D`),
 * which moved out of `CoreLocation.framework/Headers` into
 * `_LocationEssentials.framework/Headers/CLLocationEssentials.h` in Xcode 26
 * (mirroring objc2 `CoreLocation/src/location.rs`).
 */

#include <stdint.h>
#include "../Objc2Runtime/runtime.h"

#import <CoreLocation/CoreLocation.h>
#import <Foundation/Foundation.h>

#ifndef MOONBIT_FFI_EXPORT
#define MOONBIT_FFI_EXPORT
#endif

MOONBIT_FFI_EXPORT
int32_t objc2_CLLocationCoordinate2DIsValid(double latitude, double longitude) {
  CLLocationCoordinate2D coord = CLLocationCoordinate2DMake(latitude, longitude);
  return CLLocationCoordinate2DIsValid(coord) ? 1 : 0;
}

MOONBIT_FFI_EXPORT
double objc2_kCLLocationCoordinate2DInvalid_lat(void) {
  return kCLLocationCoordinate2DInvalid.latitude;
}

MOONBIT_FFI_EXPORT
double objc2_kCLLocationCoordinate2DInvalid_lon(void) {
  return kCLLocationCoordinate2DInvalid.longitude;
}

MOONBIT_FFI_EXPORT
void *objc2_CLLocationSourceInformation_initWithStates(
    void *obj,
    int32_t is_software,
    int32_t is_accessory) {
  OBJC2_TRY
  id r = objc2_unwrap_init(obj);
  if (r == nil) {
    return NULL;
  }
  CLLocationSourceInformation *res =
      [(CLLocationSourceInformation *)r
          initWithSoftwareSimulationState:(is_software ? YES : NO)
                andExternalAccessoryState:(is_accessory ? YES : NO)];
  return objc2_wrap_returned(res, OBJC2_FAMILY_INIT);
  OBJC2_END_CATCH_RET(NULL)
}

MOONBIT_FFI_EXPORT
void *objc2_CLLocation_initWithCoordinate5(
    void *obj,
    double lat,
    double lon,
    double altitude,
    double h_accuracy,
    double v_accuracy,
    void *timestamp) {
  OBJC2_TRY
  NSDate *ts = (NSDate *)objc2_unwrap(timestamp);
  if (ts == nil) {
    return NULL;
  }
  id r = objc2_unwrap_init(obj);
  if (r == nil) {
    return NULL;
  }
  CLLocationCoordinate2D coord = CLLocationCoordinate2DMake(lat, lon);
  CLLocation *res = [(CLLocation *)r initWithCoordinate:coord
                                               altitude:altitude
                                     horizontalAccuracy:h_accuracy
                                       verticalAccuracy:v_accuracy
                                              timestamp:ts];
  return objc2_wrap_returned(res, OBJC2_FAMILY_INIT);
  OBJC2_END_CATCH_RET(NULL)
}

MOONBIT_FFI_EXPORT
void *objc2_CLLocation_initWithCoordinate7(
    void *obj,
    double lat,
    double lon,
    double altitude,
    double h_accuracy,
    double v_accuracy,
    double course,
    double speed,
    void *timestamp) {
  OBJC2_TRY
  NSDate *ts = (NSDate *)objc2_unwrap(timestamp);
  if (ts == nil) {
    return NULL;
  }
  id r = objc2_unwrap_init(obj);
  if (r == nil) {
    return NULL;
  }
  CLLocationCoordinate2D coord = CLLocationCoordinate2DMake(lat, lon);
  CLLocation *res = [(CLLocation *)r initWithCoordinate:coord
                                               altitude:altitude
                                     horizontalAccuracy:h_accuracy
                                       verticalAccuracy:v_accuracy
                                                 course:course
                                                  speed:speed
                                              timestamp:ts];
  return objc2_wrap_returned(res, OBJC2_FAMILY_INIT);
  OBJC2_END_CATCH_RET(NULL)
}

MOONBIT_FFI_EXPORT
void *objc2_CLLocation_initWithCoordinate9(
    void *obj,
    double lat,
    double lon,
    double altitude,
    double h_accuracy,
    double v_accuracy,
    double course,
    double course_accuracy,
    double speed,
    double speed_accuracy,
    void *timestamp) {
  OBJC2_TRY
  NSDate *ts = (NSDate *)objc2_unwrap(timestamp);
  if (ts == nil) {
    return NULL;
  }
  id r = objc2_unwrap_init(obj);
  if (r == nil) {
    return NULL;
  }
  CLLocationCoordinate2D coord = CLLocationCoordinate2DMake(lat, lon);
  CLLocation *res = [(CLLocation *)r initWithCoordinate:coord
                                               altitude:altitude
                                     horizontalAccuracy:h_accuracy
                                       verticalAccuracy:v_accuracy
                                                 course:course
                                         courseAccuracy:course_accuracy
                                                  speed:speed
                                          speedAccuracy:speed_accuracy
                                              timestamp:ts];
  return objc2_wrap_returned(res, OBJC2_FAMILY_INIT);
  OBJC2_END_CATCH_RET(NULL)
}

MOONBIT_FFI_EXPORT
void *objc2_CLLocation_initWithCoordinate10(
    void *obj,
    double lat,
    double lon,
    double altitude,
    double h_accuracy,
    double v_accuracy,
    double course,
    double course_accuracy,
    double speed,
    double speed_accuracy,
    void *timestamp,
    void *source_info) {
  OBJC2_TRY
  NSDate *ts = (NSDate *)objc2_unwrap(timestamp);
  CLLocationSourceInformation *si =
      (CLLocationSourceInformation *)objc2_unwrap(source_info);
  if (ts == nil || si == nil) {
    return NULL;
  }
  id r = objc2_unwrap_init(obj);
  if (r == nil) {
    return NULL;
  }
  CLLocationCoordinate2D coord = CLLocationCoordinate2DMake(lat, lon);
  CLLocation *res = [(CLLocation *)r initWithCoordinate:coord
                                               altitude:altitude
                                     horizontalAccuracy:h_accuracy
                                       verticalAccuracy:v_accuracy
                                                 course:course
                                         courseAccuracy:course_accuracy
                                                  speed:speed
                                          speedAccuracy:speed_accuracy
                                              timestamp:ts
                                             sourceInfo:si];
  return objc2_wrap_returned(res, OBJC2_FAMILY_INIT);
  OBJC2_END_CATCH_RET(NULL)
}
