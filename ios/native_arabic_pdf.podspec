Pod::Spec.new do |s|
  s.name             = 'native_arabic_pdf'
  s.version          = '0.1.0'
  s.summary          = 'Native Arabic PDF Flutter plugin with annotation callbacks.'
  s.description      = <<-DESC
Flutter plugin for native PDF rendering (Android/iOS) with Arabic/RTL-friendly settings and annotation round-trip APIs.
                       DESC
  s.homepage         = 'https://github.com/praakhartripathi/native-library-to-handle-Arabic-PDF-files'
  s.license          = { :file => '../LICENSE' }
  s.author           = { 'Prakhar Tripathi' => 'prakhartripathi@example.com' }
  s.source           = { :path => '.' }
  s.source_files     = 'Classes/**/*'
  s.dependency       'Flutter'
  s.platform         = :ios, '12.0'
  s.swift_version    = '5.0'
  s.frameworks       = 'PDFKit'
end
