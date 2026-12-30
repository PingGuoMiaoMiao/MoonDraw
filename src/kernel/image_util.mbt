// Small helpers shared by the CLI remote-image resolver and tests.

///|
/// Standard base64 encoding of arbitrary bytes.
pub fn base64_encode(data : Bytes) -> String {
  drawio_base64(data)
}

///|
/// Build a `data:<mime>;base64,...` URI from raw image bytes.
pub fn image_data_uri(mime : String, data : Bytes) -> String {
  "data:" + mime + ";base64," + base64_encode(data)
}

///|
/// True for http(s) image source URLs.
pub fn is_remote_image_url(s : String) -> Bool {
  let l = s.to_lower()
  l.has_prefix("http://") || l.has_prefix("https://")
}
