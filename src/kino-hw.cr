require "./kino-hw/frame"
require "./kino-hw/videotoolbox"
require "./kino-hw/vaapi"
require "./kino-hw/media_foundation"
require "./kino-hw/fallback"
require "./kino-hw/annex_b"

module Kino
  module HW
    VERSION = "0.1.0"

    alias Error = Kino::Video::Error
    alias Frame = Kino::Video::Frame
    alias PixelFormat = Kino::Video::PixelFormat
    alias ColorSpace = Kino::Video::ColorSpace
    alias ColorRange = Kino::Video::ColorRange

    class VideoDecoder
      def self.open(*args, **kwargs, &)
        decoder = new(*args, **kwargs)
        begin
          yield decoder
        ensure
          decoder.close
        end
      end
    end

    class VideoEncoder
      def self.open(*args, **kwargs, &)
        encoder = new(*args, **kwargs)
        begin
          yield encoder
        ensure
          encoder.close
        end
      end
    end
  end
end
