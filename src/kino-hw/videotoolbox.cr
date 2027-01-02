{% if flag?(:darwin) %}
  module Kino::HW
    # Direct pure-Crystal FFI bindings to Apple's CoreFoundation, CoreVideo,
    # CoreMedia, and VideoToolbox frameworks for hardware-accelerated H.264 / HEVC
    # encode and decode with zero C wrapper files.
    @[Link(framework: "CoreFoundation")]
    @[Link(framework: "CoreVideo")]
    @[Link(framework: "CoreMedia")]
    @[Link(framework: "VideoToolbox")]
    lib LibVideoToolbox
      alias CFTypeRef = Void*
      alias CFAllocatorRef = Void*
      alias CFDictionaryRef = Void*
      alias CFMutableDictionaryRef = Void*
      alias CFStringRef = Void*
      alias CFDataRef = Void*
      alias CFNumberRef = Void*
      alias CFBooleanRef = Void*
      alias CFIndex = LibC::Long
      alias OSStatus = Int32
      alias OSType = UInt32
      alias CVReturn = Int32
      alias CVPixelBufferRef = Void*
      alias CVImageBufferRef = Void*
      alias CMFormatDescriptionRef = Void*
      alias CMVideoFormatDescriptionRef = Void*
      alias CMBlockBufferRef = Void*
      alias CMSampleBufferRef = Void*
      alias VTDecompressionSessionRef = Void*
      alias VTCompressionSessionRef = Void*
      alias VTSessionRef = Void*

      struct CMTime
        value : Int64
        timescale : Int32
        flags : UInt32
        epoch : Int64
      end

      struct CMSampleTimingInfo
        duration : CMTime
        presentation_time_stamp : CMTime
        decode_time_stamp : CMTime
      end

      alias DecompressionCallback = (Void*, Void*, OSStatus, UInt32, CVImageBufferRef, CMTime, CMTime) -> Void
      alias CompressionCallback = (Void*, Void*, OSStatus, UInt32, CMSampleBufferRef) -> Void

      struct VTDecompressionOutputCallbackRecord
        decompression_output_callback : DecompressionCallback
        decompression_output_ref_con : Void*
      end

      $kCFAllocatorDefault : CFAllocatorRef
      $kCFAllocatorNull : CFAllocatorRef
      $kCFBooleanTrue : CFBooleanRef
      $kCFBooleanFalse : CFBooleanRef
      $kCFTypeDictionaryKeyCallBacks : Void*
      $kCFTypeDictionaryValueCallBacks : Void*

      fun cf_retain = CFRetain(cf : CFTypeRef) : CFTypeRef
      fun cf_release = CFRelease(cf : CFTypeRef) : Void
      fun cf_dictionary_create_mutable = CFDictionaryCreateMutable(
        allocator : CFAllocatorRef,
        capacity : CFIndex,
        key_callbacks : Void*,
        value_callbacks : Void*,
      ) : CFMutableDictionaryRef
      fun cf_dictionary_set_value = CFDictionarySetValue(dict : CFMutableDictionaryRef, key : Void*, value : Void*) : Void
      fun cf_dictionary_get_value = CFDictionaryGetValue(dict : CFDictionaryRef, key : Void*) : Void*
      fun cf_number_create = CFNumberCreate(allocator : CFAllocatorRef, the_type : CFIndex, value_ptr : Void*) : CFNumberRef
      fun cf_data_create = CFDataCreate(allocator : CFAllocatorRef, bytes : UInt8*, length : CFIndex) : CFDataRef
      fun cf_data_get_byte_ptr = CFDataGetBytePtr(data : CFDataRef) : UInt8*
      fun cf_data_get_length = CFDataGetLength(data : CFDataRef) : CFIndex
      fun cf_string_create_with_c_string = CFStringCreateWithCString(alloc : CFAllocatorRef, c_str : LibC::Char*, encoding : UInt32) : CFStringRef

      $kCVPixelBufferPixelFormatTypeKey : CFStringRef
      $kCVPixelBufferIOSurfacePropertiesKey : CFStringRef

      fun cv_pixel_buffer_create = CVPixelBufferCreate(
        allocator : CFAllocatorRef,
        width : LibC::SizeT,
        height : LibC::SizeT,
        pixel_format_type : OSType,
        pixel_buffer_attributes : CFDictionaryRef,
        pixel_buffer_out : CVPixelBufferRef*,
      ) : CVReturn
      fun cv_pixel_buffer_lock_base_address = CVPixelBufferLockBaseAddress(buf : CVPixelBufferRef, lock_flags : UInt64) : CVReturn
      fun cv_pixel_buffer_unlock_base_address = CVPixelBufferUnlockBaseAddress(buf : CVPixelBufferRef, unlock_flags : UInt64) : CVReturn
      fun cv_pixel_buffer_get_width = CVPixelBufferGetWidth(buf : CVPixelBufferRef) : LibC::SizeT
      fun cv_pixel_buffer_get_height = CVPixelBufferGetHeight(buf : CVPixelBufferRef) : LibC::SizeT
      fun cv_pixel_buffer_get_pixel_format_type = CVPixelBufferGetPixelFormatType(buf : CVPixelBufferRef) : OSType
      fun cv_pixel_buffer_get_base_address_of_plane = CVPixelBufferGetBaseAddressOfPlane(buf : CVPixelBufferRef, plane_index : LibC::SizeT) : UInt8*
      fun cv_pixel_buffer_get_bytes_per_row_of_plane = CVPixelBufferGetBytesPerRowOfPlane(buf : CVPixelBufferRef, plane_index : LibC::SizeT) : LibC::SizeT
      fun cv_pixel_buffer_get_height_of_plane = CVPixelBufferGetHeightOfPlane(buf : CVPixelBufferRef, plane_index : LibC::SizeT) : LibC::SizeT
      fun cv_pixel_buffer_get_io_surface = CVPixelBufferGetIOSurface(buf : CVPixelBufferRef) : Void*

      $kCMFormatDescriptionExtension_SampleDescriptionExtensionAtoms : CFStringRef

      fun cm_format_description_get_extension = CMFormatDescriptionGetExtension(
        desc : CMFormatDescriptionRef,
        extension_key : CFStringRef,
      ) : CFTypeRef

      fun cm_video_format_description_create = CMVideoFormatDescriptionCreate(
        allocator : CFAllocatorRef,
        codec_type : OSType,
        width : Int32,
        height : Int32,
        extensions : CFDictionaryRef,
        format_description_out : CMVideoFormatDescriptionRef*,
      ) : OSStatus
      fun cm_video_format_description_create_from_h264_parameter_sets = CMVideoFormatDescriptionCreateFromH264ParameterSets(
        allocator : CFAllocatorRef,
        parameter_set_count : LibC::SizeT,
        parameter_set_pointers : UInt8**,
        parameter_set_sizes : LibC::SizeT*,
        nal_unit_header_length : Int32,
        format_description_out : CMVideoFormatDescriptionRef*,
      ) : OSStatus
      fun cm_video_format_description_create_from_hevc_parameter_sets = CMVideoFormatDescriptionCreateFromHEVCParameterSets(
        allocator : CFAllocatorRef,
        parameter_set_count : LibC::SizeT,
        parameter_set_pointers : UInt8**,
        parameter_set_sizes : LibC::SizeT*,
        nal_unit_header_length : Int32,
        extensions : CFDictionaryRef,
        format_description_out : CMVideoFormatDescriptionRef*,
      ) : OSStatus
      fun cm_video_format_description_get_h264_parameter_set_at_index = CMVideoFormatDescriptionGetH264ParameterSetAtIndex(
        video_desc : CMFormatDescriptionRef,
        parameter_set_index : LibC::SizeT,
        parameter_set_pointer_out : UInt8**,
        parameter_set_size_out : LibC::SizeT*,
        parameter_set_count_out : LibC::SizeT*,
        nal_unit_header_length_out : Int32*,
      ) : OSStatus
      fun cm_block_buffer_create_with_memory_block = CMBlockBufferCreateWithMemoryBlock(
        structure_allocator : CFAllocatorRef,
        memory_block : Void*,
        block_length : LibC::SizeT,
        block_allocator : CFAllocatorRef,
        custom_block_source : Void*,
        offset_to_data : LibC::SizeT,
        data_length : LibC::SizeT,
        flags : UInt32,
        block_buffer_out : CMBlockBufferRef*,
      ) : OSStatus
      fun cm_block_buffer_get_data_pointer = CMBlockBufferGetDataPointer(
        the_buffer : CMBlockBufferRef,
        offset : LibC::SizeT,
        length_at_offset_out : LibC::SizeT*,
        total_length_out : LibC::SizeT*,
        data_pointer_out : UInt8**,
      ) : OSStatus
      fun cm_sample_buffer_create_ready = CMSampleBufferCreateReady(
        allocator : CFAllocatorRef,
        data_buffer : CMBlockBufferRef,
        format_description : CMFormatDescriptionRef,
        num_samples : CFIndex,
        num_sample_timing_entries : CFIndex,
        sample_timing_array : CMSampleTimingInfo*,
        num_sample_size_entries : CFIndex,
        sample_size_array : LibC::SizeT*,
        sample_buffer_out : CMSampleBufferRef*,
      ) : OSStatus
      fun cm_sample_buffer_get_data_buffer = CMSampleBufferGetDataBuffer(sbuf : CMSampleBufferRef) : CMBlockBufferRef
      fun cm_sample_buffer_get_format_description = CMSampleBufferGetFormatDescription(sbuf : CMSampleBufferRef) : CMFormatDescriptionRef

      $kVTCompressionPropertyKey_RealTime : CFStringRef
      $kVTCompressionPropertyKey_AllowFrameReordering : CFStringRef
      $kVTCompressionPropertyKey_AverageBitRate : CFStringRef
      $kVTCompressionPropertyKey_ExpectedFrameRate : CFStringRef
      $kVTCompressionPropertyKey_ProfileLevel : CFStringRef
      $kVTProfileLevel_H264_Baseline_AutoLevel : CFStringRef

      fun vt_session_set_property = VTSessionSetProperty(session : VTSessionRef, property_key : CFStringRef, property_value : CFTypeRef) : OSStatus
      fun vt_decompression_session_create = VTDecompressionSessionCreate(
        allocator : CFAllocatorRef,
        video_format_description : CMVideoFormatDescriptionRef,
        video_decoder_specification : CFDictionaryRef,
        destination_image_buffer_attributes : CFDictionaryRef,
        output_callback : VTDecompressionOutputCallbackRecord*,
        decompression_session_out : VTDecompressionSessionRef*,
      ) : OSStatus
      fun vt_decompression_session_decode_frame = VTDecompressionSessionDecodeFrame(
        session : VTDecompressionSessionRef,
        sample_buffer : CMSampleBufferRef,
        decode_flags : UInt32,
        source_frame_ref_con : Void*,
        info_flags_out : UInt32*,
      ) : OSStatus
      fun vt_decompression_session_wait_for_asynchronous_frames = VTDecompressionSessionWaitForAsynchronousFrames(session : VTDecompressionSessionRef) : OSStatus
      fun vt_decompression_session_invalidate = VTDecompressionSessionInvalidate(session : VTDecompressionSessionRef) : Void

      fun vt_compression_session_create = VTCompressionSessionCreate(
        allocator : CFAllocatorRef,
        width : Int32,
        height : Int32,
        codec_type : OSType,
        encoder_specification : CFDictionaryRef,
        source_image_buffer_attributes : CFDictionaryRef,
        compressed_data_allocator : CFAllocatorRef,
        output_callback : CompressionCallback,
        output_callback_ref_con : Void*,
        compression_session_out : VTCompressionSessionRef*,
      ) : OSStatus
      fun vt_compression_session_prepare_to_encode_frames = VTCompressionSessionPrepareToEncodeFrames(session : VTCompressionSessionRef) : OSStatus
      fun vt_compression_session_encode_frame = VTCompressionSessionEncodeFrame(
        session : VTCompressionSessionRef,
        image_buffer : CVImageBufferRef,
        presentation_time_stamp : CMTime,
        duration : CMTime,
        frame_properties : CFDictionaryRef,
        source_frame_refcon : Void*,
        info_flags_out : UInt32*,
      ) : OSStatus
      fun vt_compression_session_complete_frames = VTCompressionSessionCompleteFrames(session : VTCompressionSessionRef, complete_until : CMTime) : OSStatus
      fun vt_compression_session_invalidate = VTCompressionSessionInvalidate(session : VTCompressionSessionRef) : Void
    end

    PIXEL_FORMAT_NV12_VIDEO = 0x34323076_u32 # '420v'
    PIXEL_FORMAT_NV12_FULL  = 0x34323066_u32 # '420f'
    CODEC_H264              = 0x61766331_u32 # 'avc1'
    CODEC_HEVC              = 0x68766331_u32 # 'hvc1'
    CODEC_VP9               = 0x76703039_u32 # 'vp09'
    CODEC_AV1               = 0x61763031_u32 # 'av01'
    CODEC_PRORES_422_HQ     = 0x61706368_u32 # 'apch'
    CODEC_PRORES_422        = 0x6170636E_u32 # 'apcn'
    CODEC_PRORES_422_LT     = 0x61706373_u32 # 'apcs'
    CODEC_PRORES_422_PROXY  = 0x6170636F_u32 # 'apco'
    CODEC_PRORES_4444       = 0x61703468_u32 # 'ap4h'
    CODEC_PRORES_4444_XQ    = 0x61703478_u32 # 'ap4x'
    CF_NUMBER_SINT32        =          3_i64
    CF_STRING_ENCODING_UTF8 = 0x08000100_u32

    private lib LibVTDL
      RTLD_DEFAULT = Pointer(Void).new(UInt64::MAX - 1_u64) # (void*)-2 on macOS
      fun dlsym(handle : Void*, symbol : LibC::Char*) : Void*
    end

    alias VTIsHWDecodeFn = (UInt32) -> UInt8
    alias VTRegSupplementalFn = (UInt32) -> Void

    @@supplemental_registered = Set(UInt32).new
    @@hw_decode_probe_cache = Hash(UInt32, Bool).new

    def self.available? : Bool
      true
    end

    def self.backend_name : String
      "VideoToolbox"
    end

    def self.decode_supported?(codec : String) : Bool
      case codec
      when "avc1", "avc3", "hvc1", "hev1"
        true
      when "apch", "apcn", "apcs", "apco", "ap4h", "ap4x"
        true
      when "vp09", "vp9"
        probe_hw_decode_supported(CODEC_VP9)
      when "av01", "av1"
        probe_hw_decode_supported(CODEC_AV1)
      else
        false
      end
    end

    protected def self.prores_codec_type(codec : String) : UInt32?
      case codec
      when "apch" then CODEC_PRORES_422_HQ
      when "apcn" then CODEC_PRORES_422
      when "apcs" then CODEC_PRORES_422_LT
      when "apco" then CODEC_PRORES_422_PROXY
      when "ap4h" then CODEC_PRORES_4444
      when "ap4x" then CODEC_PRORES_4444_XQ
      else             nil
      end
    end

    def self.encode_supported?(codec : String) : Bool
      {"avc1", "hvc1"}.includes?(codec)
    end

    protected def self.register_supplemental_decoder(codec_type : UInt32) : Nil
      return if @@supplemental_registered.includes?(codec_type)
      @@supplemental_registered.add(codec_type)
      sym = LibVTDL.dlsym(LibVTDL::RTLD_DEFAULT, "VTRegisterSupplementalVideoDecoderIfAvailable")
      return if sym.null?
      fn = VTRegSupplementalFn.new(sym, Pointer(Void).null)
      fn.call(codec_type)
    end

    protected def self.probe_hw_decode_supported(codec_type : UInt32) : Bool
      if cached = @@hw_decode_probe_cache[codec_type]?
        return cached
      end
      register_supplemental_decoder(codec_type)
      sym = LibVTDL.dlsym(LibVTDL::RTLD_DEFAULT, "VTIsHardwareDecodeSupported")
      supported = if sym.null?
                    false
                  else
                    fn = VTIsHWDecodeFn.new(sym, Pointer(Void).null)
                    fn.call(codec_type) != 0_u8
                  end
      @@hw_decode_probe_cache[codec_type] = supported
      supported
    end

    protected def self.make_cmtime(seconds : Float64, timescale : Int32 = 90_000) : LibVideoToolbox::CMTime
      LibVideoToolbox::CMTime.new(
        value: (seconds * timescale).round.to_i64,
        timescale: timescale,
        flags: 1_u32,
        epoch: 0_i64,
      )
    end

    protected def self.invalid_cmtime : LibVideoToolbox::CMTime
      LibVideoToolbox::CMTime.new(value: 0_i64, timescale: 0_i32, flags: 0_u32, epoch: 0_i64)
    end

    # Hardware-accelerated H.264 / HEVC decoder backed by Apple VideoToolbox.
    # Emits planar `NV12` `Kino::Video::Frame`s from hardware `CVPixelBuffer`s.
    class VideoDecoder
      getter codec : String
      getter nal_length_size : Int32
      getter? closed : Bool = false
      property? zero_copy : Bool = false

      @format_desc : LibVideoToolbox::CMVideoFormatDescriptionRef = Pointer(Void).null
      @session : LibVideoToolbox::VTDecompressionSessionRef = Pointer(Void).null
      @pending_buffer : LibVideoToolbox::CVImageBufferRef = Pointer(Void).null
      @pending_pts : LibVideoToolbox::CMTime = LibVideoToolbox::CMTime.new
      @pending_duration : LibVideoToolbox::CMTime = LibVideoToolbox::CMTime.new
      @last_status : Int32 = 0
      @current_index : Int32 = 0
      @current_keyframe : Bool = false
      @self_box : Pointer(Void) = Pointer(Void).null

      def initialize(@codec : String, codec_config : Bytes = Bytes.empty, *, @width : Int32 = 0, @height : Int32 = 0)
        @nal_length_size = 4
        @self_box = Box.box(self)
        create_format_description!(codec_config)
        create_session!
      end

      def decode_sample(sample : Bytes, *, pts : Float64 = 0.0, duration : Float64 = 0.0,
                        index : Int32 = 0, keyframe : Bool = false) : Kino::Video::Frame?
        raise Error.new("VideoDecoder is closed") if @closed
        return if sample.empty?

        release_pending_buffer
        @last_status = 0
        @current_index = index
        @current_keyframe = keyframe

        block_buf = create_block_buffer(sample)
        sample_buf = create_sample_buffer(block_buf, sample.size, pts, duration)
        LibVideoToolbox.cf_release(block_buf)

        info_flags = 0_u32
        decode_status = LibVideoToolbox.vt_decompression_session_decode_frame(
          @session,
          sample_buf,
          0_u32,
          Pointer(Void).null,
          pointerof(info_flags),
        )
        LibVideoToolbox.vt_decompression_session_wait_for_asynchronous_frames(@session)
        LibVideoToolbox.cf_release(sample_buf)

        raise Error.new("VTDecompressionSessionDecodeFrame failed (#{decode_status})") unless decode_status == 0
        raise Error.new("VideoToolbox decode callback error (#{@last_status})") unless @last_status == 0

        buf = @pending_buffer
        return if buf.null?
        @pending_buffer = Pointer(Void).null

        if @zero_copy
          io_surface = LibVideoToolbox.cv_pixel_buffer_get_io_surface(buf)
          unless io_surface.null?
            width = LibVideoToolbox.cv_pixel_buffer_get_width(buf).to_i32
            height = LibVideoToolbox.cv_pixel_buffer_get_height(buf).to_i32
            fmt_type = LibVideoToolbox.cv_pixel_buffer_get_pixel_format_type(buf)
            color_range = fmt_type == PIXEL_FORMAT_NV12_FULL ? ColorRange::Full : ColorRange::Limited
            pts_sec = @pending_pts.timescale > 0 ? @pending_pts.value.to_f64 / @pending_pts.timescale.to_f64 : 0.0
            dur_sec = @pending_duration.timescale > 0 ? @pending_duration.value.to_f64 / @pending_duration.timescale.to_f64 : 0.0
            surface = Kino::Video::NativeSurface.new(buf, io_surface, width, height) do |ptr|
              LibVideoToolbox.cf_release(ptr)
            end
            return Kino::Video::Frame.new(
              width,
              height,
              PixelFormat::NV12,
              [] of Bytes,
              [] of Int32,
              pts: pts_sec,
              duration: dur_sec,
              index: @current_index,
              keyframe: @current_keyframe,
              color_space: ColorSpace::BT709,
              color_range: color_range,
              native_surface: surface,
            )
          end
        end

        begin
          LibVideoToolbox.cv_pixel_buffer_lock_base_address(buf, 1_u64)
          begin
            extract_nv12_frame(buf, @pending_pts, @pending_duration)
          ensure
            LibVideoToolbox.cv_pixel_buffer_unlock_base_address(buf, 1_u64)
          end
        ensure
          LibVideoToolbox.cf_release(buf)
        end
      end

      def close : Nil
        return if @closed
        @closed = true
        release_pending_buffer
        unless @session.null?
          LibVideoToolbox.vt_decompression_session_invalidate(@session)
          LibVideoToolbox.cf_release(@session)
          @session = Pointer(Void).null
        end
        unless @format_desc.null?
          LibVideoToolbox.cf_release(@format_desc)
          @format_desc = Pointer(Void).null
        end
      end

      def finalize
        close
      end

      private def release_pending_buffer : Nil
        buf = @pending_buffer
        unless buf.null?
          @pending_buffer = Pointer(Void).null
          LibVideoToolbox.cf_release(buf)
        end
      end

      # Invoked on VideoToolbox's foreign GCD thread: MUST NOT perform any
      # Crystal GC allocations! Retain the CVPixelBuffer and hand it off to
      # the Crystal caller thread in `#decode_sample`.
      protected def handle_decoded_buffer(
        status : Int32,
        image_buffer : LibVideoToolbox::CVImageBufferRef,
        pts : LibVideoToolbox::CMTime,
        duration : LibVideoToolbox::CMTime,
      ) : Nil
        if status != 0 || image_buffer.null?
          @last_status = status
          return
        end

        release_pending_buffer
        LibVideoToolbox.cf_retain(image_buffer)
        @pending_buffer = image_buffer
        @pending_pts = pts
        @pending_duration = duration
      end

      private def extract_nv12_frame(
        image_buffer : LibVideoToolbox::CVImageBufferRef,
        pts : LibVideoToolbox::CMTime,
        duration : LibVideoToolbox::CMTime,
      ) : Kino::Video::Frame
        width = LibVideoToolbox.cv_pixel_buffer_get_width(image_buffer).to_i32
        height = LibVideoToolbox.cv_pixel_buffer_get_height(image_buffer).to_i32
        fmt_type = LibVideoToolbox.cv_pixel_buffer_get_pixel_format_type(image_buffer)
        color_range = fmt_type == PIXEL_FORMAT_NV12_FULL ? ColorRange::Full : ColorRange::Limited

        y_ptr = LibVideoToolbox.cv_pixel_buffer_get_base_address_of_plane(image_buffer, 0_u64)
        y_stride = LibVideoToolbox.cv_pixel_buffer_get_bytes_per_row_of_plane(image_buffer, 0_u64).to_i32
        y_h = LibVideoToolbox.cv_pixel_buffer_get_height_of_plane(image_buffer, 0_u64).to_i32

        uv_ptr = LibVideoToolbox.cv_pixel_buffer_get_base_address_of_plane(image_buffer, 1_u64)
        uv_stride = LibVideoToolbox.cv_pixel_buffer_get_bytes_per_row_of_plane(image_buffer, 1_u64).to_i32
        uv_h = LibVideoToolbox.cv_pixel_buffer_get_height_of_plane(image_buffer, 1_u64).to_i32

        y_bytes = Bytes.new(y_stride * y_h)
        y_bytes.copy_from(y_ptr, y_bytes.size)
        uv_bytes = Bytes.new(uv_stride * uv_h)
        uv_bytes.copy_from(uv_ptr, uv_bytes.size)

        pts_sec = pts.timescale > 0 ? pts.value.to_f64 / pts.timescale.to_f64 : 0.0
        dur_sec = duration.timescale > 0 ? duration.value.to_f64 / duration.timescale.to_f64 : 0.0

        Kino::Video::Frame.new(
          width,
          height,
          PixelFormat::NV12,
          [y_bytes, uv_bytes],
          [y_stride, uv_stride],
          pts: pts_sec,
          duration: dur_sec,
          index: @current_index,
          keyframe: @current_keyframe,
          color_space: ColorSpace::BT709,
          color_range: color_range,
        )
      end

      private def create_block_buffer(sample : Bytes) : LibVideoToolbox::CMBlockBufferRef
        block_buf = Pointer(Void).null
        status = LibVideoToolbox.cm_block_buffer_create_with_memory_block(
          Pointer(Void).null,
          sample.to_unsafe.as(Void*),
          sample.size.to_u64,
          LibVideoToolbox.kCFAllocatorNull,
          Pointer(Void).null,
          0_u64,
          sample.size.to_u64,
          0_u32,
          pointerof(block_buf),
        )
        raise Error.new("CMBlockBufferCreateWithMemoryBlock failed (#{status})") unless status == 0
        block_buf
      end

      private def create_sample_buffer(
        block_buf : LibVideoToolbox::CMBlockBufferRef,
        size : Int32,
        pts : Float64,
        duration : Float64,
      ) : LibVideoToolbox::CMSampleBufferRef
        timing = LibVideoToolbox::CMSampleTimingInfo.new(
          duration: Kino::HW.make_cmtime(duration),
          presentation_time_stamp: Kino::HW.make_cmtime(pts),
          decode_time_stamp: Kino::HW.invalid_cmtime,
        )
        sample_size = size.to_u64
        sample_buf = Pointer(Void).null
        status = LibVideoToolbox.cm_sample_buffer_create_ready(
          Pointer(Void).null,
          block_buf,
          @format_desc,
          1_i64,
          1_i64,
          pointerof(timing),
          1_i64,
          pointerof(sample_size),
          pointerof(sample_buf),
        )
        raise Error.new("CMSampleBufferCreateReady failed (#{status})") unless status == 0
        sample_buf
      end

      private def create_format_description!(config : Bytes) : Nil
        case @codec
        when "hvc1", "hev1"
          create_hevc_format_description!(config)
        when "vp09", "vp9"
          create_vp9_format_description!(config)
        when "av01", "av1"
          create_av1_format_description!(config)
        when "apch", "apcn", "apcs", "apco", "ap4h", "ap4x"
          create_prores_format_description!
        else
          create_h264_format_description!(config)
        end
      end

      private def create_prores_format_description! : Nil
        codec_type = Kino::HW.prores_codec_type(@codec) || raise Error.new("Unsupported ProRes codec: #{@codec}")
        raise Error.new("ProRes VideoDecoder requires positive width and height") unless @width > 0 && @height > 0

        desc = Pointer(Void).null
        status = LibVideoToolbox.cm_video_format_description_create(
          Pointer(Void).null,
          codec_type,
          @width,
          @height,
          Pointer(Void).null,
          pointerof(desc),
        )
        raise Error.new("CMVideoFormatDescriptionCreate failed for ProRes #{@codec} (#{status})") unless status == 0
        @format_desc = desc
      end

      private def create_vp9_format_description!(vpcc : Bytes) : Nil
        unless Kino::HW.probe_hw_decode_supported(CODEC_VP9)
          raise Error.new("VideoToolbox VP9 hardware decoding is not supported on this system")
        end
        raise Error.new("VP9 VideoDecoder requires positive width and height") unless @width > 0 && @height > 0

        # VideoToolbox expects the 12-byte FullBox vpcC payload (4-byte version/flags + 8-byte record).
        atom_bytes = if vpcc.empty?
                       Bytes[1_u8, 0_u8, 0_u8, 0_u8, 0_u8, 10_u8, 0x80_u8, 1_u8, 1_u8, 1_u8, 0_u8, 0_u8]
                     elsif vpcc.size == 8
                       buf = Bytes.new(12)
                       buf[0] = 1_u8
                       buf[4, 8].copy_from(vpcc)
                       buf
                     else
                       vpcc
                     end
        create_atom_format_description!(CODEC_VP9, "vpcC", atom_bytes)
      end

      private def create_av1_format_description!(av1c : Bytes) : Nil
        unless Kino::HW.probe_hw_decode_supported(CODEC_AV1)
          raise Error.new("VideoToolbox AV1 hardware decoding is not supported on this system")
        end
        raise Error.new("AV1 VideoDecoder requires positive width and height") unless @width > 0 && @height > 0

        atom_bytes = av1c.empty? ? Bytes[0x81_u8, 0x04_u8, 0x0C_u8, 0x00_u8] : av1c
        create_atom_format_description!(CODEC_AV1, "av1C", atom_bytes)
      end

      private def create_atom_format_description!(codec_type : UInt32, atom_name : String, atom_bytes : Bytes) : Nil
        atoms = LibVideoToolbox.cf_dictionary_create_mutable(
          Pointer(Void).null,
          1_i64,
          pointerof(LibVideoToolbox.kCFTypeDictionaryKeyCallBacks).as(Void*),
          pointerof(LibVideoToolbox.kCFTypeDictionaryValueCallBacks).as(Void*),
        )
        key_str = LibVideoToolbox.cf_string_create_with_c_string(
          Pointer(Void).null,
          atom_name.to_unsafe,
          CF_STRING_ENCODING_UTF8,
        )
        data_ref = LibVideoToolbox.cf_data_create(
          Pointer(Void).null,
          atom_bytes.to_unsafe,
          atom_bytes.size.to_i64,
        )
        LibVideoToolbox.cf_dictionary_set_value(atoms, key_str, data_ref)

        extensions = LibVideoToolbox.cf_dictionary_create_mutable(
          Pointer(Void).null,
          1_i64,
          pointerof(LibVideoToolbox.kCFTypeDictionaryKeyCallBacks).as(Void*),
          pointerof(LibVideoToolbox.kCFTypeDictionaryValueCallBacks).as(Void*),
        )
        LibVideoToolbox.cf_dictionary_set_value(
          extensions,
          LibVideoToolbox.kCMFormatDescriptionExtension_SampleDescriptionExtensionAtoms,
          atoms,
        )

        desc = Pointer(Void).null
        status = LibVideoToolbox.cm_video_format_description_create(
          Pointer(Void).null,
          codec_type,
          @width,
          @height,
          extensions,
          pointerof(desc),
        )
        LibVideoToolbox.cf_release(extensions)
        LibVideoToolbox.cf_release(atoms)
        LibVideoToolbox.cf_release(data_ref)
        LibVideoToolbox.cf_release(key_str)
        raise Error.new("CMVideoFormatDescriptionCreate failed (#{status})") unless status == 0
        @format_desc = desc
      end

      private def create_h264_format_description!(avcc : Bytes) : Nil
        nal_len, param_sets = parse_avcc(avcc)
        @nal_length_size = nal_len
        ptrs = param_sets.map(&.to_unsafe)
        sizes = param_sets.map(&.size.to_u64)
        desc = Pointer(Void).null
        status = LibVideoToolbox.cm_video_format_description_create_from_h264_parameter_sets(
          Pointer(Void).null,
          param_sets.size.to_u64,
          ptrs.to_unsafe,
          sizes.to_unsafe,
          nal_len,
          pointerof(desc),
        )
        raise Error.new("CMVideoFormatDescriptionCreateFromH264ParameterSets failed (#{status})") unless status == 0
        @format_desc = desc
      end

      private def create_hevc_format_description!(hvcc : Bytes) : Nil
        nal_len, param_sets = parse_hvcc(hvcc)
        @nal_length_size = nal_len
        ptrs = param_sets.map(&.to_unsafe)
        sizes = param_sets.map(&.size.to_u64)
        desc = Pointer(Void).null
        status = LibVideoToolbox.cm_video_format_description_create_from_hevc_parameter_sets(
          Pointer(Void).null,
          param_sets.size.to_u64,
          ptrs.to_unsafe,
          sizes.to_unsafe,
          nal_len,
          Pointer(Void).null,
          pointerof(desc),
        )
        raise Error.new("CMVideoFormatDescriptionCreateFromHEVCParameterSets failed (#{status})") unless status == 0
        @format_desc = desc
      end

      private def create_session! : Nil
        attrs = LibVideoToolbox.cf_dictionary_create_mutable(
          Pointer(Void).null,
          2_i64,
          pointerof(LibVideoToolbox.kCFTypeDictionaryKeyCallBacks).as(Void*),
          pointerof(LibVideoToolbox.kCFTypeDictionaryValueCallBacks).as(Void*),
        )
        pixel_fmt = PIXEL_FORMAT_NV12_VIDEO.to_i32
        fmt_num = LibVideoToolbox.cf_number_create(Pointer(Void).null, CF_NUMBER_SINT32, pointerof(pixel_fmt).as(Void*))
        LibVideoToolbox.cf_dictionary_set_value(attrs, LibVideoToolbox.kCVPixelBufferPixelFormatTypeKey, fmt_num)
        io_surface_props = LibVideoToolbox.cf_dictionary_create_mutable(
          Pointer(Void).null,
          0_i64,
          pointerof(LibVideoToolbox.kCFTypeDictionaryKeyCallBacks).as(Void*),
          pointerof(LibVideoToolbox.kCFTypeDictionaryValueCallBacks).as(Void*),
        )
        LibVideoToolbox.cf_dictionary_set_value(attrs, LibVideoToolbox.kCVPixelBufferIOSurfacePropertiesKey, io_surface_props)

        cb_fn = LibVideoToolbox::DecompressionCallback.new do |ref_con, _src_ref, status, _flags, image_buf, pts, dur|
          decoder = Box(VideoDecoder).unbox(ref_con)
          decoder.handle_decoded_buffer(status, image_buf, pts, dur)
        end
        record = LibVideoToolbox::VTDecompressionOutputCallbackRecord.new(
          decompression_output_callback: cb_fn,
          decompression_output_ref_con: @self_box,
        )

        session = Pointer(Void).null
        status = LibVideoToolbox.vt_decompression_session_create(
          Pointer(Void).null,
          @format_desc,
          Pointer(Void).null,
          attrs,
          pointerof(record),
          pointerof(session),
        )
        LibVideoToolbox.cf_release(io_surface_props)
        LibVideoToolbox.cf_release(fmt_num)
        LibVideoToolbox.cf_release(attrs)
        raise Error.new("VTDecompressionSessionCreate failed (#{status})") unless status == 0
        @session = session
      end

      private def parse_avcc(avcc : Bytes) : {Int32, Array(Bytes)}
        raise Error.new("Truncated avcC record") if avcc.size < 7
        nal_len = (avcc[4] & 0x03_u8).to_i32 + 1
        sets = [] of Bytes
        pos = read_avcc_param_list(avcc, 5, (avcc[5] & 0x1F_u8).to_i32, sets)
        raise Error.new("Truncated avcC PPS count") if pos >= avcc.size
        read_avcc_param_list(avcc, pos, avcc[pos].to_i32, sets)
        raise Error.new("avcC missing SPS/PPS parameter sets") if sets.size < 2
        {nal_len, sets}
      end

      private def read_avcc_param_list(avcc : Bytes, count_pos : Int32, count : Int32, sets : Array(Bytes)) : Int32
        pos = count_pos + 1
        count.times do
          raise Error.new("Truncated avcC parameter set") if pos + 2 > avcc.size
          len = IO::ByteFormat::BigEndian.decode(UInt16, avcc[pos, 2]).to_i32
          pos += 2
          raise Error.new("Truncated avcC parameter payload") if pos + len > avcc.size
          sets << avcc[pos, len]
          pos += len
        end
        pos
      end

      private def parse_hvcc(hvcc : Bytes) : {Int32, Array(Bytes)}
        raise Error.new("Truncated hvcC record") if hvcc.size < 23
        nal_len = (hvcc[21] & 0x03_u8).to_i32 + 1
        num_arrays = hvcc[22].to_i32
        sets = [] of Bytes
        pos = 23
        num_arrays.times do
          break if pos + 3 > hvcc.size
          nal_count = IO::ByteFormat::BigEndian.decode(UInt16, hvcc[pos + 1, 2]).to_i32
          pos += 3
          pos = read_hvcc_nals(hvcc, pos, nal_count, sets)
        end
        raise Error.new("hvcC missing parameter sets") if sets.size < 3
        {nal_len, sets}
      end

      private def read_hvcc_nals(hvcc : Bytes, pos : Int32, nal_count : Int32, sets : Array(Bytes)) : Int32
        nal_count.times do
          break if pos + 2 > hvcc.size
          len = IO::ByteFormat::BigEndian.decode(UInt16, hvcc[pos, 2]).to_i32
          pos += 2
          break if pos + len > hvcc.size
          sets << hvcc[pos, len]
          pos += len
        end
        pos
      end
    end

    # Hardware-accelerated H.264 / HEVC encoder backed by Apple VideoToolbox.
    # Accepts `NV12`, `I420`, or `RGBA8` `Kino::Video::Frame`s and emits AVCC/HVCC samples + `avcC`.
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

      @session : LibVideoToolbox::VTCompressionSessionRef = Pointer(Void).null
      @pending = [] of EncodedSample
      @last_status : Int32 = 0
      @frame_index : Int64 = 0_i64
      @self_box : Pointer(Void) = Pointer(Void).null

      def initialize(@width : Int32, @height : Int32, *, @fps : Int32 = 30, @bitrate : Int32 = 2_000_000, @codec : String = "avc1", @bit_depth : Int32 = 8)
        raise ArgumentError.new("Video dimensions must be positive") unless @width > 0 && @height > 0
        raise ArgumentError.new("Unsupported bit_depth #{@bit_depth} (expected 8 or 10)") unless @bit_depth == 8 || @bit_depth == 10
        raise Error.new("10-bit VideoToolbox encoding is not supported") if @bit_depth != 8
        @self_box = Box.box(self)
        create_session!
      end

      def encode_frame(frame : Kino::Video::Frame) : Array(EncodedSample)
        raise Error.new("VideoEncoder is closed") if @closed
        @pending.clear
        @last_status = 0

        pixel_buf = create_nv12_pixel_buffer(frame)
        begin
          pts = LibVideoToolbox::CMTime.new(value: @frame_index, timescale: @fps, flags: 1_u32, epoch: 0_i64)
          dur = LibVideoToolbox::CMTime.new(value: 1_i64, timescale: @fps, flags: 1_u32, epoch: 0_i64)
          info_flags = 0_u32
          status = LibVideoToolbox.vt_compression_session_encode_frame(
            @session,
            pixel_buf,
            pts,
            dur,
            Pointer(Void).null,
            Pointer(Void).null,
            pointerof(info_flags),
          )
          raise Error.new("VTCompressionSessionEncodeFrame failed (#{status})") unless status == 0
          @frame_index += 1
          LibVideoToolbox.vt_compression_session_complete_frames(@session, Kino::HW.invalid_cmtime)
          raise Error.new("VideoToolbox encode callback error (#{@last_status})") unless @last_status == 0
        ensure
          LibVideoToolbox.cf_release(pixel_buf)
        end
        @pending.dup
      end

      def close : Nil
        return if @closed
        @closed = true
        unless @session.null?
          LibVideoToolbox.vt_compression_session_invalidate(@session)
          LibVideoToolbox.cf_release(@session)
          @session = Pointer(Void).null
        end
      end

      def finalize
        close
      end

      protected def handle_encoded_sample(status : Int32, sample_buf : LibVideoToolbox::CMSampleBufferRef) : Nil
        if status != 0 || sample_buf.null?
          @last_status = status
          return
        end

        extract_avcc_if_needed(sample_buf) if @avcc_config.empty? && @codec == "avc1"
        extract_hvcc_if_needed(sample_buf) if @hvcc_config.empty? && (@codec == "hvc1" || @codec == "hev1")
        payload = extract_sample_payload(sample_buf)
        return if payload.empty?

        @pending << EncodedSample.new(payload, contains_idr_nal?(payload))
      end

      private def extract_sample_payload(sample_buf : LibVideoToolbox::CMSampleBufferRef) : Bytes
        block_buf = LibVideoToolbox.cm_sample_buffer_get_data_buffer(sample_buf)
        return Bytes.empty if block_buf.null?

        len_at_offset = 0_u64
        total_len = 0_u64
        data_ptr = Pointer(UInt8).null
        rc = LibVideoToolbox.cm_block_buffer_get_data_pointer(
          block_buf,
          0_u64,
          pointerof(len_at_offset),
          pointerof(total_len),
          pointerof(data_ptr),
        )
        return Bytes.empty unless rc == 0 && total_len > 0 && !data_ptr.null?

        payload = Bytes.new(total_len.to_i32)
        payload.copy_from(data_ptr, payload.size)
        payload
      end

      private def create_session! : Nil
        cb_fn = LibVideoToolbox::CompressionCallback.new do |ref_con, _src_ref, status, _flags, sbuf|
          encoder = Box(VideoEncoder).unbox(ref_con)
          encoder.handle_encoded_sample(status, sbuf)
        end

        codec_type = @codec == "hvc1" ? CODEC_HEVC : CODEC_H264
        session = Pointer(Void).null
        status = LibVideoToolbox.vt_compression_session_create(
          Pointer(Void).null,
          @width,
          @height,
          codec_type,
          Pointer(Void).null,
          Pointer(Void).null,
          Pointer(Void).null,
          cb_fn,
          @self_box,
          pointerof(session),
        )
        raise Error.new("VTCompressionSessionCreate failed (#{status})") unless status == 0
        @session = session

        configure_session!
        LibVideoToolbox.vt_compression_session_prepare_to_encode_frames(@session)
      end

      private def configure_session! : Nil
        LibVideoToolbox.vt_session_set_property(@session, LibVideoToolbox.kVTCompressionPropertyKey_RealTime, LibVideoToolbox.kCFBooleanTrue)
        LibVideoToolbox.vt_session_set_property(@session, LibVideoToolbox.kVTCompressionPropertyKey_AllowFrameReordering, LibVideoToolbox.kCFBooleanFalse)
        if @codec == "avc1"
          LibVideoToolbox.vt_session_set_property(@session, LibVideoToolbox.kVTCompressionPropertyKey_ProfileLevel, LibVideoToolbox.kVTProfileLevel_H264_Baseline_AutoLevel)
        end
        set_i32_property(LibVideoToolbox.kVTCompressionPropertyKey_AverageBitRate, @bitrate)
        set_i32_property(LibVideoToolbox.kVTCompressionPropertyKey_ExpectedFrameRate, @fps)
      end

      private def set_i32_property(key : LibVideoToolbox::CFStringRef, value : Int32) : Nil
        num = LibVideoToolbox.cf_number_create(Pointer(Void).null, CF_NUMBER_SINT32, pointerof(value).as(Void*))
        LibVideoToolbox.vt_session_set_property(@session, key, num)
        LibVideoToolbox.cf_release(num)
      end

      private def create_nv12_pixel_buffer(frame : Kino::Video::Frame) : LibVideoToolbox::CVPixelBufferRef
        pixel_buf = Pointer(Void).null
        rc = LibVideoToolbox.cv_pixel_buffer_create(
          Pointer(Void).null,
          @width.to_u64,
          @height.to_u64,
          PIXEL_FORMAT_NV12_VIDEO,
          Pointer(Void).null,
          pointerof(pixel_buf),
        )
        raise Error.new("CVPixelBufferCreate failed (#{rc})") unless rc == 0

        y_tight = Bytes.new(@width * @height)
        uv_tight = Bytes.new(((@width + 1) // 2) * 2 * ((@height + 1) // 2))
        frame.to_nv12(y_tight, uv_tight)
        copy_nv12_to_cv_buffer(pixel_buf, y_tight, uv_tight)
        pixel_buf
      end

      private def copy_nv12_to_cv_buffer(pixel_buf : LibVideoToolbox::CVPixelBufferRef, y_tight : Bytes, uv_tight : Bytes) : Nil
        LibVideoToolbox.cv_pixel_buffer_lock_base_address(pixel_buf, 0_u64)
        begin
          y_dst = LibVideoToolbox.cv_pixel_buffer_get_base_address_of_plane(pixel_buf, 0_u64)
          y_stride = LibVideoToolbox.cv_pixel_buffer_get_bytes_per_row_of_plane(pixel_buf, 0_u64).to_i32
          @height.times do |row|
            Slice.new(y_dst + row * y_stride, @width).copy_from(y_tight[row * @width, @width])
          end

          uv_dst = LibVideoToolbox.cv_pixel_buffer_get_base_address_of_plane(pixel_buf, 1_u64)
          uv_stride = LibVideoToolbox.cv_pixel_buffer_get_bytes_per_row_of_plane(pixel_buf, 1_u64).to_i32
          uv_row_bytes = ((@width + 1) // 2) * 2
          uv_h = (@height + 1) // 2
          uv_h.times do |row|
            Slice.new(uv_dst + row * uv_stride, uv_row_bytes).copy_from(uv_tight[row * uv_row_bytes, uv_row_bytes])
          end
        ensure
          LibVideoToolbox.cv_pixel_buffer_unlock_base_address(pixel_buf, 0_u64)
        end
      end

      private def extract_avcc_if_needed(sample_buf : LibVideoToolbox::CMSampleBufferRef) : Nil
        desc = LibVideoToolbox.cm_sample_buffer_get_format_description(sample_buf)
        return if desc.null?

        sps_ptr = Pointer(UInt8).null
        sps_size = 0_u64
        count = 0_u64
        nal_len = 4_i32
        rc0 = LibVideoToolbox.cm_video_format_description_get_h264_parameter_set_at_index(
          desc, 0_u64, pointerof(sps_ptr), pointerof(sps_size), pointerof(count), pointerof(nal_len)
        )
        return unless rc0 == 0 && count >= 2 && sps_size >= 4

        pps_ptr = Pointer(UInt8).null
        pps_size = 0_u64
        rc1 = LibVideoToolbox.cm_video_format_description_get_h264_parameter_set_at_index(
          desc, 1_u64, pointerof(pps_ptr), pointerof(pps_size), Pointer(LibC::SizeT).null, Pointer(Int32).null
        )
        return unless rc1 == 0 && pps_size > 0

        sps = Bytes.new(sps_size.to_i32)
        sps.copy_from(sps_ptr, sps.size)
        pps = Bytes.new(pps_size.to_i32)
        pps.copy_from(pps_ptr, pps.size)
        @avcc_config = AnnexB.build_avcc(sps, pps, nal_len)
      end

      private def extract_hvcc_if_needed(sample_buf : LibVideoToolbox::CMSampleBufferRef) : Nil
        desc = LibVideoToolbox.cm_sample_buffer_get_format_description(sample_buf)
        return if desc.null?

        atoms = LibVideoToolbox.cm_format_description_get_extension(
          desc,
          LibVideoToolbox.kCMFormatDescriptionExtension_SampleDescriptionExtensionAtoms,
        )
        return if atoms.null?

        key_str = LibVideoToolbox.cf_string_create_with_c_string(
          Pointer(Void).null,
          "hvcC".to_unsafe,
          CF_STRING_ENCODING_UTF8,
        )
        begin
          data_ref = LibVideoToolbox.cf_dictionary_get_value(atoms, key_str)
          return if data_ref.null?
          len = LibVideoToolbox.cf_data_get_length(data_ref).to_i32
          ptr = LibVideoToolbox.cf_data_get_byte_ptr(data_ref)
          return if len <= 0 || ptr.null?
          buf = Bytes.new(len)
          buf.copy_from(ptr, len)
          @hvcc_config = buf
        ensure
          LibVideoToolbox.cf_release(key_str)
        end
      end

      private def contains_idr_nal?(avcc_payload : Bytes) : Bool
        pos = 0
        hevc = @codec == "hvc1" || @codec == "hev1"
        while pos + 4 <= avcc_payload.size
          nal_len = IO::ByteFormat::BigEndian.decode(UInt32, avcc_payload[pos, 4]).to_i32
          pos += 4
          break if nal_len <= 0 || pos + nal_len > avcc_payload.size
          if hevc
            nal_type = (avcc_payload[pos] >> 1) & 0x3F_u8
            return true if nal_type >= 16_u8 && nal_type <= 21_u8
          else
            nal_type = avcc_payload[pos] & 0x1F_u8
            return true if nal_type == 5_u8
          end
          pos += nal_len
        end
        false
      end
    end
  end
{% end %}
