{% if flag?(:linux) %}
  require "./vaapi/av1"
  require "./vaapi/h264"
  require "./vaapi/hevc"
  require "./vaapi/vp9"
  require "./vaapi/enc_av1"
  require "./vaapi/enc_h264"
  require "./vaapi/enc_hevc"
  require "./vaapi/enc_vp9"

  module Kino::HW
    # Runtime-loaded Linux VA-API backend using `dlopen("libva.so.2")` and
    # `dlopen("libva-drm.so.2")`. Compiling on Linux never requires `libva-dev`
    # or `-lva` at link time; if libva or a DRM render node is unavailable at
    # runtime, probing cleanly reports `available? == false`.
    module VAAPI
      @[Link("dl")]
      lib LibDL
        RTLD_LAZY  = 0x0001
        RTLD_LOCAL = 0x0000

        struct VAConfigAttrib
          type : Int32
          value : UInt32
        end

        struct VAImageFormat
          fourcc : UInt32
          byte_order : UInt32
          bits_per_pixel : UInt32
          depth : UInt32
          red_mask : UInt32
          green_mask : UInt32
          blue_mask : UInt32
          alpha_mask : UInt32
          va_reserved : StaticArray(UInt32, 4)
        end

        struct VAImage
          image_id : UInt32
          format : VAImageFormat
          buf : UInt32
          width : UInt16
          height : UInt16
          data_size : UInt32
          num_planes : UInt32
          pitches : StaticArray(UInt32, 3)
          offsets : StaticArray(UInt32, 3)
          num_palette_entries : Int32
          entry_bytes : Int32
          component_order : StaticArray(Int8, 4)
          va_reserved : StaticArray(UInt32, 4)
        end

        fun dlopen(filename : LibC::Char*, flags : Int32) : Void*
        fun dlsym(handle : Void*, symbol : LibC::Char*) : Void*
        fun dlclose(handle : Void*) : Int32
      end

      alias VAConfigAttrib = LibDL::VAConfigAttrib
      alias VAImageFormat = LibDL::VAImageFormat
      alias VAImage = LibDL::VAImage

      VA_STATUS_SUCCESS                  =          0_i32
      VA_INVALID_ID                      = 0xFFFFFFFF_u32
      VA_RT_FORMAT_YUV420                = 0x00000001_u32
      VA_RT_FORMAT_YUV420_10             = 0x00000100_u32
      VA_PROGRESSIVE                     = 0x00000001_i32
      VA_CONFIG_ATTRIB_RT_FMT            =          0_i32
      VA_CONFIG_ATTRIB_RATE_CONTROL      =          5_i32
      VA_CONFIG_ATTRIB_PACKED_HDRS       =         10_i32
      VA_CONFIG_ATTRIB_HEVC_FEATURES     =         50_i32
      VA_CONFIG_ATTRIB_AV1_EXT2          =         54_i32
      VA_ATTRIB_NOT_SUPPORTED            = 0x80000000_u32
      VA_RC_CBR                          = 0x00000002_u32
      VA_RC_VBR                          = 0x00000004_u32
      VA_RC_CQP                          = 0x00000010_u32
      VA_ENC_PACKED_HEADER_NONE          = 0x00000000_u32
      VA_ENC_PACKED_HEADER_SEQ           = 0x00000001_u32
      VA_ENC_PACKED_HEADER_PIC           = 0x00000002_u32
      VA_ENC_PACKED_HEADER_SLICE         = 0x00000004_u32
      VA_ENC_PACKED_HEADER_RAW_DATA      = 0x00000010_u32
      VA_ENC_PACKED_HEADER_TYPE_SEQ      =          1_u32
      VA_ENC_PACKED_HEADER_TYPE_PIC      =          2_u32
      VA_ENC_PACKED_HEADER_TYPE_SLICE    =          3_u32
      VA_ENC_PACKED_HEADER_TYPE_RAW_DATA =          4_u32
      VA_FOURCC_NV12                     = 0x3231564E_u32
      VA_FOURCC_P010                     = 0x30313050_u32
      VA_SLICE_DATA_FLAG_ALL             =       0x00_u32

      # VAProfile constants from <va/va.h>
      VA_PROFILE_H264_MAIN                 =  6_i32
      VA_PROFILE_H264_HIGH                 =  7_i32
      VA_PROFILE_H264_CONSTRAINED_BASELINE = 13_i32
      VA_PROFILE_HEVC_MAIN                 = 17_i32
      VA_PROFILE_HEVC_MAIN10               = 18_i32
      VA_PROFILE_VP9_PROFILE0              = 19_i32
      VA_PROFILE_VP9_PROFILE2              = 21_i32
      VA_PROFILE_AV1_PROFILE0              = 32_i32
      VA_PROFILE_AV1_PROFILE1              = 33_i32

      # VAEntrypoint constants from <va/va.h>
      VA_ENTRYPOINT_VLD          = 1_i32
      VA_ENTRYPOINT_ENC_SLICE    = 6_i32
      VA_ENTRYPOINT_ENC_SLICE_LP = 8_i32

      # VABufferType constants from <va/va.h>
      VA_PICTURE_PARAMETER_BUFFER_TYPE       =  0_i32
      VA_IQ_MATRIX_BUFFER_TYPE               =  1_i32
      VA_SLICE_PARAMETER_BUFFER_TYPE         =  4_i32
      VA_SLICE_DATA_BUFFER_TYPE              =  5_i32
      VA_ENC_CODED_BUFFER_TYPE               = 21_i32
      VA_ENC_SEQUENCE_PARAMETER_BUFFER_TYPE  = 22_i32
      VA_ENC_PICTURE_PARAMETER_BUFFER_TYPE   = 23_i32
      VA_ENC_SLICE_PARAMETER_BUFFER_TYPE     = 24_i32
      VA_ENC_PACKED_HEADER_PARAM_BUFFER_TYPE = 25_i32
      VA_ENC_PACKED_HEADER_DATA_BUFFER_TYPE  = 26_i32
      VA_ENC_MISC_PARAMETER_BUFFER_TYPE      = 27_i32

      VA_ENC_MISC_PARAM_TYPE_FRAME_RATE   = 0_i32
      VA_ENC_MISC_PARAM_TYPE_RATE_CONTROL = 1_i32
      VA_ENC_MISC_PARAM_TYPE_HRD          = 5_i32

      alias VAGetDisplayDRMFn = (Int32) -> Void*
      alias VAInitializeFn = (Void*, Int32*, Int32*) -> Int32
      alias VATerminateFn = (Void*) -> Int32
      alias VAMaxNumProfilesFn = (Void*) -> Int32
      alias VAQueryConfigProfilesFn = (Void*, Int32*, Int32*) -> Int32
      alias VAMaxNumEntrypointsFn = (Void*) -> Int32
      alias VAQueryConfigEntrypointsFn = (Void*, Int32, Int32*, Int32*) -> Int32
      alias VAGetConfigAttributesFn = (Void*, Int32, Int32, VAConfigAttrib*, Int32) -> Int32
      alias VACreateConfigFn = (Void*, Int32, Int32, VAConfigAttrib*, Int32, UInt32*) -> Int32
      alias VADestroyConfigFn = (Void*, UInt32) -> Int32
      alias VACreateSurfacesFn = (Void*, UInt32, UInt32, UInt32, UInt32*, UInt32, Void*, UInt32) -> Int32
      alias VADestroySurfacesFn = (Void*, UInt32*, Int32) -> Int32
      alias VACreateContextFn = (Void*, UInt32, Int32, Int32, Int32, UInt32*, Int32, UInt32*) -> Int32
      alias VADestroyContextFn = (Void*, UInt32) -> Int32
      alias VACreateBufferFn = (Void*, UInt32, Int32, UInt32, UInt32, Void*, UInt32*) -> Int32
      alias VADestroyBufferFn = (Void*, UInt32) -> Int32
      alias VABeginPictureFn = (Void*, UInt32, UInt32) -> Int32
      alias VARenderPictureFn = (Void*, UInt32, UInt32*, Int32) -> Int32
      alias VAEndPictureFn = (Void*, UInt32) -> Int32
      alias VASyncSurfaceFn = (Void*, UInt32) -> Int32
      alias VADeriveImageFn = (Void*, UInt32, VAImage*) -> Int32
      alias VAMaxNumImageFormatsFn = (Void*) -> Int32
      alias VAQueryImageFormatsFn = (Void*, VAImageFormat*, Int32*) -> Int32
      alias VACreateImageFn = (Void*, VAImageFormat*, Int32, Int32, VAImage*) -> Int32
      alias VAGetImageFn = (Void*, UInt32, Int32, Int32, UInt32, UInt32, UInt32) -> Int32
      alias VAPutImageFn = (Void*, UInt32, UInt32, Int32, Int32, UInt32, UInt32, Int32, Int32, UInt32, UInt32) -> Int32
      alias VADestroyImageFn = (Void*, UInt32) -> Int32
      alias VAMapBufferFn = (Void*, UInt32, Void**) -> Int32
      alias VAUnmapBufferFn = (Void*, UInt32) -> Int32

      struct Symbols
        getter va_get_display_drm : VAGetDisplayDRMFn
        getter va_initialize : VAInitializeFn
        getter va_terminate : VATerminateFn
        getter va_max_num_profiles : VAMaxNumProfilesFn
        getter va_query_config_profiles : VAQueryConfigProfilesFn
        getter va_max_num_entrypoints : VAMaxNumEntrypointsFn
        getter va_query_config_entrypoints : VAQueryConfigEntrypointsFn
        getter va_get_config_attributes : VAGetConfigAttributesFn
        getter va_create_config : VACreateConfigFn
        getter va_destroy_config : VADestroyConfigFn
        getter va_create_surfaces : VACreateSurfacesFn
        getter va_destroy_surfaces : VADestroySurfacesFn
        getter va_create_context : VACreateContextFn
        getter va_destroy_context : VADestroyContextFn
        getter va_create_buffer : VACreateBufferFn
        getter va_destroy_buffer : VADestroyBufferFn
        getter va_begin_picture : VABeginPictureFn
        getter va_render_picture : VARenderPictureFn
        getter va_end_picture : VAEndPictureFn
        getter va_sync_surface : VASyncSurfaceFn
        getter va_derive_image : VADeriveImageFn
        getter va_max_num_image_formats : VAMaxNumImageFormatsFn
        getter va_query_image_formats : VAQueryImageFormatsFn
        getter va_create_image : VACreateImageFn
        getter va_get_image : VAGetImageFn
        getter va_put_image : VAPutImageFn
        getter va_destroy_image : VADestroyImageFn
        getter va_map_buffer : VAMapBufferFn
        getter va_unmap_buffer : VAUnmapBufferFn

        def initialize(
          @va_get_display_drm,
          @va_initialize,
          @va_terminate,
          @va_max_num_profiles,
          @va_query_config_profiles,
          @va_max_num_entrypoints,
          @va_query_config_entrypoints,
          @va_get_config_attributes,
          @va_create_config,
          @va_destroy_config,
          @va_create_surfaces,
          @va_destroy_surfaces,
          @va_create_context,
          @va_destroy_context,
          @va_create_buffer,
          @va_destroy_buffer,
          @va_begin_picture,
          @va_render_picture,
          @va_end_picture,
          @va_sync_surface,
          @va_derive_image,
          @va_max_num_image_formats,
          @va_query_image_formats,
          @va_create_image,
          @va_get_image,
          @va_put_image,
          @va_destroy_image,
          @va_map_buffer,
          @va_unmap_buffer,
        )
        end
      end

      struct ProbeResult
        getter? available : Bool
        getter device_path : String?
        getter major_version : Int32
        getter minor_version : Int32
        getter decode_codecs : Set(String)
        getter encode_codecs : Set(String)
        getter decode_profiles : Hash(String, Int32)
        getter decode_profile_sets : Hash(String, Set(Int32))
        getter encode_profiles : Hash(String, {Int32, Int32})
        getter encode_profile_map : Hash(Int32, Int32)
        getter symbols : Symbols?

        def initialize(
          @available : Bool,
          @device_path : String? = nil,
          @major_version : Int32 = 0,
          @minor_version : Int32 = 0,
          @decode_codecs : Set(String) = Set(String).new,
          @encode_codecs : Set(String) = Set(String).new,
          @decode_profiles : Hash(String, Int32) = Hash(String, Int32).new,
          @decode_profile_sets : Hash(String, Set(Int32)) = Hash(String, Set(Int32)).new,
          @encode_profiles : Hash(String, {Int32, Int32}) = Hash(String, {Int32, Int32}).new,
          @encode_profile_map : Hash(Int32, Int32) = Hash(Int32, Int32).new,
          @symbols : Symbols? = nil,
        )
        end
      end

      @@probe_result : ProbeResult? = nil
      @@libva_handle : Void* = Pointer(Void).null
      @@libva_drm_handle : Void* = Pointer(Void).null

      def self.probe : ProbeResult
        if cached = @@probe_result
          return cached
        end
        result = run_probe
        @@probe_result = result
        result
      end

      def self.normalize_codec(codec : String) : String?
        case codec
        when "avc1", "avc3" then "avc1"
        when "hvc1", "hev1" then "hvc1"
        when "vp09", "vp9"  then "vp09"
        when "av01", "av1"  then "av01"
        else                     nil
        end
      end

      private def self.codec_for_profile(profile : Int32) : String?
        case profile
        when VA_PROFILE_H264_CONSTRAINED_BASELINE, VA_PROFILE_H264_MAIN, VA_PROFILE_H264_HIGH
          "avc1"
        when VA_PROFILE_HEVC_MAIN, VA_PROFILE_HEVC_MAIN10
          "hvc1"
        when VA_PROFILE_VP9_PROFILE0, VA_PROFILE_VP9_PROFILE2
          "vp09"
        when VA_PROFILE_AV1_PROFILE0, VA_PROFILE_AV1_PROFILE1
          "av01"
        else
          nil
        end
      end

      private def self.profile_priority(profile : Int32) : Int32
        case profile
        when VA_PROFILE_H264_HIGH                 then 30
        when VA_PROFILE_H264_MAIN                 then 20
        when VA_PROFILE_H264_CONSTRAINED_BASELINE then 10
        when VA_PROFILE_HEVC_MAIN                 then 30
        when VA_PROFILE_HEVC_MAIN10               then 10
        when VA_PROFILE_VP9_PROFILE0              then 30
        when VA_PROFILE_VP9_PROFILE2              then 10
        when VA_PROFILE_AV1_PROFILE0              then 30
        when VA_PROFILE_AV1_PROFILE1              then 10
        else                                           10
        end
      end

      private def self.enc_profile_priority(profile : Int32, entrypoint : Int32) : Int32
        base = case profile
               when VA_PROFILE_H264_CONSTRAINED_BASELINE then 30
               when VA_PROFILE_H264_MAIN                 then 20
               when VA_PROFILE_H264_HIGH                 then 10
               when VA_PROFILE_HEVC_MAIN                 then 30
               when VA_PROFILE_HEVC_MAIN10               then 10
               when VA_PROFILE_VP9_PROFILE0              then 30
               when VA_PROFILE_VP9_PROFILE2              then 10
               when VA_PROFILE_AV1_PROFILE0              then 30
               when VA_PROFILE_AV1_PROFILE1              then 10
               else                                           5
               end
        base + (entrypoint == VA_ENTRYPOINT_ENC_SLICE ? 2 : 1)
      end

      private def self.load_symbols : Symbols?
        flags = LibDL::RTLD_LAZY | LibDL::RTLD_LOCAL
        va_h = LibDL.dlopen("libva.so.2", flags)
        return if va_h.null?
        drm_h = LibDL.dlopen("libva-drm.so.2", flags)
        if drm_h.null?
          LibDL.dlclose(va_h)
          return
        end

        get_drm = resolve(drm_h, "vaGetDisplayDRM", VAGetDisplayDRMFn)
        init = resolve(va_h, "vaInitialize", VAInitializeFn)
        term = resolve(va_h, "vaTerminate", VATerminateFn)
        max_p = resolve(va_h, "vaMaxNumProfiles", VAMaxNumProfilesFn)
        qry_p = resolve(va_h, "vaQueryConfigProfiles", VAQueryConfigProfilesFn)
        max_e = resolve(va_h, "vaMaxNumEntrypoints", VAMaxNumEntrypointsFn)
        qry_e = resolve(va_h, "vaQueryConfigEntrypoints", VAQueryConfigEntrypointsFn)
        get_a = resolve(va_h, "vaGetConfigAttributes", VAGetConfigAttributesFn)
        c_cfg = resolve(va_h, "vaCreateConfig", VACreateConfigFn)
        d_cfg = resolve(va_h, "vaDestroyConfig", VADestroyConfigFn)
        c_srf = resolve(va_h, "vaCreateSurfaces", VACreateSurfacesFn)
        d_srf = resolve(va_h, "vaDestroySurfaces", VADestroySurfacesFn)
        c_ctx = resolve(va_h, "vaCreateContext", VACreateContextFn)
        d_ctx = resolve(va_h, "vaDestroyContext", VADestroyContextFn)
        c_buf = resolve(va_h, "vaCreateBuffer", VACreateBufferFn)
        d_buf = resolve(va_h, "vaDestroyBuffer", VADestroyBufferFn)
        b_pic = resolve(va_h, "vaBeginPicture", VABeginPictureFn)
        r_pic = resolve(va_h, "vaRenderPicture", VARenderPictureFn)
        e_pic = resolve(va_h, "vaEndPicture", VAEndPictureFn)
        sync = resolve(va_h, "vaSyncSurface", VASyncSurfaceFn)
        d_img = resolve(va_h, "vaDeriveImage", VADeriveImageFn)
        m_fmt = resolve(va_h, "vaMaxNumImageFormats", VAMaxNumImageFormatsFn)
        q_fmt = resolve(va_h, "vaQueryImageFormats", VAQueryImageFormatsFn)
        c_img = resolve(va_h, "vaCreateImage", VACreateImageFn)
        g_img = resolve(va_h, "vaGetImage", VAGetImageFn)
        p_img = resolve(va_h, "vaPutImage", VAPutImageFn)
        x_img = resolve(va_h, "vaDestroyImage", VADestroyImageFn)
        map_b = resolve(va_h, "vaMapBuffer", VAMapBufferFn)
        unm_b = resolve(va_h, "vaUnmapBuffer", VAUnmapBufferFn)

        unless get_drm && init && term && max_p && qry_p && max_e && qry_e && get_a &&
               c_cfg && d_cfg && c_srf && d_srf && c_ctx && d_ctx &&
               c_buf && d_buf && b_pic && r_pic && e_pic && sync &&
               d_img && m_fmt && q_fmt && c_img && g_img && p_img && x_img && map_b && unm_b
          LibDL.dlclose(drm_h)
          LibDL.dlclose(va_h)
          return
        end

        @@libva_handle = va_h
        @@libva_drm_handle = drm_h
        Symbols.new(
          get_drm, init, term, max_p, qry_p, max_e, qry_e, get_a,
          c_cfg, d_cfg, c_srf, d_srf, c_ctx, d_ctx,
          c_buf, d_buf, b_pic, r_pic, e_pic, sync,
          d_img, m_fmt, q_fmt, c_img, g_img, p_img, x_img, map_b, unm_b,
        )
      end

      private def self.resolve(handle : Void*, name : String, proc_type : T.class) : T? forall T
        ptr = LibDL.dlsym(handle, name)
        return if ptr.null?
        T.new(ptr, Pointer(Void).null)
      end

      private def self.run_probe : ProbeResult
        syms = load_symbols
        return ProbeResult.new(false) unless syms

        (128..135).each do |node_idx|
          path = "/dev/dri/renderD#{node_idx}"
          fd = LibC.open(path, LibC::O_RDWR | LibC::O_CLOEXEC)
          next if fd < 0

          dpy = syms.va_get_display_drm.call(fd)
          if dpy.null?
            LibC.close(fd)
            next
          end

          major = 0_i32
          minor = 0_i32
          if syms.va_initialize.call(dpy, pointerof(major), pointerof(minor)) != VA_STATUS_SUCCESS
            LibC.close(fd)
            next
          end

          begin
            decode_codecs = Set(String).new
            encode_codecs = Set(String).new
            decode_profiles = Hash(String, Int32).new
            decode_profile_sets = Hash(String, Set(Int32)).new
            encode_profiles = Hash(String, {Int32, Int32}).new
            encode_profile_map = Hash(Int32, Int32).new

            max_profiles = syms.va_max_num_profiles.call(dpy)
            max_entrypoints = syms.va_max_num_entrypoints.call(dpy)
            if max_profiles > 0 && max_entrypoints > 0
              profiles = Slice(Int32).new(max_profiles, 0_i32)
              num_profiles = 0_i32
              if syms.va_query_config_profiles.call(dpy, profiles.to_unsafe, pointerof(num_profiles)) == VA_STATUS_SUCCESS
                entrypoints = Slice(Int32).new(max_entrypoints, 0_i32)
                num_profiles.times do |i|
                  profile = profiles[i]
                  codec = codec_for_profile(profile)
                  next unless codec

                  num_ep = 0_i32
                  next unless syms.va_query_config_entrypoints.call(dpy, profile, entrypoints.to_unsafe, pointerof(num_ep)) == VA_STATUS_SUCCESS
                  num_ep.times do |j|
                    ep = entrypoints[j]
                    if ep == VA_ENTRYPOINT_VLD
                      decode_codecs.add(codec)
                      pset = decode_profile_sets[codec] ||= Set(Int32).new
                      pset.add(profile)
                      prev = decode_profiles[codec]?
                      if prev.nil? || profile_priority(profile) > profile_priority(prev)
                        decode_profiles[codec] = profile
                      end
                    elsif ep == VA_ENTRYPOINT_ENC_SLICE || ep == VA_ENTRYPOINT_ENC_SLICE_LP
                      encode_codecs.add(codec)
                      prev_ep = encode_profile_map[profile]?
                      if prev_ep.nil? || ep == VA_ENTRYPOINT_ENC_SLICE
                        encode_profile_map[profile] = ep
                      end
                      prev_enc = encode_profiles[codec]?
                      if prev_enc.nil? || enc_profile_priority(profile, ep) > enc_profile_priority(prev_enc[0], prev_enc[1])
                        encode_profiles[codec] = {profile, ep}
                      end
                    end
                  end
                end
              end
            end

            return ProbeResult.new(
              available: true,
              device_path: path,
              major_version: major,
              minor_version: minor,
              decode_codecs: decode_codecs,
              encode_codecs: encode_codecs,
              decode_profiles: decode_profiles,
              decode_profile_sets: decode_profile_sets,
              encode_profiles: encode_profiles,
              encode_profile_map: encode_profile_map,
              symbols: syms,
            )
          ensure
            syms.va_terminate.call(dpy)
            LibC.close(fd)
          end
        end

        ProbeResult.new(false)
      end
    end

    def self.available? : Bool
      VAAPI.probe.available?
    end

    def self.backend_name : String
      probe = VAAPI.probe
      if probe.available?
        "VA-API (#{probe.major_version}.#{probe.minor_version})"
      else
        "Software (VA-API unavailable)"
      end
    end

    def self.decode_supported?(codec : String) : Bool
      probe = VAAPI.probe
      return false unless probe.available?
      norm = VAAPI.normalize_codec(codec)
      case norm
      when "vp09"
        if pset = probe.decode_profile_sets["vp09"]?
          pset.includes?(VAAPI::VA_PROFILE_VP9_PROFILE0)
        else
          false
        end
      when "avc1"
        probe.decode_profiles.has_key?("avc1")
      when "hvc1"
        if pset = probe.decode_profile_sets["hvc1"]?
          pset.includes?(VAAPI::VA_PROFILE_HEVC_MAIN)
        else
          false
        end
      when "av01"
        if pset = probe.decode_profile_sets["av01"]?
          pset.includes?(VAAPI::VA_PROFILE_AV1_PROFILE0)
        else
          false
        end
      else
        false
      end
    end

    def self.encode_supported?(codec : String) : Bool
      probe = VAAPI.probe
      return false unless probe.available?
      norm = VAAPI.normalize_codec(codec)
      case norm
      when "avc1", "hvc1", "vp09", "av01"
        probe.encode_profiles.has_key?(norm)
      else
        false
      end
    end

    # Linux VA-API hardware video decoder managing DRM render-node display,
    # VAConfig, VASurface pool, VAContext, and NV12 staging image lifecycle.
    # Raises `Kino::HW::Error` cleanly if VA-API or the requested codec is
    # unavailable so callers can fall back to software decoding.
    class VideoDecoder
      getter codec : String
      getter nal_length_size : Int32 = 4
      getter? closed : Bool = false
      property? zero_copy : Bool = false

      @norm_codec : String
      @probe : VAAPI::ProbeResult
      @syms : VAAPI::Symbols
      @fd : Int32 = -1
      @display : Void* = Pointer(Void).null
      @config_id : UInt32 = VAAPI::VA_INVALID_ID
      @context_id : UInt32 = VAAPI::VA_INVALID_ID
      @va_profile : Int32 = -1
      @bit_depth : Int32 = 8
      @surfaces : Array(UInt32) = [] of UInt32
      @width : Int32
      @height : Int32
      @alloc_width : Int32 = 0
      @alloc_height : Int32 = 0
      @nv12_format : VAAPI::VAImageFormat? = nil
      @p010_format : VAAPI::VAImageFormat? = nil
      @staging_image : VAAPI::VAImage = VAAPI::VAImage.new
      @has_staging_image : Bool = false
      @staging_width : Int32 = 0
      @staging_height : Int32 = 0
      @staging_fourcc : UInt32 = 0_u32
      @vp9 : VAAPI::VP9Context? = nil
      @h264 : VAAPI::H264Context? = nil
      @hevc : VAAPI::HEVCContext? = nil
      @av1 : VAAPI::AV1Context? = nil

      def initialize(@codec : String, codec_config : Bytes = Bytes.empty, *, @width : Int32 = 0, @height : Int32 = 0)
        probe = VAAPI.probe
        syms = probe.symbols
        dev_path = probe.device_path
        unless probe.available? && syms && dev_path
          raise Error.new("Hardware video decoding is not available on this platform (#{Kino::HW.backend_name})")
        end

        norm = VAAPI.normalize_codec(@codec)
        unless norm && Kino::HW.decode_supported?(@codec)
          raise Error.new("VA-API hardware decoding is not supported for codec '#{@codec}'")
        end

        @probe = probe
        @norm_codec = norm
        if @norm_codec == "avc1"
          h264 = VAAPI::H264Context.new
          h264.load_avcc(codec_config) unless codec_config.empty?
          @nal_length_size = h264.nal_length_size
          @h264 = h264
        elsif @norm_codec == "hvc1"
          hevc = VAAPI::HEVCContext.new
          hevc.load_hvcc(codec_config) unless codec_config.empty?
          @nal_length_size = hevc.nal_length_size
          @hevc = hevc
        elsif @norm_codec == "av01"
          av1 = VAAPI::AV1Context.new
          av1.load_av1c(codec_config) unless codec_config.empty?
          @av1 = av1
        end

        profile, init_bit_depth = select_va_profile(probe, norm)
        unless profile
          raise Error.new("VA-API hardware decoding is not supported for codec '#{@codec}'")
        end

        @syms = syms
        @fd = LibC.open(dev_path, LibC::O_RDWR | LibC::O_CLOEXEC)
        raise Error.new("Failed to open VA-API DRM device #{dev_path}") if @fd < 0

        @display = @syms.va_get_display_drm.call(@fd)
        if @display.null?
          close
          raise Error.new("vaGetDisplayDRM failed for #{dev_path}")
        end

        major = 0_i32
        minor = 0_i32
        if @syms.va_initialize.call(@display, pointerof(major), pointerof(minor)) != VAAPI::VA_STATUS_SUCCESS
          @display = Pointer(Void).null
          close
          raise Error.new("vaInitialize failed for #{dev_path}")
        end

        begin
          query_image_formats!
          ensure_decode_profile!(profile, init_bit_depth)

          if @norm_codec == "vp09"
            @vp9 = VAAPI::VP9Context.new
            allocate_surfaces!(@width, @height, 12) if @width > 0 && @height > 0
          elsif @norm_codec == "avc1"
            if sps = @h264.try(&.active_sps)
              allocate_surfaces!(sps.coded_width, sps.coded_height, 20)
            elsif @width > 0 && @height > 0
              allocate_surfaces!((@width + 15) & ~15, (@height + 15) & ~15, 20)
            end
          elsif @norm_codec == "hvc1"
            if sps = @hevc.try(&.active_sps)
              allocate_surfaces!(sps.width, sps.height, 20)
            elsif @width > 0 && @height > 0
              allocate_surfaces!((@width + 15) & ~15, (@height + 15) & ~15, 20)
            end
          elsif @norm_codec == "av01"
            if seq = @av1.try(&.seq_header)
              allocate_surfaces!(seq.max_frame_width_minus_1 + 1, seq.max_frame_height_minus_1 + 1, 14)
            elsif @width > 0 && @height > 0
              allocate_surfaces!(@width, @height, 14)
            end
          end
        rescue ex
          close
          raise ex
        end
      end

      def decode_sample(sample : Bytes, *, pts : Float64 = 0.0, duration : Float64 = 0.0,
                        index : Int32 = 0, keyframe : Bool = false) : Kino::Video::Frame?
        raise Error.new("VideoDecoder is closed") if @closed
        return if sample.empty?

        case @norm_codec
        when "vp09"
          decode_vp9_sample(sample, pts: pts, duration: duration, index: index, keyframe: keyframe)
        when "avc1"
          decode_h264_sample(sample, pts: pts, duration: duration, index: index, keyframe: keyframe)
        when "hvc1"
          decode_hevc_sample(sample, pts: pts, duration: duration, index: index, keyframe: keyframe)
        when "av01"
          decode_av1_sample(sample, pts: pts, duration: duration, index: index, keyframe: keyframe)
        else
          raise Error.new("VA-API decoding for '#{@codec}' is not implemented")
        end
      end

      def close : Nil
        return if @closed
        @closed = true
        unless @display.null?
          destroy_staging_image
          destroy_surfaces_and_context
          if @config_id != VAAPI::VA_INVALID_ID
            @syms.va_destroy_config.call(@display, @config_id)
            @config_id = VAAPI::VA_INVALID_ID
          end
          @syms.va_terminate.call(@display)
          @display = Pointer(Void).null
        end
        if @fd >= 0
          LibC.close(@fd)
          @fd = -1
        end
      end

      def finalize
        close
      end

      private def select_va_profile(probe : VAAPI::ProbeResult, norm : String) : {Int32?, Int32}
        if norm == "avc1" && (pset = probe.decode_profile_sets["avc1"]?)
          if sps = @h264.try(&.active_sps)
            if sps.profile_idc == 66 && pset.includes?(VAAPI::VA_PROFILE_H264_CONSTRAINED_BASELINE)
              return {VAAPI::VA_PROFILE_H264_CONSTRAINED_BASELINE, 8}
            elsif sps.profile_idc == 77 && pset.includes?(VAAPI::VA_PROFILE_H264_MAIN)
              return {VAAPI::VA_PROFILE_H264_MAIN, 8}
            end
          end
          return {VAAPI::VA_PROFILE_H264_HIGH, 8} if pset.includes?(VAAPI::VA_PROFILE_H264_HIGH)
          return {VAAPI::VA_PROFILE_H264_MAIN, 8} if pset.includes?(VAAPI::VA_PROFILE_H264_MAIN)
          return {VAAPI::VA_PROFILE_H264_CONSTRAINED_BASELINE, 8} if pset.includes?(VAAPI::VA_PROFILE_H264_CONSTRAINED_BASELINE)
        elsif norm == "hvc1" && (pset = probe.decode_profile_sets["hvc1"]?)
          if (sps = @hevc.try(&.active_sps)) && sps.bit_depth == 10
            return {VAAPI::VA_PROFILE_HEVC_MAIN10, 10} if pset.includes?(VAAPI::VA_PROFILE_HEVC_MAIN10)
            return {nil, 10}
          end
        elsif norm == "av01" && (pset = probe.decode_profile_sets["av01"]?)
          if (seq = @av1.try(&.seq_header)) && seq.bit_depth == 10
            return {VAAPI::VA_PROFILE_AV1_PROFILE0, 10} if pset.includes?(VAAPI::VA_PROFILE_AV1_PROFILE0)
            return {nil, 10}
          end
        end
        {probe.decode_profiles[norm]?, 8}
      end

      private def ensure_decode_profile!(needed_profile : Int32, needed_bit_depth : Int32) : Nil
        return if @config_id != VAAPI::VA_INVALID_ID && @va_profile == needed_profile && @bit_depth == needed_bit_depth

        pset = @probe.decode_profile_sets[@norm_codec]?
        unless pset && pset.includes?(needed_profile)
          raise Error.new("VA-API hardware decoding is not supported for #{needed_bit_depth}-bit '#{@codec}'")
        end

        destroy_surfaces_and_context
        if @config_id != VAAPI::VA_INVALID_ID
          @syms.va_destroy_config.call(@display, @config_id)
          @config_id = VAAPI::VA_INVALID_ID
        end

        rt_fmt = needed_bit_depth == 10 ? VAAPI::VA_RT_FORMAT_YUV420_10 : VAAPI::VA_RT_FORMAT_YUV420
        attrib = VAAPI::VAConfigAttrib.new(type: VAAPI::VA_CONFIG_ATTRIB_RT_FMT, value: rt_fmt)
        cfg_id = VAAPI::VA_INVALID_ID
        rc = @syms.va_create_config.call(@display, needed_profile, VAAPI::VA_ENTRYPOINT_VLD, pointerof(attrib), 1_i32, pointerof(cfg_id))
        unless rc == VAAPI::VA_STATUS_SUCCESS
          raise Error.new("vaCreateConfig failed for #{needed_bit_depth}-bit codec '#{@codec}' (#{rc})")
        end
        @config_id = cfg_id
        @va_profile = needed_profile
        @bit_depth = needed_bit_depth
      end

      private def decode_av1_sample(
        sample : Bytes,
        *,
        pts : Float64,
        duration : Float64,
        index : Int32,
        keyframe : Bool,
      ) : Kino::Video::Frame?
        av1 = @av1 || raise Error.new("AV1 decoder state not initialized")
        obus = av1.parse_obus(sample)
        shown_frame : Kino::Video::Frame? = nil
        pending_hdr : VAAPI::AV1Context::ParsedHeader? = nil
        pending_tgs = [] of VAAPI::AV1Context::TileGroup

        flush_pending = -> do
          if hdr = pending_hdr
            unless pending_tgs.empty?
              if f = submit_av1_frame!(av1, hdr, pending_tgs, pts: pts, duration: duration, index: index, keyframe: keyframe)
                shown_frame = f
              end
            end
            pending_hdr = nil
            pending_tgs.clear
          end
        end

        obus.each do |obu|
          case obu.obu_type
          when 1 # OBU_SEQUENCE_HEADER
            flush_pending.call
            av1.parse_sequence_header(obu.payload)
          when 3 # OBU_FRAME_HEADER
            flush_pending.call
            hdr = av1.parse_frame_header(obu.payload)
            if hdr.show_existing_frame
              if f = show_existing_av1_frame(av1, hdr, pts: pts, duration: duration, index: index, keyframe: keyframe)
                shown_frame = f
              end
            else
              pending_hdr = hdr
            end
          when 4 # OBU_TILE_GROUP
            if hdr = pending_hdr
              pending_tgs << av1.parse_tile_group(obu.payload, hdr)
            end
          when 6 # OBU_FRAME (header + tile group)
            flush_pending.call
            hdr = av1.parse_frame_header(obu.payload)
            if hdr.show_existing_frame
              if f = show_existing_av1_frame(av1, hdr, pts: pts, duration: duration, index: index, keyframe: keyframe)
                shown_frame = f
              end
            else
              tg_slice = obu.payload[hdr.header_byte_size..]
              tg = av1.parse_tile_group(tg_slice, hdr)
              if f = submit_av1_frame!(av1, hdr, [tg], pts: pts, duration: duration, index: index, keyframe: keyframe)
                shown_frame = f
              end
            end
          end
        end

        flush_pending.call
        shown_frame
      end

      private def show_existing_av1_frame(
        av1 : VAAPI::AV1Context,
        hdr : VAAPI::AV1Context::ParsedHeader,
        *,
        pts : Float64,
        duration : Float64,
        index : Int32,
        keyframe : Bool,
      ) : Kino::Video::Frame?
        rs = av1.ref_slots[hdr.frame_to_show_map_idx]
        return nil if rs.surface_id == VAAPI::VA_INVALID_ID
        seq = av1.seq_header
        read_surface_nv12(
          rs.surface_id,
          hdr.upscaled_width,
          hdr.height,
          pts: pts,
          duration: duration,
          index: index,
          keyframe: keyframe || rs.frame_type == 0,
          color_space: seq ? seq.kino_color_space : ColorSpace::BT709,
          color_range: seq ? seq.kino_color_range : ColorRange::Limited,
        )
      end

      private def submit_av1_frame!(
        av1 : VAAPI::AV1Context,
        hdr : VAAPI::AV1Context::ParsedHeader,
        tile_groups : Array(VAAPI::AV1Context::TileGroup),
        *,
        pts : Float64,
        duration : Float64,
        index : Int32,
        keyframe : Bool,
      ) : Kino::Video::Frame?
        seq = av1.seq_header || raise Error.new("AV1 sequence header missing")
        if @va_profile != VAAPI::VA_PROFILE_AV1_PROFILE0 || @bit_depth != seq.bit_depth
          av1.reset_surfaces
          ensure_decode_profile!(VAAPI::VA_PROFILE_AV1_PROFILE0, seq.bit_depth)
        end

        out_w = hdr.upscaled_width
        out_h = hdr.height
        alloc_w = Math.max(out_w, seq.max_frame_width_minus_1 + 1)
        alloc_h = Math.max(out_h, seq.max_frame_height_minus_1 + 1)

        if @surfaces.empty? || alloc_w > @alloc_width || alloc_h > @alloc_height ||
           (hdr.frame_type == 0 && hdr.show_frame && (alloc_w != @alloc_width || alloc_h != @alloc_height))
          av1.reset_surfaces if hdr.frame_type == 0 || @surfaces.empty?
          allocate_surfaces!(alloc_w, alloc_h, 14)
        end

        target_surface = av1.pick_free_surface(@surfaces)
        display_surface = hdr.apply_grain ? av1.pick_free_surface(@surfaces, exclude: target_surface) : target_surface

        pic = hdr.pic_param
        pic.current_frame = target_surface
        pic.current_display_picture = display_surface

        buf_ids = Array(UInt32).new(1 + tile_groups.size * 2)
        begin
          buf_ids << create_buffer!(VAAPI::VA_PICTURE_PARAMETER_BUFFER_TYPE, sizeof(VAAPI::LibAV1::VADecPictureParameterBufferAV1).to_u32, pointerof(pic).as(Void*))
          tile_groups.each do |tg|
            next if tg.tiles.empty?
            buf_ids << create_buffer!(
              VAAPI::VA_SLICE_PARAMETER_BUFFER_TYPE,
              sizeof(VAAPI::LibAV1::VASliceParameterBufferAV1).to_u32,
              tg.tiles.to_unsafe.as(Void*),
              num_elements: tg.tiles.size.to_u32,
            )
            buf_ids << create_buffer!(VAAPI::VA_SLICE_DATA_BUFFER_TYPE, tg.data.size.to_u32, tg.data.to_unsafe.as(Void*))
          end

          submit_picture_array!(display_surface, buf_ids)
        ensure
          buf_ids.reverse_each do |bid|
            @syms.va_destroy_buffer.call(@display, bid)
          end
        end

        av1.update_references(hdr, target_surface)

        if hdr.show_frame
          read_surface_nv12(
            display_surface,
            out_w,
            out_h,
            pts: pts,
            duration: duration,
            index: index,
            keyframe: keyframe || hdr.frame_type == 0,
            color_space: seq.kino_color_space,
            color_range: seq.kino_color_range,
          )
        else
          nil
        end
      end

      private def decode_hevc_sample(
        sample : Bytes,
        *,
        pts : Float64,
        duration : Float64,
        index : Int32,
        keyframe : Bool,
      ) : Kino::Video::Frame?
        hevc = @hevc || raise Error.new("HEVC decoder state not initialized")
        nals = hevc.extract_nals(sample)
        slice_nals = [] of Bytes

        nals.each do |nal|
          next if nal.size < 2
          nal_type = ((nal[0] >> 1) & 0x3F_u8).to_i32
          case nal_type
          when 33 then hevc.parse_sps(nal)
          when 34 then hevc.parse_pps(nal)
          when 0..21
            slice_nals << nal
          end
        end
        return nil if slice_nals.empty?

        first_slice = hevc.parse_slice(slice_nals.first)
        pps = hevc.pps_map[first_slice.pps_id]? || raise Error.new("Unknown HEVC PPS id #{first_slice.pps_id}")
        sps = hevc.sps_map[pps.sps_id]? || raise Error.new("Unknown HEVC SPS id #{pps.sps_id}")

        needed_bd = sps.bit_depth
        needed_profile = needed_bd == 10 ? VAAPI::VA_PROFILE_HEVC_MAIN10 : VAAPI::VA_PROFILE_HEVC_MAIN
        if @va_profile != needed_profile || @bit_depth != needed_bd
          hevc.reset_dpb
          ensure_decode_profile!(needed_profile, needed_bd)
        end

        if @surfaces.empty? || sps.width != @alloc_width || sps.height != @alloc_height
          hevc.reset_dpb
          allocate_surfaces!(sps.width, sps.height, 20)
        end

        target_surface = hevc.pick_free_surface(@surfaces)
        prepared = hevc.prepare_picture(slice_nals, target_surface)

        pic_param = prepared.pic_param
        buf_ids = Array(UInt32).new(2 + prepared.slice_params.size * 2)
        begin
          buf_ids << create_buffer!(VAAPI::VA_PICTURE_PARAMETER_BUFFER_TYPE, sizeof(VAAPI::LibHEVC::VAPictureParameterBufferHEVC).to_u32, pointerof(pic_param).as(Void*))
          if iq = prepared.iq_matrix
            iq_buf = iq
            buf_ids << create_buffer!(VAAPI::VA_IQ_MATRIX_BUFFER_TYPE, sizeof(VAAPI::LibHEVC::VAIQMatrixBufferHEVC).to_u32, pointerof(iq_buf).as(Void*))
          end

          prepared.slice_params.each_with_index do |sp, idx|
            slice_p = sp
            nal = prepared.slice_nals[idx]
            buf_ids << create_buffer!(VAAPI::VA_SLICE_PARAMETER_BUFFER_TYPE, sizeof(VAAPI::LibHEVC::VASliceParameterBufferHEVC).to_u32, pointerof(slice_p).as(Void*))
            buf_ids << create_buffer!(VAAPI::VA_SLICE_DATA_BUFFER_TYPE, nal.size.to_u32, nal.to_unsafe.as(Void*))
          end

          submit_picture_array!(target_surface, buf_ids)
        ensure
          buf_ids.reverse_each do |bid|
            @syms.va_destroy_buffer.call(@display, bid)
          end
        end

        hevc.commit_picture(prepared, target_surface)

        read_surface_nv12(
          target_surface,
          sps.display_width,
          sps.display_height,
          crop_left: sps.crop_left_px,
          crop_top: sps.crop_top_px,
          pts: pts,
          duration: duration,
          index: index,
          keyframe: keyframe || prepared.keyframe,
          color_space: sps.display_height >= 720 ? ColorSpace::BT709 : ColorSpace::BT601,
          color_range: ColorRange::Limited,
        )
      end

      private def decode_h264_sample(
        sample : Bytes,
        *,
        pts : Float64,
        duration : Float64,
        index : Int32,
        keyframe : Bool,
      ) : Kino::Video::Frame?
        h264 = @h264 || raise Error.new("H.264 decoder state not initialized")
        nals = h264.extract_nals(sample)
        slice_nals = [] of Bytes

        nals.each do |nal|
          next if nal.empty?
          nal_type = nal[0] & 0x1F_u8
          case nal_type
          when 7_u8 then h264.parse_sps(nal)
          when 8_u8 then h264.parse_pps(nal)
          when 1_u8, 5_u8
            slice_nals << nal
          end
        end
        return nil if slice_nals.empty?

        first_slice = h264.parse_slice(slice_nals.first)
        pps = h264.pps_map[first_slice.pps_id]? || raise Error.new("Unknown H.264 PPS id #{first_slice.pps_id}")
        sps = h264.sps_map[pps.sps_id]? || raise Error.new("Unknown H.264 SPS id #{pps.sps_id}")

        coded_w = sps.coded_width
        coded_h = sps.coded_height
        if @surfaces.empty? || coded_w != @alloc_width || coded_h != @alloc_height
          h264.reset_dpb
          allocate_surfaces!(coded_w, coded_h, 20)
        end

        target_surface = h264.pick_free_surface(@surfaces)
        prepared = h264.prepare_picture(slice_nals, target_surface)

        pic_param = prepared.pic_param
        iq_matrix = prepared.iq_matrix

        buf_ids = Array(UInt32).new(2 + prepared.slice_params.size * 2)
        begin
          buf_ids << create_buffer!(VAAPI::VA_PICTURE_PARAMETER_BUFFER_TYPE, sizeof(VAAPI::LibH264::VAPictureParameterBufferH264).to_u32, pointerof(pic_param).as(Void*))
          buf_ids << create_buffer!(VAAPI::VA_IQ_MATRIX_BUFFER_TYPE, sizeof(VAAPI::LibH264::VAIQMatrixBufferH264).to_u32, pointerof(iq_matrix).as(Void*))

          prepared.slice_params.each_with_index do |sp, idx|
            slice_p = sp
            nal = prepared.slice_nals[idx]
            buf_ids << create_buffer!(VAAPI::VA_SLICE_PARAMETER_BUFFER_TYPE, sizeof(VAAPI::LibH264::VASliceParameterBufferH264).to_u32, pointerof(slice_p).as(Void*))
            buf_ids << create_buffer!(VAAPI::VA_SLICE_DATA_BUFFER_TYPE, nal.size.to_u32, nal.to_unsafe.as(Void*))
          end

          submit_picture_array!(target_surface, buf_ids)
        ensure
          buf_ids.reverse_each do |bid|
            @syms.va_destroy_buffer.call(@display, bid)
          end
        end

        h264.commit_picture(prepared, target_surface)

        read_surface_nv12(
          target_surface,
          sps.display_width,
          sps.display_height,
          crop_left: sps.crop_left_px,
          crop_top: sps.crop_top_px,
          pts: pts,
          duration: duration,
          index: index,
          keyframe: keyframe || prepared.keyframe,
          color_space: sps.color_space,
          color_range: sps.color_range,
        )
      end

      private def submit_picture_array!(surface_id : UInt32, buffers : Array(UInt32)) : Nil
        rc = @syms.va_begin_picture.call(@display, @context_id, surface_id)
        raise Error.new("vaBeginPicture failed (#{rc})") unless rc == VAAPI::VA_STATUS_SUCCESS

        rc = @syms.va_render_picture.call(@display, @context_id, buffers.to_unsafe, buffers.size)
        unless rc == VAAPI::VA_STATUS_SUCCESS
          @syms.va_end_picture.call(@display, @context_id)
          raise Error.new("vaRenderPicture failed (#{rc})")
        end

        rc = @syms.va_end_picture.call(@display, @context_id)
        raise Error.new("vaEndPicture failed (#{rc})") unless rc == VAAPI::VA_STATUS_SUCCESS

        rc = @syms.va_sync_surface.call(@display, surface_id)
        raise Error.new("vaSyncSurface failed (#{rc})") unless rc == VAAPI::VA_STATUS_SUCCESS
      end

      private def decode_vp9_sample(
        sample : Bytes,
        *,
        pts : Float64,
        duration : Float64,
        index : Int32,
        keyframe : Bool,
      ) : Kino::Video::Frame?
        vp9 = @vp9 || raise Error.new("VP9 decoder state not initialized")
        subframes = VAAPI::VP9Context.split_superframe(sample)
        shown_frame : Kino::Video::Frame? = nil

        subframes.each do |subframe|
          next if subframe.empty?
          parsed = vp9.parse_frame(subframe)

          if parsed.show_existing_frame?
            surf = vp9.ref_surfaces[parsed.frame_to_show_map_idx]
            next if surf == VAAPI::VA_INVALID_ID
            shown_frame = read_surface_nv12(
              surf,
              parsed.width,
              parsed.height,
              pts: pts,
              duration: duration,
              index: index,
              keyframe: keyframe,
              color_space: parsed.color_space,
              color_range: parsed.color_range,
            )
            next
          end

          raise Error.new("VP9 frame has invalid dimensions #{parsed.width}x#{parsed.height}") unless parsed.width > 0 && parsed.height > 0

          needed_profile = parsed.profile == 2 ? VAAPI::VA_PROFILE_VP9_PROFILE2 : VAAPI::VA_PROFILE_VP9_PROFILE0
          if @va_profile != needed_profile || @bit_depth != parsed.bit_depth
            vp9.reset_surfaces
            ensure_decode_profile!(needed_profile, parsed.bit_depth)
          end

          # Ensure surfaces & context are allocated and large enough.
          if @surfaces.empty? || (parsed.keyframe? && (parsed.width != @alloc_width || parsed.height != @alloc_height)) ||
             parsed.width > @alloc_width || parsed.height > @alloc_height
            vp9.reset_surfaces if parsed.keyframe? || @surfaces.empty?
            allocate_surfaces!(parsed.width, parsed.height, 12)
          end

          target_surface = vp9.pick_free_surface(@surfaces)

          pic_param = parsed.pic_param
          slice_param = parsed.slice_param

          pic_buf = create_buffer!(VAAPI::VA_PICTURE_PARAMETER_BUFFER_TYPE, sizeof(VAAPI::LibVP9::VADecPictureParameterBufferVP9).to_u32, pointerof(pic_param).as(Void*))
          slice_buf = create_buffer!(VAAPI::VA_SLICE_PARAMETER_BUFFER_TYPE, sizeof(VAAPI::LibVP9::VASliceParameterBufferVP9).to_u32, pointerof(slice_param).as(Void*))
          data_buf = create_buffer!(VAAPI::VA_SLICE_DATA_BUFFER_TYPE, subframe.size.to_u32, subframe.to_unsafe.as(Void*))

          begin
            submit_picture!(target_surface, StaticArray[pic_buf, slice_buf, data_buf])
          ensure
            @syms.va_destroy_buffer.call(@display, data_buf)
            @syms.va_destroy_buffer.call(@display, slice_buf)
            @syms.va_destroy_buffer.call(@display, pic_buf)
          end

          vp9.update_references(parsed.refresh_frame_flags, target_surface, parsed.width, parsed.height)

          if parsed.show_frame?
            shown_frame = read_surface_nv12(
              target_surface,
              parsed.width,
              parsed.height,
              pts: pts,
              duration: duration,
              index: index,
              keyframe: keyframe || parsed.keyframe?,
              color_space: parsed.color_space,
              color_range: parsed.color_range,
            )
          end
        end

        shown_frame
      end

      private def create_buffer!(buf_type : Int32, size : UInt32, data : Void*, num_elements : UInt32 = 1_u32) : UInt32
        buf_id = VAAPI::VA_INVALID_ID
        rc = @syms.va_create_buffer.call(@display, @context_id, buf_type, size, num_elements, data, pointerof(buf_id))
        unless rc == VAAPI::VA_STATUS_SUCCESS
          raise Error.new("vaCreateBuffer(type=#{buf_type}, size=#{size}, count=#{num_elements}) failed (#{rc})")
        end
        buf_id
      end

      private def submit_picture!(surface_id : UInt32, buffers : StaticArray(UInt32, N)) : Nil forall N
        rc = @syms.va_begin_picture.call(@display, @context_id, surface_id)
        raise Error.new("vaBeginPicture failed (#{rc})") unless rc == VAAPI::VA_STATUS_SUCCESS

        bufs = buffers
        rc = @syms.va_render_picture.call(@display, @context_id, bufs.to_unsafe, N)
        unless rc == VAAPI::VA_STATUS_SUCCESS
          @syms.va_end_picture.call(@display, @context_id)
          raise Error.new("vaRenderPicture failed (#{rc})")
        end

        rc = @syms.va_end_picture.call(@display, @context_id)
        raise Error.new("vaEndPicture failed (#{rc})") unless rc == VAAPI::VA_STATUS_SUCCESS

        rc = @syms.va_sync_surface.call(@display, surface_id)
        raise Error.new("vaSyncSurface failed (#{rc})") unless rc == VAAPI::VA_STATUS_SUCCESS
      end

      private def query_image_formats! : Nil
        max_fmts = @syms.va_max_num_image_formats.call(@display)
        return if max_fmts <= 0
        fmts = Slice.new(max_fmts) { VAAPI::VAImageFormat.new }
        num_fmts = 0_i32
        return unless @syms.va_query_image_formats.call(@display, fmts.to_unsafe, pointerof(num_fmts)) == VAAPI::VA_STATUS_SUCCESS
        num_fmts.times do |i|
          case fmts[i].fourcc
          when VAAPI::VA_FOURCC_NV12
            @nv12_format = fmts[i]
          when VAAPI::VA_FOURCC_P010
            @p010_format = fmts[i]
          end
        end
      end

      private def ensure_staging_image!(w : Int32, h : Int32, fourcc : UInt32) : VAAPI::VAImage
        if @has_staging_image && @staging_width == w && @staging_height == h && @staging_fourcc == fourcc
          return @staging_image
        end
        destroy_staging_image
        fmt = if fourcc == VAAPI::VA_FOURCC_P010
                @p010_format || raise Error.new("VA-API driver does not support P010 image readback")
              else
                @nv12_format || raise Error.new("VA-API driver does not support NV12 image readback")
              end
        img = VAAPI::VAImage.new
        rc = @syms.va_create_image.call(@display, pointerof(fmt), w, h, pointerof(img))
        fmt_name = fourcc == VAAPI::VA_FOURCC_P010 ? "P010" : "NV12"
        raise Error.new("vaCreateImage(#{fmt_name}, #{w}x#{h}) failed (#{rc})") unless rc == VAAPI::VA_STATUS_SUCCESS
        @staging_image = img
        @has_staging_image = true
        @staging_width = w
        @staging_height = h
        @staging_fourcc = fourcc
        img
      end

      private def destroy_staging_image : Nil
        if @has_staging_image
          @syms.va_destroy_image.call(@display, @staging_image.image_id)
          @has_staging_image = false
          @staging_width = 0
          @staging_height = 0
          @staging_fourcc = 0_u32
        end
      end

      private def read_surface_nv12(
        surface_id : UInt32,
        width : Int32,
        height : Int32,
        *,
        pts : Float64,
        duration : Float64,
        index : Int32,
        keyframe : Bool,
        color_space : ColorSpace,
        color_range : ColorRange,
        crop_left : Int32 = 0,
        crop_top : Int32 = 0,
      ) : Kino::Video::Frame
        # Fast path: try vaDeriveImage if it yields an NV12 or P010 image directly.
        derived = VAAPI::VAImage.new
        if @syms.va_derive_image.call(@display, surface_id, pointerof(derived)) == VAAPI::VA_STATUS_SUCCESS
          begin
            if derived.format.fourcc == VAAPI::VA_FOURCC_NV12
              return extract_nv12_from_image(
                derived, width, height,
                crop_left: crop_left, crop_top: crop_top,
                pts: pts, duration: duration, index: index, keyframe: keyframe,
                color_space: color_space, color_range: color_range,
              )
            elsif derived.format.fourcc == VAAPI::VA_FOURCC_P010
              return extract_p010_as_nv12_from_image(
                derived, width, height,
                crop_left: crop_left, crop_top: crop_top,
                pts: pts, duration: duration, index: index, keyframe: keyframe,
                color_space: color_space, color_range: color_range,
              )
            end
          ensure
            @syms.va_destroy_image.call(@display, derived.image_id)
          end
        end

        # Reliable path (required on Intel DG2/Arc discrete GPUs): vaGetImage into cached NV12/P010 VAImage.
        req_w = (width + 1) & ~1
        req_h = (height + 1) & ~1
        want_fourcc = @bit_depth == 10 ? VAAPI::VA_FOURCC_P010 : VAAPI::VA_FOURCC_NV12
        img = ensure_staging_image!(req_w, req_h, want_fourcc)
        rc = @syms.va_get_image.call(
          @display,
          surface_id,
          crop_left,
          crop_top,
          req_w.to_u32,
          req_h.to_u32,
          img.image_id,
        )
        raise Error.new("vaGetImage failed (#{rc})") unless rc == VAAPI::VA_STATUS_SUCCESS

        if want_fourcc == VAAPI::VA_FOURCC_P010
          extract_p010_as_nv12_from_image(
            img, width, height,
            crop_left: 0, crop_top: 0,
            pts: pts, duration: duration, index: index, keyframe: keyframe,
            color_space: color_space, color_range: color_range,
          )
        else
          extract_nv12_from_image(
            img, width, height,
            crop_left: 0, crop_top: 0,
            pts: pts, duration: duration, index: index, keyframe: keyframe,
            color_space: color_space, color_range: color_range,
          )
        end
      end

      private def extract_p010_as_nv12_from_image(
        img : VAAPI::VAImage,
        width : Int32,
        height : Int32,
        *,
        crop_left : Int32,
        crop_top : Int32,
        pts : Float64,
        duration : Float64,
        index : Int32,
        keyframe : Bool,
        color_space : ColorSpace,
        color_range : ColorRange,
      ) : Kino::Video::Frame
        ptr = Pointer(Void).null
        rc = @syms.va_map_buffer.call(@display, img.buf, pointerof(ptr))
        raise Error.new("vaMapBuffer(P010) failed (#{rc})") unless rc == VAAPI::VA_STATUS_SUCCESS

        begin
          base = ptr.as(UInt8*)
          y_pitch = img.pitches[0].to_i32
          y_off = img.offsets[0].to_i32
          uv_pitch = img.pitches[1].to_i32
          uv_off = img.offsets[1].to_i32

          uv_w = (width + 1) // 2
          uv_h = (height + 1) // 2
          uv_row_bytes = uv_w * 2

          y_bytes = Bytes.new(width * height)
          y_dst = y_bytes.to_unsafe
          height.times do |row|
            src_row = (base + y_off + (crop_top + row) * y_pitch + crop_left * 2).as(UInt16*)
            dst_row = y_dst + row * width
            width.times do |col|
              v = (src_row[col].to_u32 + 128_u32) >> 8
              dst_row[col] = v > 255_u32 ? 255_u8 : v.to_u8
            end
          end

          uv_bytes = Bytes.new(uv_row_bytes * uv_h)
          uv_dst = uv_bytes.to_unsafe
          uv_crop_x_bytes = (crop_left >> 1) * 4
          uv_crop_y = crop_top >> 1
          uv_h.times do |row|
            src_row = (base + uv_off + (uv_crop_y + row) * uv_pitch + uv_crop_x_bytes).as(UInt16*)
            dst_row = uv_dst + row * uv_row_bytes
            uv_row_bytes.times do |col|
              v = (src_row[col].to_u32 + 128_u32) >> 8
              dst_row[col] = v > 255_u32 ? 255_u8 : v.to_u8
            end
          end

          Kino::Video::Frame.new(
            width,
            height,
            PixelFormat::NV12,
            [y_bytes, uv_bytes],
            [width, uv_row_bytes],
            pts: pts,
            duration: duration,
            index: index,
            keyframe: keyframe,
            color_space: color_space,
            color_range: color_range,
          )
        ensure
          @syms.va_unmap_buffer.call(@display, img.buf)
        end
      end

      private def extract_nv12_from_image(
        img : VAAPI::VAImage,
        width : Int32,
        height : Int32,
        *,
        crop_left : Int32,
        crop_top : Int32,
        pts : Float64,
        duration : Float64,
        index : Int32,
        keyframe : Bool,
        color_space : ColorSpace,
        color_range : ColorRange,
      ) : Kino::Video::Frame
        ptr = Pointer(Void).null
        rc = @syms.va_map_buffer.call(@display, img.buf, pointerof(ptr))
        raise Error.new("vaMapBuffer failed (#{rc})") unless rc == VAAPI::VA_STATUS_SUCCESS

        begin
          base = ptr.as(UInt8*)
          y_pitch = img.pitches[0].to_i32
          y_off = img.offsets[0].to_i32
          uv_pitch = img.pitches[1].to_i32
          uv_off = img.offsets[1].to_i32

          uv_w = (width + 1) // 2
          uv_h = (height + 1) // 2
          uv_row_bytes = uv_w * 2

          y_bytes = Bytes.new(width * height)
          height.times do |row|
            src = base + y_off + (crop_top + row) * y_pitch + crop_left
            y_bytes[row * width, width].copy_from(src, width)
          end

          uv_bytes = Bytes.new(uv_row_bytes * uv_h)
          uv_crop_x = (crop_left >> 1) * 2
          uv_crop_y = crop_top >> 1
          uv_h.times do |row|
            src = base + uv_off + (uv_crop_y + row) * uv_pitch + uv_crop_x
            uv_bytes[row * uv_row_bytes, uv_row_bytes].copy_from(src, uv_row_bytes)
          end

          Kino::Video::Frame.new(
            width,
            height,
            PixelFormat::NV12,
            [y_bytes, uv_bytes],
            [width, uv_row_bytes],
            pts: pts,
            duration: duration,
            index: index,
            keyframe: keyframe,
            color_space: color_space,
            color_range: color_range,
          )
        ensure
          @syms.va_unmap_buffer.call(@display, img.buf)
        end
      end

      private def destroy_surfaces_and_context : Nil
        if @context_id != VAAPI::VA_INVALID_ID
          @syms.va_destroy_context.call(@display, @context_id)
          @context_id = VAAPI::VA_INVALID_ID
        end
        unless @surfaces.empty?
          @syms.va_destroy_surfaces.call(@display, @surfaces.to_unsafe, @surfaces.size)
          @surfaces.clear
        end
        @alloc_width = 0
        @alloc_height = 0
      end

      private def allocate_surfaces!(w : Int32, h : Int32, count : Int32) : Nil
        destroy_surfaces_and_context
        rt_fmt = @bit_depth == 10 ? VAAPI::VA_RT_FORMAT_YUV420_10 : VAAPI::VA_RT_FORMAT_YUV420
        surfs = Slice(UInt32).new(count, VAAPI::VA_INVALID_ID)
        rc = @syms.va_create_surfaces.call(
          @display,
          rt_fmt,
          w.to_u32,
          h.to_u32,
          surfs.to_unsafe,
          surfs.size.to_u32,
          Pointer(Void).null,
          0_u32,
        )
        unless rc == VAAPI::VA_STATUS_SUCCESS
          raise Error.new("vaCreateSurfaces(#{w}x#{h}, count=#{count}) failed (#{rc})")
        end
        @surfaces = surfs.to_a
        @alloc_width = w
        @alloc_height = h

        ctx_id = VAAPI::VA_INVALID_ID
        rc = @syms.va_create_context.call(
          @display,
          @config_id,
          w,
          h,
          VAAPI::VA_PROGRESSIVE,
          @surfaces.to_unsafe,
          @surfaces.size,
          pointerof(ctx_id),
        )
        unless rc == VAAPI::VA_STATUS_SUCCESS
          destroy_surfaces_and_context
          raise Error.new("vaCreateContext(#{w}x#{h}) failed (#{rc})")
        end
        @context_id = ctx_id
      end
    end

    # Linux VA-API hardware video encoder managing DRM render-node display,
    # VAConfig, VASurface pool, and VAContext lifecycle. Raises `Kino::HW::Error`
    # cleanly if VA-API encoding is unavailable.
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

      @norm_codec : String
      @syms : VAAPI::Symbols
      @fd : Int32 = -1
      @display : Void* = Pointer(Void).null
      @config_id : UInt32 = VAAPI::VA_INVALID_ID
      @context_id : UInt32 = VAAPI::VA_INVALID_ID
      @surfaces : Array(UInt32) = [] of UInt32
      @coded_buf : UInt32 = VAAPI::VA_INVALID_ID
      @aligned_width : Int32 = 0
      @aligned_height : Int32 = 0
      @rc_mode : UInt32 = VAAPI::VA_RC_CQP
      @packed_headers : UInt32 = VAAPI::VA_ENC_PACKED_HEADER_NONE
      @nv12_format : VAAPI::VAImageFormat? = nil
      @p010_format : VAAPI::VAImageFormat? = nil
      @upload_image : VAAPI::VAImage = VAAPI::VAImage.new
      @has_upload_image : Bool = false
      @h264_enc : VAAPI::H264EncoderState? = nil
      @hevc_enc : VAAPI::HEVCEncoderState? = nil
      @vp9_enc : VAAPI::VP9EncoderState? = nil
      @av1_enc : VAAPI::AV1EncoderState? = nil

      def initialize(@width : Int32, @height : Int32, *, @fps : Int32 = 30, @bitrate : Int32 = 2_000_000, @codec : String = "avc1", @bit_depth : Int32 = 8)
        raise ArgumentError.new("Video dimensions must be positive") unless @width > 0 && @height > 0
        raise ArgumentError.new("Unsupported bit_depth #{@bit_depth} (expected 8 or 10)") unless @bit_depth == 8 || @bit_depth == 10

        probe = VAAPI.probe
        syms = probe.symbols
        dev_path = probe.device_path
        unless probe.available? && syms && dev_path
          raise Error.new("Hardware video encoding is not available on this platform (#{Kino::HW.backend_name})")
        end

        norm = VAAPI.normalize_codec(@codec)
        unless norm && Kino::HW.encode_supported?(@codec)
          raise Error.new("VA-API hardware encoding is not supported for codec '#{@codec}'")
        end

        profile_ep = if @bit_depth == 10
                       wanted_profile = case norm
                                        when "hvc1" then VAAPI::VA_PROFILE_HEVC_MAIN10
                                        when "vp09" then VAAPI::VA_PROFILE_VP9_PROFILE2
                                        when "av01" then VAAPI::VA_PROFILE_AV1_PROFILE0
                                        else             nil
                                        end
                       if wanted_profile && (ep = probe.encode_profile_map[wanted_profile]?)
                         {wanted_profile, ep}
                       else
                         nil
                       end
                     else
                       probe.encode_profiles[norm]?
                     end
        unless profile_ep
          raise Error.new("VA-API #{@bit_depth}-bit hardware encoding is not supported for codec '#{@codec}'")
        end
        profile, entrypoint = profile_ep

        @norm_codec = norm
        @syms = syms
        @fd = LibC.open(dev_path, LibC::O_RDWR | LibC::O_CLOEXEC)
        raise Error.new("Failed to open VA-API DRM device #{dev_path}") if @fd < 0

        @display = @syms.va_get_display_drm.call(@fd)
        if @display.null?
          close
          raise Error.new("vaGetDisplayDRM failed for #{dev_path}")
        end

        major = 0_i32
        minor = 0_i32
        if @syms.va_initialize.call(@display, pointerof(major), pointerof(minor)) != VAAPI::VA_STATUS_SUCCESS
          @display = Pointer(Void).null
          close
          raise Error.new("vaInitialize failed for #{dev_path}")
        end

        begin
          case @norm_codec
          when "vp09", "av01"
            @aligned_width = (@width + 63) & ~63
            @aligned_height = (@height + 63) & ~63
          when "hvc1"
            @aligned_width = Math.max(128, (@width + 15) & ~15)
            @aligned_height = Math.max(128, (@height + 15) & ~15)
          else
            @aligned_width = (@width + 15) & ~15
            @aligned_height = (@height + 15) & ~15
          end

          query_image_formats!
          configure_encoder_config!(profile, entrypoint)
          allocate_encoder_resources!

          case @norm_codec
          when "avc1"
            enc = VAAPI::H264EncoderState.new(@width, @height, @fps, @bitrate, profile)
            @avcc_config = enc.avcc_config
            @h264_enc = enc
          when "hvc1"
            hevc_feat = query_config_attrib(profile, entrypoint, VAAPI::VA_CONFIG_ATTRIB_HEVC_FEATURES)
            amp = hevc_feat == VAAPI::VA_ATTRIB_NOT_SUPPORTED ? false : (((hevc_feat >> 4) & 3_u32) != 0_u32)
            sis = hevc_feat == VAAPI::VA_ATTRIB_NOT_SUPPORTED ? false : (((hevc_feat >> 12) & 3_u32) != 0_u32)
            enc = VAAPI::HEVCEncoderState.new(@width, @height, @fps, @bitrate, amp_enabled: amp, strong_intra_smoothing: sis, bit_depth: @bit_depth)
            @hvcc_config = enc.hvcc_config
            @hevc_enc = enc
          when "vp09"
            @vp9_enc = VAAPI::VP9EncoderState.new(@width, @height, @fps, @bitrate)
          when "av01"
            ext2 = query_config_attrib(profile, entrypoint, VAAPI::VA_CONFIG_ATTRIB_AV1_EXT2)
            obu_sz_m1 = ext2 == VAAPI::VA_ATTRIB_NOT_SUPPORTED ? 3 : ((ext2 >> 2) & 0x3_u32).to_i32
            tx_sup = ext2 == VAAPI::VA_ATTRIB_NOT_SUPPORTED ? 4 : ((ext2 >> 4) & 0x7_u32).to_i32
            enc = VAAPI::AV1EncoderState.new(
              @width, @height, @fps, @bitrate,
              obu_size_bytes_minus1: obu_sz_m1,
              tx_mode_support: tx_sup,
              use_cqp: @rc_mode == VAAPI::VA_RC_CQP,
              bit_depth: @bit_depth,
            )
            @av1c_config = enc.av1c_config
            @av1_enc = enc
          end
        rescue ex
          close
          raise ex
        end
      end

      def encode_frame(frame : Kino::Video::Frame) : Array(EncodedSample)
        raise Error.new("VideoEncoder is closed") if @closed

        case @norm_codec
        when "avc1"
          encode_h264_frame(frame)
        when "hvc1"
          encode_hevc_frame(frame)
        when "vp09"
          encode_vp9_frame(frame)
        when "av01"
          encode_av1_frame(frame)
        else
          raise Error.new("VA-API hardware encoding for '#{@codec}' is not implemented")
        end
      end

      def close : Nil
        return if @closed
        @closed = true
        unless @display.null?
          if @has_upload_image
            @syms.va_destroy_image.call(@display, @upload_image.image_id)
            @has_upload_image = false
          end
          if @coded_buf != VAAPI::VA_INVALID_ID
            @syms.va_destroy_buffer.call(@display, @coded_buf)
            @coded_buf = VAAPI::VA_INVALID_ID
          end
          if @context_id != VAAPI::VA_INVALID_ID
            @syms.va_destroy_context.call(@display, @context_id)
            @context_id = VAAPI::VA_INVALID_ID
          end
          unless @surfaces.empty?
            @syms.va_destroy_surfaces.call(@display, @surfaces.to_unsafe, @surfaces.size)
            @surfaces.clear
          end
          if @config_id != VAAPI::VA_INVALID_ID
            @syms.va_destroy_config.call(@display, @config_id)
            @config_id = VAAPI::VA_INVALID_ID
          end
          @syms.va_terminate.call(@display)
          @display = Pointer(Void).null
        end
        if @fd >= 0
          LibC.close(@fd)
          @fd = -1
        end
      end

      def finalize
        close
      end

      private def query_config_attrib(profile : Int32, entrypoint : Int32, attrib_type : Int32) : UInt32
        attr = VAAPI::VAConfigAttrib.new(type: attrib_type, value: VAAPI::VA_ATTRIB_NOT_SUPPORTED)
        if @syms.va_get_config_attributes.call(@display, profile, entrypoint, pointerof(attr), 1) == VAAPI::VA_STATUS_SUCCESS
          attr.value
        else
          VAAPI::VA_ATTRIB_NOT_SUPPORTED
        end
      end

      private def configure_encoder_config!(profile : Int32, entrypoint : Int32) : Nil
        rt_fmt = @bit_depth == 10 ? VAAPI::VA_RT_FORMAT_YUV420_10 : VAAPI::VA_RT_FORMAT_YUV420
        query_attrs = StaticArray[
          VAAPI::VAConfigAttrib.new(type: VAAPI::VA_CONFIG_ATTRIB_RT_FMT, value: 0_u32),
          VAAPI::VAConfigAttrib.new(type: VAAPI::VA_CONFIG_ATTRIB_RATE_CONTROL, value: 0_u32),
          VAAPI::VAConfigAttrib.new(type: VAAPI::VA_CONFIG_ATTRIB_PACKED_HDRS, value: 0_u32),
        ]
        rt_avail = 0_u32
        rc_avail = 0_u32
        packed_avail = 0_u32
        if @syms.va_get_config_attributes.call(@display, profile, entrypoint, query_attrs.to_unsafe, 3) == VAAPI::VA_STATUS_SUCCESS
          rt_avail = query_attrs[0].value
          rc_avail = query_attrs[1].value
          packed_avail = query_attrs[2].value
        end
        if rt_avail != VAAPI::VA_ATTRIB_NOT_SUPPORTED && rt_avail != 0_u32 && (rt_avail & rt_fmt) == 0_u32
          raise Error.new("VA-API #{@bit_depth}-bit surface format is not supported for encoder codec '#{@codec}'")
        end

        @rc_mode = if (rc_avail & VAAPI::VA_RC_CBR) != 0_u32
                     VAAPI::VA_RC_CBR
                   elsif (rc_avail & VAAPI::VA_RC_VBR) != 0_u32
                     VAAPI::VA_RC_VBR
                   else
                     VAAPI::VA_RC_CQP
                   end

        want_packed = case @norm_codec
                      when "avc1", "av01"
                        packed_avail & (VAAPI::VA_ENC_PACKED_HEADER_SEQ | VAAPI::VA_ENC_PACKED_HEADER_PIC)
                      when "hvc1"
                        packed_avail & (VAAPI::VA_ENC_PACKED_HEADER_SEQ | VAAPI::VA_ENC_PACKED_HEADER_SLICE)
                      else
                        VAAPI::VA_ENC_PACKED_HEADER_NONE
                      end
        @packed_headers = want_packed

        attribs = StaticArray[
          VAAPI::VAConfigAttrib.new(type: VAAPI::VA_CONFIG_ATTRIB_RT_FMT, value: rt_fmt),
          VAAPI::VAConfigAttrib.new(type: VAAPI::VA_CONFIG_ATTRIB_RATE_CONTROL, value: @rc_mode),
          VAAPI::VAConfigAttrib.new(type: VAAPI::VA_CONFIG_ATTRIB_PACKED_HDRS, value: @packed_headers),
        ]
        cfg_id = VAAPI::VA_INVALID_ID
        rc = @syms.va_create_config.call(@display, profile, entrypoint, attribs.to_unsafe, 3_i32, pointerof(cfg_id))
        unless rc == VAAPI::VA_STATUS_SUCCESS
          raise Error.new("vaCreateConfig failed for #{@bit_depth}-bit encoder codec '#{@codec}' (#{rc})")
        end
        @config_id = cfg_id
      end

      private def allocate_encoder_resources! : Nil
        rt_fmt = @bit_depth == 10 ? VAAPI::VA_RT_FORMAT_YUV420_10 : VAAPI::VA_RT_FORMAT_YUV420
        # Surface 0 = input frame surface, Surfaces 1..2 = reconstructed reference surfaces
        surfs = Slice(UInt32).new(3, VAAPI::VA_INVALID_ID)
        rc = @syms.va_create_surfaces.call(
          @display,
          rt_fmt,
          @aligned_width.to_u32,
          @aligned_height.to_u32,
          surfs.to_unsafe,
          surfs.size.to_u32,
          Pointer(Void).null,
          0_u32,
        )
        raise Error.new("vaCreateSurfaces failed (#{rc})") unless rc == VAAPI::VA_STATUS_SUCCESS
        @surfaces = surfs.to_a

        ctx_id = VAAPI::VA_INVALID_ID
        rc = @syms.va_create_context.call(
          @display,
          @config_id,
          @aligned_width,
          @aligned_height,
          VAAPI::VA_PROGRESSIVE,
          @surfaces.to_unsafe,
          @surfaces.size,
          pointerof(ctx_id),
        )
        raise Error.new("vaCreateContext failed (#{rc})") unless rc == VAAPI::VA_STATUS_SUCCESS
        @context_id = ctx_id

        coded_size = Math.max(512 * 1024, @aligned_width * @aligned_height * 2).to_u32
        cb_id = VAAPI::VA_INVALID_ID
        rc = @syms.va_create_buffer.call(
          @display,
          @context_id,
          VAAPI::VA_ENC_CODED_BUFFER_TYPE,
          coded_size,
          1_u32,
          Pointer(Void).null,
          pointerof(cb_id),
        )
        raise Error.new("vaCreateBuffer(VAEncCodedBufferType) failed (#{rc})") unless rc == VAAPI::VA_STATUS_SUCCESS
        @coded_buf = cb_id

        fmt = if @bit_depth == 10
                @p010_format || raise Error.new("VA-API driver does not support P010 image upload")
              else
                @nv12_format || raise Error.new("VA-API driver does not support NV12 image upload")
              end
        img = VAAPI::VAImage.new
        rc = @syms.va_create_image.call(@display, pointerof(fmt), @aligned_width, @aligned_height, pointerof(img))
        fmt_name = @bit_depth == 10 ? "P010" : "NV12"
        raise Error.new("vaCreateImage(#{fmt_name}, #{@aligned_width}x#{@aligned_height}) failed (#{rc})") unless rc == VAAPI::VA_STATUS_SUCCESS
        @upload_image = img
        @has_upload_image = true
      end

      private def query_image_formats! : Nil
        max_fmts = @syms.va_max_num_image_formats.call(@display)
        return if max_fmts <= 0
        fmts = Slice.new(max_fmts) { VAAPI::VAImageFormat.new }
        num_fmts = 0_i32
        return unless @syms.va_query_image_formats.call(@display, fmts.to_unsafe, pointerof(num_fmts)) == VAAPI::VA_STATUS_SUCCESS
        num_fmts.times do |i|
          case fmts[i].fourcc
          when VAAPI::VA_FOURCC_NV12
            @nv12_format = fmts[i]
          when VAAPI::VA_FOURCC_P010
            @p010_format = fmts[i]
          end
        end
      end

      private def upload_frame_to_surface!(frame : Kino::Video::Frame, surface_id : UInt32) : Nil
        y_tight = Bytes.new(@width * @height)
        uv_w = (@width + 1) // 2
        uv_h = (@height + 1) // 2
        uv_row_bytes = uv_w * 2
        uv_tight = Bytes.new(uv_row_bytes * uv_h)
        frame.to_nv12(y_tight, uv_tight)

        ptr = Pointer(Void).null
        rc = @syms.va_map_buffer.call(@display, @upload_image.buf, pointerof(ptr))
        raise Error.new("vaMapBuffer(upload) failed (#{rc})") unless rc == VAAPI::VA_STATUS_SUCCESS

        begin
          base = ptr.as(UInt8*)
          y_pitch = @upload_image.pitches[0].to_i32
          y_off = @upload_image.offsets[0].to_i32
          uv_pitch = @upload_image.pitches[1].to_i32
          uv_off = @upload_image.offsets[1].to_i32
          aligned_uv_h = @aligned_height // 2

          if @bit_depth == 10
            y_src = y_tight.to_unsafe
            @height.times do |row|
              dst = (base + y_off + row * y_pitch).as(UInt16*)
              src = y_src + row * @width
              @width.times { |c| dst[c] = src[c].to_u16 << 8 }
              if @aligned_width > @width
                edge = src[@width - 1].to_u16 << 8
                (@width...@aligned_width).each { |c| dst[c] = edge }
              end
            end
            if @aligned_height > @height
              last_row = base + y_off + (@height - 1) * y_pitch
              row_bytes = @aligned_width * 2
              (@height...@aligned_height).each do |row|
                Slice.new(base + y_off + row * y_pitch, row_bytes).copy_from(last_row, row_bytes)
              end
            end

            uv_src = uv_tight.to_unsafe
            uv_h.times do |row|
              dst = (base + uv_off + row * uv_pitch).as(UInt16*)
              src = uv_src + row * uv_row_bytes
              uv_row_bytes.times { |c| dst[c] = src[c].to_u16 << 8 }
              if @aligned_width > uv_row_bytes
                eu = src[uv_row_bytes - 2].to_u16 << 8
                ev = src[uv_row_bytes - 1].to_u16 << 8
                c = uv_row_bytes
                while c + 1 < @aligned_width
                  dst[c] = eu
                  dst[c + 1] = ev
                  c += 2
                end
              end
            end
            if aligned_uv_h > uv_h
              last_uv = base + uv_off + (uv_h - 1) * uv_pitch
              row_bytes = @aligned_width * 2
              (uv_h...aligned_uv_h).each do |row|
                Slice.new(base + uv_off + row * uv_pitch, row_bytes).copy_from(last_uv, row_bytes)
              end
            end
          else
            @height.times do |row|
              dst = base + y_off + row * y_pitch
              Slice.new(dst, @width).copy_from(y_tight[row * @width, @width])
              if @aligned_width > @width
                edge = y_tight[row * @width + @width - 1]
                (@width...@aligned_width).each { |c| dst[c] = edge }
              end
            end
            if @aligned_height > @height
              last_row = base + y_off + (@height - 1) * y_pitch
              (@height...@aligned_height).each do |row|
                Slice.new(base + y_off + row * y_pitch, @aligned_width).copy_from(last_row, @aligned_width)
              end
            end

            uv_h.times do |row|
              dst = base + uv_off + row * uv_pitch
              Slice.new(dst, uv_row_bytes).copy_from(uv_tight[row * uv_row_bytes, uv_row_bytes])
              if @aligned_width > uv_row_bytes
                eu = uv_tight[row * uv_row_bytes + uv_row_bytes - 2]
                ev = uv_tight[row * uv_row_bytes + uv_row_bytes - 1]
                c = uv_row_bytes
                while c + 1 < @aligned_width
                  dst[c] = eu
                  dst[c + 1] = ev
                  c += 2
                end
              end
            end
            if aligned_uv_h > uv_h
              last_uv = base + uv_off + (uv_h - 1) * uv_pitch
              (uv_h...aligned_uv_h).each do |row|
                Slice.new(base + uv_off + row * uv_pitch, @aligned_width).copy_from(last_uv, @aligned_width)
              end
            end
          end
        ensure
          @syms.va_unmap_buffer.call(@display, @upload_image.buf)
        end

        rc = @syms.va_put_image.call(
          @display,
          surface_id,
          @upload_image.image_id,
          0, 0, @aligned_width.to_u32, @aligned_height.to_u32,
          0, 0, @aligned_width.to_u32, @aligned_height.to_u32,
        )
        raise Error.new("vaPutImage failed (#{rc})") unless rc == VAAPI::VA_STATUS_SUCCESS
      end

      private def create_enc_buf!(buf_type : Int32, size : UInt32, data : Void*) : UInt32
        buf_id = VAAPI::VA_INVALID_ID
        rc = @syms.va_create_buffer.call(@display, @context_id, buf_type, size, 1_u32, data, pointerof(buf_id))
        raise Error.new("vaCreateBuffer(enc type=#{buf_type}, size=#{size}) failed (#{rc})") unless rc == VAAPI::VA_STATUS_SUCCESS
        buf_id
      end

      private def add_packed_header!(buf_ids : Array(UInt32), header_type : UInt32, bytes : Bytes, *, has_emulation_bytes : UInt8 = 1_u8, bit_length : UInt32? = nil) : Nil
        p = VAAPI::LibEnc::VAEncPackedHeaderParameterBuffer.new
        p.type = header_type
        p.bit_length = bit_length || (bytes.size * 8).to_u32
        p.has_emulation_bytes = has_emulation_bytes
        buf_ids << create_enc_buf!(VAAPI::VA_ENC_PACKED_HEADER_PARAM_BUFFER_TYPE, sizeof(VAAPI::LibEnc::VAEncPackedHeaderParameterBuffer).to_u32, pointerof(p).as(Void*))
        buf_ids << create_enc_buf!(VAAPI::VA_ENC_PACKED_HEADER_DATA_BUFFER_TYPE, bytes.size.to_u32, bytes.to_unsafe.as(Void*))
      end

      private def add_rc_misc_buffers!(buf_ids : Array(UInt32)) : Nil
        fr = VAAPI::LibEnc::VAEncMiscFrameRateBuf.new
        fr.type = VAAPI::VA_ENC_MISC_PARAM_TYPE_FRAME_RATE
        fr.fr.framerate = (1_u32 << 16) | (@fps.to_u32 & 0xFFFF_u32)
        buf_ids << create_enc_buf!(VAAPI::VA_ENC_MISC_PARAMETER_BUFFER_TYPE, sizeof(VAAPI::LibEnc::VAEncMiscFrameRateBuf).to_u32, pointerof(fr).as(Void*))

        if @rc_mode == VAAPI::VA_RC_CBR || @rc_mode == VAAPI::VA_RC_VBR
          is_qindex = @norm_codec == "vp09" || @norm_codec == "av01"
          rc_buf = VAAPI::LibEnc::VAEncMiscRateControlBuf.new
          rc_buf.type = VAAPI::VA_ENC_MISC_PARAM_TYPE_RATE_CONTROL
          rc_buf.rc.bits_per_second = @bitrate.to_u32
          rc_buf.rc.target_percentage = @rc_mode == VAAPI::VA_RC_CBR ? 100_u32 : 85_u32
          rc_buf.rc.window_size = 1000_u32
          rc_buf.rc.initial_qp = is_qindex ? 60_u32 : 20_u32
          rc_buf.rc.min_qp = is_qindex ? 12_u32 : 8_u32
          rc_buf.rc.max_qp = is_qindex ? 220_u32 : 48_u32
          buf_ids << create_enc_buf!(VAAPI::VA_ENC_MISC_PARAMETER_BUFFER_TYPE, sizeof(VAAPI::LibEnc::VAEncMiscRateControlBuf).to_u32, pointerof(rc_buf).as(Void*))

          hrd = VAAPI::LibEnc::VAEncMiscHRDBuf.new
          hrd.type = VAAPI::VA_ENC_MISC_PARAM_TYPE_HRD
          hrd.hrd.buffer_size = (@bitrate * 2).to_u32
          hrd.hrd.initial_buffer_fullness = @bitrate.to_u32
          buf_ids << create_enc_buf!(VAAPI::VA_ENC_MISC_PARAMETER_BUFFER_TYPE, sizeof(VAAPI::LibEnc::VAEncMiscHRDBuf).to_u32, pointerof(hrd).as(Void*))
        end
      end

      private def submit_enc_picture!(input_surface : UInt32, buf_ids : Array(UInt32)) : Nil
        rc = @syms.va_begin_picture.call(@display, @context_id, input_surface)
        raise Error.new("vaBeginPicture(enc) failed (#{rc})") unless rc == VAAPI::VA_STATUS_SUCCESS

        rc = @syms.va_render_picture.call(@display, @context_id, buf_ids.to_unsafe, buf_ids.size)
        unless rc == VAAPI::VA_STATUS_SUCCESS
          @syms.va_end_picture.call(@display, @context_id)
          raise Error.new("vaRenderPicture(enc) failed (#{rc})")
        end

        rc = @syms.va_end_picture.call(@display, @context_id)
        raise Error.new("vaEndPicture(enc) failed (#{rc})") unless rc == VAAPI::VA_STATUS_SUCCESS

        rc = @syms.va_sync_surface.call(@display, input_surface)
        raise Error.new("vaSyncSurface(enc) failed (#{rc})") unless rc == VAAPI::VA_STATUS_SUCCESS
      end

      private def read_coded_buffer : Bytes
        ptr = Pointer(Void).null
        rc = @syms.va_map_buffer.call(@display, @coded_buf, pointerof(ptr))
        raise Error.new("vaMapBuffer(coded_buf) failed (#{rc})") unless rc == VAAPI::VA_STATUS_SUCCESS

        begin
          io = IO::Memory.new
          seg = ptr.as(VAAPI::LibEnc::VACodedBufferSegment*)
          while !seg.null?
            s = seg.value
            if s.size > 0 && !s.buf.null?
              io.write(Slice.new(s.buf, s.size.to_i32))
            end
            seg = s.next
          end
          io.to_slice
        ensure
          @syms.va_unmap_buffer.call(@display, @coded_buf)
        end
      end

      private def encode_h264_frame(frame : Kino::Video::Frame) : Array(EncodedSample)
        enc = @h264_enc || raise Error.new("H.264 encoder state not initialized")
        input_surface = @surfaces[0]
        recon_surfaces = [@surfaces[1], @surfaces[2]]

        upload_frame_to_surface!(frame, input_surface)

        is_idr, seq, pic, slice = enc.next_frame_params(recon_surfaces, @coded_buf)

        buf_ids = Array(UInt32).new(12)
        begin
          if is_idr
            buf_ids << create_enc_buf!(VAAPI::VA_ENC_SEQUENCE_PARAMETER_BUFFER_TYPE, sizeof(VAAPI::LibEnc::VAEncSequenceParameterBufferH264).to_u32, pointerof(seq).as(Void*))
            add_rc_misc_buffers!(buf_ids)
            if (@packed_headers & VAAPI::VA_ENC_PACKED_HEADER_SEQ) != 0_u32
              add_packed_header!(buf_ids, VAAPI::VA_ENC_PACKED_HEADER_SEQ, enc.sps_annex_b)
            end
            if (@packed_headers & VAAPI::VA_ENC_PACKED_HEADER_PIC) != 0_u32
              add_packed_header!(buf_ids, VAAPI::VA_ENC_PACKED_HEADER_PIC, enc.pps_annex_b)
            end
          end

          buf_ids << create_enc_buf!(VAAPI::VA_ENC_PICTURE_PARAMETER_BUFFER_TYPE, sizeof(VAAPI::LibEnc::VAEncPictureParameterBufferH264).to_u32, pointerof(pic).as(Void*))
          buf_ids << create_enc_buf!(VAAPI::VA_ENC_SLICE_PARAMETER_BUFFER_TYPE, sizeof(VAAPI::LibEnc::VAEncSliceParameterBufferH264).to_u32, pointerof(slice).as(Void*))

          submit_enc_picture!(input_surface, buf_ids)
        ensure
          buf_ids.reverse_each { |bid| @syms.va_destroy_buffer.call(@display, bid) }
        end

        raw_annex_b = read_coded_buffer
        return [] of EncodedSample if raw_annex_b.empty?

        nals = AnnexB.split_nals(raw_annex_b)
        return [] of EncodedSample if nals.empty?

        # Filter out SPS/PPS from AVCC sample payload if already captured in @avcc_config
        # (matching VideoToolbox AVCC sample format where samples carry VCL NALs).
        sps_seen : Bytes? = nil
        pps_seen : Bytes? = nil
        vcl_nals = [] of Bytes
        nals.each do |nal|
          next if nal.empty?
          nt = nal[0] & 0x1F_u8
          case nt
          when 7_u8 then sps_seen = nal
          when 8_u8 then pps_seen = nal
          when 1_u8, 5_u8
            vcl_nals << nal
          end
        end
        if (s = sps_seen) && (p = pps_seen)
          @avcc_config = AnnexB.build_avcc(s, p)
        end
        return [] of EncodedSample if vcl_nals.empty?

        [EncodedSample.new(AnnexB.pack_avcc(vcl_nals), is_idr)]
      end

      private def encode_hevc_frame(frame : Kino::Video::Frame) : Array(EncodedSample)
        enc = @hevc_enc || raise Error.new("HEVC encoder state not initialized")
        input_surface = @surfaces[0]
        recon_surfaces = [@surfaces[1], @surfaces[2]]

        upload_frame_to_surface!(frame, input_surface)

        is_idr, seq, pic, slice, slice_hdr = enc.next_frame_params(recon_surfaces, @coded_buf)

        buf_ids = Array(UInt32).new(14)
        begin
          if is_idr
            buf_ids << create_enc_buf!(VAAPI::VA_ENC_SEQUENCE_PARAMETER_BUFFER_TYPE, sizeof(VAAPI::LibEncHEVC::VAEncSequenceParameterBufferHEVC).to_u32, pointerof(seq).as(Void*))
            add_rc_misc_buffers!(buf_ids)
            if (@packed_headers & VAAPI::VA_ENC_PACKED_HEADER_SEQ) != 0_u32
              add_packed_header!(buf_ids, VAAPI::VA_ENC_PACKED_HEADER_TYPE_SEQ, enc.vps_sps_pps_annex_b)
            end
          end

          buf_ids << create_enc_buf!(VAAPI::VA_ENC_PICTURE_PARAMETER_BUFFER_TYPE, sizeof(VAAPI::LibEncHEVC::VAEncPictureParameterBufferHEVC).to_u32, pointerof(pic).as(Void*))
          if (@packed_headers & VAAPI::VA_ENC_PACKED_HEADER_SLICE) != 0_u32
            add_packed_header!(buf_ids, VAAPI::VA_ENC_PACKED_HEADER_TYPE_SLICE, slice_hdr)
          end
          buf_ids << create_enc_buf!(VAAPI::VA_ENC_SLICE_PARAMETER_BUFFER_TYPE, sizeof(VAAPI::LibEncHEVC::VAEncSliceParameterBufferHEVC).to_u32, pointerof(slice).as(Void*))

          submit_enc_picture!(input_surface, buf_ids)
        ensure
          buf_ids.reverse_each { |bid| @syms.va_destroy_buffer.call(@display, bid) }
        end

        raw_annex_b = read_coded_buffer
        return [] of EncodedSample if raw_annex_b.empty?

        nals = AnnexB.split_nals(raw_annex_b)
        return [] of EncodedSample if nals.empty?

        vcl_nals = [] of Bytes
        nals.each do |nal|
          next if nal.size < 2
          nt = ((nal[0] >> 1) & 0x3F_u8).to_i32
          vcl_nals << nal if nt <= 21
        end
        return [] of EncodedSample if vcl_nals.empty?

        [EncodedSample.new(AnnexB.pack_avcc(vcl_nals), is_idr)]
      end

      private def encode_vp9_frame(frame : Kino::Video::Frame) : Array(EncodedSample)
        enc = @vp9_enc || raise Error.new("VP9 encoder state not initialized")
        input_surface = @surfaces[0]
        recon_surfaces = [@surfaces[1], @surfaces[2]]

        upload_frame_to_surface!(frame, input_surface)

        is_kf, seq, pic = enc.next_frame_params(recon_surfaces, @coded_buf)

        buf_ids = Array(UInt32).new(8)
        begin
          if is_kf
            buf_ids << create_enc_buf!(VAAPI::VA_ENC_SEQUENCE_PARAMETER_BUFFER_TYPE, sizeof(VAAPI::LibEncVP9::VAEncSequenceParameterBufferVP9).to_u32, pointerof(seq).as(Void*))
            add_rc_misc_buffers!(buf_ids)
          end

          buf_ids << create_enc_buf!(VAAPI::VA_ENC_PICTURE_PARAMETER_BUFFER_TYPE, sizeof(VAAPI::LibEncVP9::VAEncPictureParameterBufferVP9).to_u32, pointerof(pic).as(Void*))

          submit_enc_picture!(input_surface, buf_ids)
        ensure
          buf_ids.reverse_each { |bid| @syms.va_destroy_buffer.call(@display, bid) }
        end

        raw_vp9 = read_coded_buffer
        return [] of EncodedSample if raw_vp9.empty?

        [EncodedSample.new(raw_vp9, is_kf)]
      end

      private def encode_av1_frame(frame : Kino::Video::Frame) : Array(EncodedSample)
        enc = @av1_enc || raise Error.new("AV1 encoder state not initialized")
        input_surface = @surfaces[0]
        recon_surfaces = [@surfaces[1], @surfaces[2]]

        upload_frame_to_surface!(frame, input_surface)

        is_kf, seq, pic, tg, fh_obu, fh_bit_len = enc.next_frame_params(recon_surfaces, @coded_buf)

        buf_ids = Array(UInt32).new(14)
        begin
          if is_kf
            buf_ids << create_enc_buf!(VAAPI::VA_ENC_SEQUENCE_PARAMETER_BUFFER_TYPE, sizeof(VAAPI::LibEncAV1::VAEncSequenceParameterBufferAV1).to_u32, pointerof(seq).as(Void*))
            add_rc_misc_buffers!(buf_ids)
            if (@packed_headers & VAAPI::VA_ENC_PACKED_HEADER_SEQ) != 0_u32
              add_packed_header!(buf_ids, VAAPI::VA_ENC_PACKED_HEADER_TYPE_SEQ, enc.seq_header_obu, has_emulation_bytes: 0_u8)
            end
          end

          buf_ids << create_enc_buf!(VAAPI::VA_ENC_PICTURE_PARAMETER_BUFFER_TYPE, sizeof(VAAPI::LibEncAV1::VAEncPictureParameterBufferAV1).to_u32, pointerof(pic).as(Void*))
          if (@packed_headers & VAAPI::VA_ENC_PACKED_HEADER_PIC) != 0_u32
            add_packed_header!(buf_ids, VAAPI::VA_ENC_PACKED_HEADER_TYPE_PIC, fh_obu, has_emulation_bytes: 0_u8, bit_length: fh_bit_len)
          end
          buf_ids << create_enc_buf!(VAAPI::VA_ENC_SLICE_PARAMETER_BUFFER_TYPE, sizeof(VAAPI::LibEncAV1::VAEncTileGroupBufferAV1).to_u32, pointerof(tg).as(Void*))

          submit_enc_picture!(input_surface, buf_ids)
        ensure
          buf_ids.reverse_each { |bid| @syms.va_destroy_buffer.call(@display, bid) }
        end

        raw_av1 = read_coded_buffer
        return [] of EncodedSample if raw_av1.empty?

        [EncodedSample.new(raw_av1, is_kf)]
      end
    end
  end
{% end %}
