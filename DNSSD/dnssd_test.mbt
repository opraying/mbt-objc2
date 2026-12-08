///|
test "DNSServiceAttribute create / deallocate" {
  let a = @DNSSD.dns_service_attribute_create()
  @DNSSD.dns_service_attribute_deallocate(a)
}
