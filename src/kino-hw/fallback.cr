{% if !flag?(:darwin) && !flag?(:linux) && !flag?(:win32) %}
  module Kino::HW
    def self.available? : Bool
      false
    end

    def self.backend_name : String
      "Software"
    end

    def self.decode_supported?(codec : String) : Bool
      false
    end

    def self.encode_supported?(codec : String) : Bool
      false
    end

    class VideoDecoder
      getter codec : String
      getter nal_length_size : Int32 = 4
      getter? closed : Bool = false
      property? zero_copy : Bool = false

      def initialize(@codec : String, codec_config : Bytes = Bytes.empty, *, width : Int32 = 0, height : Int32 = 0)
        raise Error.new("Hardware video decoding is not available on this platform (#{Kino::HW.backend_name})")
      end

      def decode_sample(sample : Bytes, *, pts : Float64 = 0.0, duration : Float64 = 0.0,
                        index : Int32 = 0, keyframe : Bool = false) : Kino::Video::Frame?
        nil
      end

      def close : Nil
        @closed = true
      end
    end

    class VideoEncoder
      record EncodedSample, data : Bytes, keyframe : Bool

      getter width : Int32
      getter height : Int32
      getter fps : Int32
      getter bitrate : Int32
      getter codec : String
      getter bit_depth : Int32
      getter avcc_config : Bytes = Bytes.empty
      getter hvcc_config : Bytes = Bytes.empty
      getter av1c_config : Bytes = Bytes.empty
      getter? closed : Bool = false

      def initialize(@width : Int32, @height : Int32, *, @fps : Int32 = 30, @bitrate : Int32 = 2_000_000, @codec : String = "avc1", @bit_depth : Int32 = 8)
        raise Error.new("Hardware video encoding is not available on this platform (#{Kino::HW.backend_name})")
      end

      def encode_frame(frame : Kino::Video::Frame) : Array(EncodedSample)
        [] of EncodedSample
      end

      def close : Nil
        @closed = true
      end
    end
  end
{% end %}
