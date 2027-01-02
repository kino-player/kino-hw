{% if flag?(:win32) %}
  module Kino::HW
    # Runtime-loaded Windows Media Foundation backend using dynamic
    # `LoadLibraryA("mfplat.dll")` / `GetProcAddress` probing and direct COM
    # vtable calls (`IMFTransform`, `IMFMediaType`, `IMFSample`, `IMFMediaBuffer`)
    # so building on Windows never requires linking against `mfplat.lib`.
    module MediaFoundation
      @[Link("kernel32")]
      lib LibKernel32
        struct GUID
          data1 : UInt32
          data2 : UInt16
          data3 : UInt16
          data4 : StaticArray(UInt8, 8)
        end

        struct MFTRegisterTypeInfo
          guid_major_type : GUID
          guid_subtype : GUID
        end

        struct MFTOutputStreamInfo
          dw_flags : UInt32
          cb_size : UInt32
          cb_alignment : UInt32
        end

        struct MFTOutputDataBuffer
          dw_stream_id : UInt32
          p_sample : Void*
          dw_status : UInt32
          p_events : Void*
        end

        fun load_library_a = LoadLibraryA(lp_lib_file_name : LibC::Char*) : Void*
        fun get_proc_address = GetProcAddress(h_module : Void*, lp_proc_name : LibC::Char*) : Void*
        fun free_library = FreeLibrary(h_lib_module : Void*) : Int32
      end

      alias GUID = LibKernel32::GUID
      alias MFTRegisterTypeInfo = LibKernel32::MFTRegisterTypeInfo
      alias MFTOutputStreamInfo = LibKernel32::MFTOutputStreamInfo
      alias MFTOutputDataBuffer = LibKernel32::MFTOutputDataBuffer

      MF_VERSION                  = 0x00020070_u32
      MFSTARTUP_LITE              = 0x00000001_u32
      MFT_ENUM_FLAG_SYNCMFT       = 0x00000001_u32
      MFT_ENUM_FLAG_LOCALMFT      = 0x00000010_u32
      MFT_ENUM_FLAG_SORTANDFILTER = 0x00000040_u32
      MFT_SYNC_FLAGS              = MFT_ENUM_FLAG_SYNCMFT | MFT_ENUM_FLAG_LOCALMFT | MFT_ENUM_FLAG_SORTANDFILTER

      MFT_OUTPUT_STREAM_PROVIDES_SAMPLES    = 0x00000100_u32
      MFT_OUTPUT_STREAM_CAN_PROVIDE_SAMPLES = 0x00000200_u32
      MFT_MESSAGE_COMMAND_FLUSH             = 0x00000000_u32
      MFT_MESSAGE_COMMAND_DRAIN             = 0x00000001_u32
      MFT_MESSAGE_NOTIFY_BEGIN_STREAMING    = 0x10000000_u32
      MFT_MESSAGE_NOTIFY_END_STREAMING      = 0x10000001_u32
      MFT_MESSAGE_NOTIFY_END_OF_STREAM      = 0x10000002_u32
      MFT_MESSAGE_NOTIFY_START_OF_STREAM    = 0x10000003_u32
      MF_VIDEO_INTERLACE_PROGRESSIVE        =          2_u32
      AV_ENC_H264_PROFILE_BASE              =         66_u32

      MF_E_TRANSFORM_STREAM_CHANGE   = -1072861855_i32 # 0xC00D6D61
      MF_E_TRANSFORM_NEED_MORE_INPUT = -1072861838_i32 # 0xC00D6D72

      # Interface & attribute GUIDs
      IID_IMF_TRANSFORM = GUID.new(
        data1: 0xbf94c121_u32, data2: 0x5b05_u16, data3: 0x4e6f_u16,
        data4: StaticArray[0x80_u8, 0x00_u8, 0xba_u8, 0x59_u8, 0x89_u8, 0x61_u8, 0x41_u8, 0x4d_u8],
      )
      MF_MT_MAJOR_TYPE = GUID.new(
        data1: 0x48eba18e_u32, data2: 0xf8c9_u16, data3: 0x4687_u16,
        data4: StaticArray[0xbf_u8, 0x11_u8, 0x0a_u8, 0x74_u8, 0xc9_u8, 0xf9_u8, 0x6a_u8, 0x8f_u8],
      )
      MF_MT_SUBTYPE = GUID.new(
        data1: 0xf7e34c9a_u32, data2: 0x42e8_u16, data3: 0x4714_u16,
        data4: StaticArray[0xb7_u8, 0x4b_u8, 0xcb_u8, 0x29_u8, 0xd7_u8, 0x2c_u8, 0x35_u8, 0xe5_u8],
      )
      MF_MT_FRAME_SIZE = GUID.new(
        data1: 0x1652c33d_u32, data2: 0xd6b2_u16, data3: 0x4012_u16,
        data4: StaticArray[0xb8_u8, 0x34_u8, 0x72_u8, 0x03_u8, 0x08_u8, 0x49_u8, 0xa3_u8, 0x7d_u8],
      )
      MF_MT_FRAME_RATE = GUID.new(
        data1: 0xc459a2e8_u32, data2: 0x3d2c_u16, data3: 0x4e44_u16,
        data4: StaticArray[0xb1_u8, 0x32_u8, 0xfe_u8, 0xe5_u8, 0x15_u8, 0x6c_u8, 0x7b_u8, 0xb0_u8],
      )
      MF_MT_INTERLACE_MODE = GUID.new(
        data1: 0xe2724bb8_u32, data2: 0xe676_u16, data3: 0x4806_u16,
        data4: StaticArray[0xb4_u8, 0xb2_u8, 0xa8_u8, 0xd6_u8, 0xef_u8, 0xb4_u8, 0x4c_u8, 0xcd_u8],
      )
      MF_MT_AVG_BITRATE = GUID.new(
        data1: 0x20332624_u32, data2: 0xfb0d_u16, data3: 0x4d9e_u16,
        data4: StaticArray[0xbd_u8, 0x0d_u8, 0xcb_u8, 0xf6_u8, 0x78_u8, 0x6c_u8, 0x10_u8, 0x2e_u8],
      )
      MF_MT_MPEG2_PROFILE = GUID.new(
        data1: 0xad76a80b_u32, data2: 0x2d5c_u16, data3: 0x4e0b_u16,
        data4: StaticArray[0xb3_u8, 0x75_u8, 0x64_u8, 0xe5_u8, 0x20_u8, 0x13_u8, 0x70_u8, 0x36_u8],
      )
      MF_MT_DEFAULT_STRIDE = GUID.new(
        data1: 0x644b4e48_u32, data2: 0x1e02_u16, data3: 0x4516_u16,
        data4: StaticArray[0xb0_u8, 0xeb_u8, 0xc0_u8, 0x1c_u8, 0xa9_u8, 0xd4_u8, 0x9a_u8, 0xc6_u8],
      )
      MF_MT_MPEG_SEQUENCE_HEADER = GUID.new(
        data1: 0x3c036de7_u32, data2: 0x3ad0_u16, data3: 0x4c9e_u16,
        data4: StaticArray[0x92_u8, 0x16_u8, 0xee_u8, 0x6d_u8, 0x6a_u8, 0xc2_u8, 0x1c_u8, 0xb3_u8],
      )
      MF_LOW_LATENCY = GUID.new(
        data1: 0x9c27891a_u32, data2: 0xed7a_u16, data3: 0x40e1_u16,
        data4: StaticArray[0x88_u8, 0xe8_u8, 0xb2_u8, 0x27_u8, 0x27_u8, 0xa0_u8, 0x24_u8, 0xee_u8],
      )
      MF_TRANSFORM_ASYNC = GUID.new(
        data1: 0xf81a699a_u32, data2: 0x649a_u16, data3: 0x497d_u16,
        data4: StaticArray[0x8c_u8, 0x73_u8, 0x29_u8, 0xf8_u8, 0xfe_u8, 0xd6_u8, 0xad_u8, 0x7a_u8],
      )

      # Media Foundation category & format GUIDs
      MF_MEDIA_TYPE_VIDEO = GUID.new(
        data1: 0x73646976_u32, data2: 0x0000_u16, data3: 0x0010_u16,
        data4: StaticArray[0x80_u8, 0x00_u8, 0x00_u8, 0xAA_u8, 0x00_u8, 0x38_u8, 0x9B_u8, 0x71_u8],
      )
      MFT_CATEGORY_VIDEO_DECODER = GUID.new(
        data1: 0xd6c02d4b_u32, data2: 0x6833_u16, data3: 0x45b4_u16,
        data4: StaticArray[0x97_u8, 0x1a_u8, 0x05_u8, 0xa4_u8, 0xb0_u8, 0x4b_u8, 0xab_u8, 0x91_u8],
      )
      MFT_CATEGORY_VIDEO_ENCODER = GUID.new(
        data1: 0xf79eac7d_u32, data2: 0xe545_u16, data3: 0x4387_u16,
        data4: StaticArray[0xbd_u8, 0xee_u8, 0xd6_u8, 0x47_u8, 0xd7_u8, 0xbd_u8, 0xe4_u8, 0x2a_u8],
      )

      # MFVideoFormat_* FourCC-based GUIDs: {FourCC, 0x0000, 0x0010, 80-00-00-AA-00-38-9B-71}
      MF_VIDEO_FORMAT_NV12 = GUID.new(
        data1: 0x3231564E_u32, data2: 0x0000_u16, data3: 0x0010_u16, # 'NV12'
        data4: StaticArray[0x80_u8, 0x00_u8, 0x00_u8, 0xAA_u8, 0x00_u8, 0x38_u8, 0x9B_u8, 0x71_u8],
      )
      MF_VIDEO_FORMAT_H264 = GUID.new(
        data1: 0x34363248_u32, data2: 0x0000_u16, data3: 0x0010_u16, # 'H264'
        data4: StaticArray[0x80_u8, 0x00_u8, 0x00_u8, 0xAA_u8, 0x00_u8, 0x38_u8, 0x9B_u8, 0x71_u8],
      )
      MF_VIDEO_FORMAT_HEVC = GUID.new(
        data1: 0x43564548_u32, data2: 0x0000_u16, data3: 0x0010_u16, # 'HEVC'
        data4: StaticArray[0x80_u8, 0x00_u8, 0x00_u8, 0xAA_u8, 0x00_u8, 0x38_u8, 0x9B_u8, 0x71_u8],
      )
      MF_VIDEO_FORMAT_VP90 = GUID.new(
        data1: 0x30395056_u32, data2: 0x0000_u16, data3: 0x0010_u16, # 'VP90'
        data4: StaticArray[0x80_u8, 0x00_u8, 0x00_u8, 0xAA_u8, 0x00_u8, 0x38_u8, 0x9B_u8, 0x71_u8],
      )
      MF_VIDEO_FORMAT_AV1 = GUID.new(
        data1: 0x31305641_u32, data2: 0x0000_u16, data3: 0x0010_u16, # 'AV01'
        data4: StaticArray[0x80_u8, 0x00_u8, 0x00_u8, 0xAA_u8, 0x00_u8, 0x38_u8, 0x9B_u8, 0x71_u8],
      )

      # Flat DLL exports
      alias MFStartupFn = (UInt32, UInt32) -> Int32
      alias MFShutdownFn = -> Int32
      alias MFTEnumExFn = (GUID, UInt32, MFTRegisterTypeInfo*, MFTRegisterTypeInfo*, Void***, UInt32*) -> Int32
      alias MFCreateMediaTypeFn = (Void**) -> Int32
      alias MFCreateSampleFn = (Void**) -> Int32
      alias MFCreateMemoryBufferFn = (UInt32, Void**) -> Int32
      alias CoTaskMemFreeFn = (Void*) -> Void

      # COM vtable method signatures
      alias COMReleaseFn = (Void*) -> UInt32
      alias AttrGetUINT32Fn = (Void*, GUID*, UInt32*) -> Int32
      alias AttrGetUINT64Fn = (Void*, GUID*, UInt64*) -> Int32
      alias AttrGetGUIDFn = (Void*, GUID*, GUID*) -> Int32
      alias AttrSetUINT32Fn = (Void*, GUID*, UInt32) -> Int32
      alias AttrSetUINT64Fn = (Void*, GUID*, UInt64) -> Int32
      alias AttrSetGUIDFn = (Void*, GUID*, GUID*) -> Int32
      alias AttrSetBlobFn = (Void*, GUID*, UInt8*, UInt32) -> Int32
      alias ActivateObjectFn = (Void*, GUID*, Void**) -> Int32
      alias ShutdownObjectFn = (Void*) -> Int32
      alias BufferLockFn = (Void*, UInt8**, UInt32*, UInt32*) -> Int32
      alias BufferUnlockFn = (Void*) -> Int32
      alias BufferSetCurrentLengthFn = (Void*, UInt32) -> Int32
      alias SampleSetTimeFn = (Void*, Int64) -> Int32
      alias SampleSetDurationFn = (Void*, Int64) -> Int32
      alias SampleConvertContiguousFn = (Void*, Void**) -> Int32
      alias SampleAddBufferFn = (Void*, Void*) -> Int32
      alias MFTGetOutputStreamInfoFn = (Void*, UInt32, MFTOutputStreamInfo*) -> Int32
      alias MFTGetAttributesFn = (Void*, Void**) -> Int32
      alias MFTGetOutputAvailableTypeFn = (Void*, UInt32, UInt32, Void**) -> Int32
      alias MFTSetTypeFn = (Void*, UInt32, Void*, UInt32) -> Int32
      alias MFTProcessMessageFn = (Void*, UInt32, LibC::SizeT) -> Int32
      alias MFTProcessInputFn = (Void*, UInt32, Void*, UInt32) -> Int32
      alias MFTProcessOutputFn = (Void*, UInt32, UInt32, MFTOutputDataBuffer*, UInt32*) -> Int32

      struct Symbols
        getter mf_startup : MFStartupFn
        getter mf_shutdown : MFShutdownFn
        getter mft_enum_ex : MFTEnumExFn
        getter mf_create_media_type : MFCreateMediaTypeFn
        getter mf_create_sample : MFCreateSampleFn
        getter mf_create_memory_buffer : MFCreateMemoryBufferFn
        getter co_task_mem_free : CoTaskMemFreeFn?

        def initialize(
          @mf_startup,
          @mf_shutdown,
          @mft_enum_ex,
          @mf_create_media_type,
          @mf_create_sample,
          @mf_create_memory_buffer,
          @co_task_mem_free,
        )
        end
      end

      struct ProbeResult
        getter? available : Bool
        getter decode_codecs : Set(String)
        getter encode_codecs : Set(String)
        getter symbols : Symbols?

        def initialize(
          @available : Bool,
          @decode_codecs : Set(String) = Set(String).new,
          @encode_codecs : Set(String) = Set(String).new,
          @symbols : Symbols? = nil,
        )
        end
      end

      @@probe_result : ProbeResult? = nil
      @@mfplat_handle : Void* = Pointer(Void).null
      @@ole32_handle : Void* = Pointer(Void).null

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
        end
      end

      def self.subtype_for(codec : String) : GUID?
        case normalize_codec(codec)
        when "avc1" then MF_VIDEO_FORMAT_H264
        when "hvc1" then MF_VIDEO_FORMAT_HEVC
        when "vp09" then MF_VIDEO_FORMAT_VP90
        when "av01" then MF_VIDEO_FORMAT_AV1
        end
      end

      def self.guids_equal?(a : GUID, b : GUID) : Bool
        a.data1 == b.data1 && a.data2 == b.data2 && a.data3 == b.data3 && a.data4 == b.data4
      end

      def self.pack_u64(high : Int32, low : Int32) : UInt64
        (high.to_u64 << 32) | (low.to_u64 & 0xFFFF_FFFF_u64)
      end

      def self.com_release(obj : Void*) : Nil
        return if obj.null?
        vtable = obj.as(Void***).value
        COMReleaseFn.new(vtable[2], Pointer(Void).null).call(obj)
      end

      def self.attr_get_u32(obj : Void*, key : GUID) : UInt32?
        k = key
        val = 0_u32
        vtable = obj.as(Void***).value
        hr = AttrGetUINT32Fn.new(vtable[7], Pointer(Void).null).call(obj, pointerof(k), pointerof(val))
        hr >= 0 ? val : nil
      end

      def self.attr_get_u64(obj : Void*, key : GUID) : UInt64?
        k = key
        val = 0_u64
        vtable = obj.as(Void***).value
        hr = AttrGetUINT64Fn.new(vtable[8], Pointer(Void).null).call(obj, pointerof(k), pointerof(val))
        hr >= 0 ? val : nil
      end

      def self.attr_get_guid(obj : Void*, key : GUID) : GUID?
        k = key
        val = GUID.new
        vtable = obj.as(Void***).value
        hr = AttrGetGUIDFn.new(vtable[10], Pointer(Void).null).call(obj, pointerof(k), pointerof(val))
        hr >= 0 ? val : nil
      end

      def self.attr_set_u32(obj : Void*, key : GUID, val : UInt32) : Int32
        k = key
        vtable = obj.as(Void***).value
        AttrSetUINT32Fn.new(vtable[21], Pointer(Void).null).call(obj, pointerof(k), val)
      end

      def self.attr_set_u64(obj : Void*, key : GUID, val : UInt64) : Int32
        k = key
        vtable = obj.as(Void***).value
        AttrSetUINT64Fn.new(vtable[22], Pointer(Void).null).call(obj, pointerof(k), val)
      end

      def self.attr_set_guid(obj : Void*, key : GUID, val : GUID) : Int32
        k = key
        v = val
        vtable = obj.as(Void***).value
        AttrSetGUIDFn.new(vtable[24], Pointer(Void).null).call(obj, pointerof(k), pointerof(v))
      end

      def self.attr_set_blob(obj : Void*, key : GUID, bytes : Bytes) : Int32
        k = key
        vtable = obj.as(Void***).value
        AttrSetBlobFn.new(vtable[26], Pointer(Void).null).call(obj, pointerof(k), bytes.to_unsafe, bytes.size.to_u32)
      end

      def self.activate_mft(
        syms : Symbols,
        category : GUID,
        input_type : MFTRegisterTypeInfo*,
        output_type : MFTRegisterTypeInfo*,
      ) : {Void*, Void*}?
        activates = Pointer(Void*).null
        count = 0_u32
        hr = syms.mft_enum_ex.call(category, MFT_SYNC_FLAGS, input_type, output_type, pointerof(activates), pointerof(count))
        return if hr < 0 || activates.null? || count == 0

        chosen_activate = Pointer(Void).null
        chosen_mft = Pointer(Void).null
        iid = IID_IMF_TRANSFORM

        begin
          count.times do |i|
            act = activates[i]
            next if act.null?
            next unless chosen_mft.null?

            mft = Pointer(Void).null
            vtable = act.as(Void***).value
            act_hr = ActivateObjectFn.new(vtable[33], Pointer(Void).null).call(act, pointerof(iid), pointerof(mft))
            next if act_hr < 0 || mft.null?

            if mft_async?(mft)
              com_release(mft)
              ShutdownObjectFn.new(vtable[34], Pointer(Void).null).call(act)
              next
            end

            chosen_activate = act
            chosen_mft = mft
          end
        ensure
          count.times do |i|
            act = activates[i]
            next if act.null? || act == chosen_activate
            com_release(act)
          end
          syms.co_task_mem_free.try(&.call(activates.as(Void*)))
        end

        return if chosen_mft.null?
        {chosen_mft, chosen_activate}
      end

      def self.shutdown_activate(activate : Void*) : Nil
        return if activate.null?
        vtable = activate.as(Void***).value
        ShutdownObjectFn.new(vtable[34], Pointer(Void).null).call(activate)
        com_release(activate)
      end

      def self.mft_async?(mft : Void*) : Bool
        attrs = Pointer(Void).null
        vtable = mft.as(Void***).value
        hr = MFTGetAttributesFn.new(vtable[8], Pointer(Void).null).call(mft, pointerof(attrs))
        return false if hr < 0 || attrs.null?
        begin
          (attr_get_u32(attrs, MF_TRANSFORM_ASYNC) || 0_u32) != 0_u32
        ensure
          com_release(attrs)
        end
      end

      def self.enable_low_latency(mft : Void*) : Nil
        attrs = Pointer(Void).null
        vtable = mft.as(Void***).value
        hr = MFTGetAttributesFn.new(vtable[8], Pointer(Void).null).call(mft, pointerof(attrs))
        return if hr < 0 || attrs.null?
        begin
          attr_set_u32(attrs, MF_LOW_LATENCY, 1_u32)
        ensure
          com_release(attrs)
        end
      end

      def self.mft_process_message(mft : Void*, message : UInt32, param : LibC::SizeT = 0_u64) : Int32
        vtable = mft.as(Void***).value
        MFTProcessMessageFn.new(vtable[23], Pointer(Void).null).call(mft, message, param)
      end

      def self.mft_set_input_type(mft : Void*, media_type : Void*) : Int32
        vtable = mft.as(Void***).value
        MFTSetTypeFn.new(vtable[15], Pointer(Void).null).call(mft, 0_u32, media_type, 0_u32)
      end

      def self.mft_set_output_type(mft : Void*, media_type : Void*) : Int32
        vtable = mft.as(Void***).value
        MFTSetTypeFn.new(vtable[16], Pointer(Void).null).call(mft, 0_u32, media_type, 0_u32)
      end

      def self.mft_get_output_available_type(mft : Void*, index : UInt32) : Void*?
        mt = Pointer(Void).null
        vtable = mft.as(Void***).value
        hr = MFTGetOutputAvailableTypeFn.new(vtable[14], Pointer(Void).null).call(mft, 0_u32, index, pointerof(mt))
        (hr >= 0 && !mt.null?) ? mt : nil
      end

      def self.mft_get_output_stream_info(mft : Void*) : MFTOutputStreamInfo
        info = MFTOutputStreamInfo.new
        vtable = mft.as(Void***).value
        MFTGetOutputStreamInfoFn.new(vtable[7], Pointer(Void).null).call(mft, 0_u32, pointerof(info))
        info
      end

      def self.mft_process_input(mft : Void*, sample : Void*) : Int32
        vtable = mft.as(Void***).value
        MFTProcessInputFn.new(vtable[24], Pointer(Void).null).call(mft, 0_u32, sample, 0_u32)
      end

      def self.mft_process_output(mft : Void*, out_buf : MFTOutputDataBuffer*) : {Int32, UInt32}
        status = 0_u32
        vtable = mft.as(Void***).value
        hr = MFTProcessOutputFn.new(vtable[25], Pointer(Void).null).call(mft, 0_u32, 1_u32, out_buf, pointerof(status))
        {hr, status}
      end

      def self.create_sample_from_bytes(syms : Symbols, data : Bytes, pts_hns : Int64, dur_hns : Int64) : Void*
        sample = Pointer(Void).null
        hr = syms.mf_create_sample.call(pointerof(sample))
        raise Error.new("MFCreateSample failed (0x#{hr.to_u32!.to_s(16)})") if hr < 0 || sample.null?

        buf = Pointer(Void).null
        hr = syms.mf_create_memory_buffer.call(data.size.to_u32, pointerof(buf))
        if hr < 0 || buf.null?
          com_release(sample)
          raise Error.new("MFCreateMemoryBuffer failed (0x#{hr.to_u32!.to_s(16)})")
        end

        begin
          bv = buf.as(Void***).value
          ptr = Pointer(UInt8).null
          max_len = 0_u32
          cur_len = 0_u32
          lock_hr = BufferLockFn.new(bv[3], Pointer(Void).null).call(buf, pointerof(ptr), pointerof(max_len), pointerof(cur_len))
          raise Error.new("IMFMediaBuffer::Lock failed (0x#{lock_hr.to_u32!.to_s(16)})") if lock_hr < 0 || ptr.null?
          begin
            ptr.copy_from(data.to_unsafe, data.size) if data.size > 0
          ensure
            BufferUnlockFn.new(bv[4], Pointer(Void).null).call(buf)
          end
          BufferSetCurrentLengthFn.new(bv[6], Pointer(Void).null).call(buf, data.size.to_u32)

          sv = sample.as(Void***).value
          add_hr = SampleAddBufferFn.new(sv[42], Pointer(Void).null).call(sample, buf)
          raise Error.new("IMFSample::AddBuffer failed (0x#{add_hr.to_u32!.to_s(16)})") if add_hr < 0
          SampleSetTimeFn.new(sv[36], Pointer(Void).null).call(sample, pts_hns)
          SampleSetDurationFn.new(sv[38], Pointer(Void).null).call(sample, dur_hns) if dur_hns > 0
          sample
        rescue ex
          com_release(sample)
          raise ex
        ensure
          com_release(buf)
        end
      end

      def self.create_empty_sample(syms : Symbols, size : UInt32) : Void*
        sample = Pointer(Void).null
        hr = syms.mf_create_sample.call(pointerof(sample))
        raise Error.new("MFCreateSample failed (0x#{hr.to_u32!.to_s(16)})") if hr < 0 || sample.null?

        alloc_size = Math.max(size, 1024_u32)
        buf = Pointer(Void).null
        hr = syms.mf_create_memory_buffer.call(alloc_size, pointerof(buf))
        if hr < 0 || buf.null?
          com_release(sample)
          raise Error.new("MFCreateMemoryBuffer failed (0x#{hr.to_u32!.to_s(16)})")
        end

        begin
          sv = sample.as(Void***).value
          add_hr = SampleAddBufferFn.new(sv[42], Pointer(Void).null).call(sample, buf)
          if add_hr < 0
            com_release(sample)
            raise Error.new("IMFSample::AddBuffer failed (0x#{add_hr.to_u32!.to_s(16)})")
          end
          sample
        ensure
          com_release(buf)
        end
      end

      def self.read_sample_bytes(sample : Void*) : Bytes
        buf = Pointer(Void).null
        sv = sample.as(Void***).value
        hr = SampleConvertContiguousFn.new(sv[41], Pointer(Void).null).call(sample, pointerof(buf))
        return Bytes.empty if hr < 0 || buf.null?

        begin
          bv = buf.as(Void***).value
          ptr = Pointer(UInt8).null
          max_len = 0_u32
          cur_len = 0_u32
          lock_hr = BufferLockFn.new(bv[3], Pointer(Void).null).call(buf, pointerof(ptr), pointerof(max_len), pointerof(cur_len))
          return Bytes.empty if lock_hr < 0 || ptr.null? || cur_len == 0
          begin
            result = Bytes.new(cur_len.to_i32)
            result.copy_from(ptr, result.size)
            result
          ensure
            BufferUnlockFn.new(bv[4], Pointer(Void).null).call(buf)
          end
        ensure
          com_release(buf)
        end
      end

      def self.parse_avcc(avcc : Bytes) : {Int32, Bytes}
        return {4, Bytes.empty} if avcc.size < 7
        nal_len = (avcc[4] & 0x03_u8).to_i32 + 1
        io = IO::Memory.new
        be = IO::ByteFormat::BigEndian
        pos = 5
        num_sps = (avcc[pos] & 0x1F_u8).to_i32
        pos += 1
        num_sps.times do
          break if pos + 2 > avcc.size
          len = be.decode(UInt16, avcc[pos, 2]).to_i32
          pos += 2
          break if pos + len > avcc.size
          io.write(Bytes[0_u8, 0_u8, 0_u8, 1_u8])
          io.write(avcc[pos, len])
          pos += len
        end
        if pos < avcc.size
          num_pps = avcc[pos].to_i32
          pos += 1
          num_pps.times do
            break if pos + 2 > avcc.size
            len = be.decode(UInt16, avcc[pos, 2]).to_i32
            pos += 2
            break if pos + len > avcc.size
            io.write(Bytes[0_u8, 0_u8, 0_u8, 1_u8])
            io.write(avcc[pos, len])
            pos += len
          end
        end
        {nal_len, io.to_slice}
      end

      def self.parse_hvcc(hvcc : Bytes) : {Int32, Bytes}
        return {4, Bytes.empty} if hvcc.size < 23
        nal_len = (hvcc[21] & 0x03_u8).to_i32 + 1
        num_arrays = hvcc[22].to_i32
        io = IO::Memory.new
        be = IO::ByteFormat::BigEndian
        pos = 23
        num_arrays.times do
          break if pos + 3 > hvcc.size
          nal_count = be.decode(UInt16, hvcc[pos + 1, 2]).to_i32
          pos += 3
          nal_count.times do
            break if pos + 2 > hvcc.size
            len = be.decode(UInt16, hvcc[pos, 2]).to_i32
            pos += 2
            break if pos + len > hvcc.size
            io.write(Bytes[0_u8, 0_u8, 0_u8, 1_u8])
            io.write(hvcc[pos, len])
            pos += len
          end
        end
        {nal_len, io.to_slice}
      end

      def self.length_prefixed_to_annex_b(sample : Bytes, nal_length_size : Int32, prefix : Bytes = Bytes.empty) : Bytes
        io = IO::Memory.new(prefix.size + sample.size + 16)
        io.write(prefix) unless prefix.empty?
        pos = 0
        while pos + nal_length_size <= sample.size
          nal_len = 0
          nal_length_size.times do |i|
            nal_len = (nal_len << 8) | sample[pos + i].to_i32
          end
          pos += nal_length_size
          break if nal_len <= 0 || pos + nal_len > sample.size
          io.write(Bytes[0_u8, 0_u8, 0_u8, 1_u8])
          io.write(sample[pos, nal_len])
          pos += nal_len
        end
        io.to_slice
      end

      private def self.load_symbols : Symbols?
        mfplat = LibKernel32.load_library_a("mfplat.dll")
        return if mfplat.null?

        startup_ptr = LibKernel32.get_proc_address(mfplat, "MFStartup")
        shutdown_ptr = LibKernel32.get_proc_address(mfplat, "MFShutdown")
        enum_ptr = LibKernel32.get_proc_address(mfplat, "MFTEnumEx")
        mt_ptr = LibKernel32.get_proc_address(mfplat, "MFCreateMediaType")
        sample_ptr = LibKernel32.get_proc_address(mfplat, "MFCreateSample")
        buf_ptr = LibKernel32.get_proc_address(mfplat, "MFCreateMemoryBuffer")

        if startup_ptr.null? || shutdown_ptr.null? || enum_ptr.null? ||
           mt_ptr.null? || sample_ptr.null? || buf_ptr.null?
          LibKernel32.free_library(mfplat)
          return
        end

        ole32 = LibKernel32.load_library_a("ole32.dll")
        co_free_ptr = ole32.null? ? Pointer(Void).null : LibKernel32.get_proc_address(ole32, "CoTaskMemFree")

        @@mfplat_handle = mfplat
        @@ole32_handle = ole32

        Symbols.new(
          MFStartupFn.new(startup_ptr, Pointer(Void).null),
          MFShutdownFn.new(shutdown_ptr, Pointer(Void).null),
          MFTEnumExFn.new(enum_ptr, Pointer(Void).null),
          MFCreateMediaTypeFn.new(mt_ptr, Pointer(Void).null),
          MFCreateSampleFn.new(sample_ptr, Pointer(Void).null),
          MFCreateMemoryBufferFn.new(buf_ptr, Pointer(Void).null),
          co_free_ptr.null? ? nil : CoTaskMemFreeFn.new(co_free_ptr, Pointer(Void).null),
        )
      end

      private def self.run_probe : ProbeResult
        syms = load_symbols
        return ProbeResult.new(false) unless syms

        hr = syms.mf_startup.call(MF_VERSION, MFSTARTUP_LITE)
        return ProbeResult.new(false) if hr < 0

        begin
          decode_codecs = Set(String).new
          encode_codecs = Set(String).new

          decode_targets = {
            "avc1" => MF_VIDEO_FORMAT_H264,
            "hvc1" => MF_VIDEO_FORMAT_HEVC,
            "vp09" => MF_VIDEO_FORMAT_VP90,
            "av01" => MF_VIDEO_FORMAT_AV1,
          }
          decode_targets.each do |name, subtype|
            type_info = MFTRegisterTypeInfo.new(guid_major_type: MF_MEDIA_TYPE_VIDEO, guid_subtype: subtype)
            if has_mft?(syms, MFT_CATEGORY_VIDEO_DECODER, pointerof(type_info), Pointer(MFTRegisterTypeInfo).null)
              decode_codecs.add(name)
            end
          end

          encode_targets = {
            "avc1" => MF_VIDEO_FORMAT_H264,
            "hvc1" => MF_VIDEO_FORMAT_HEVC,
          }
          encode_targets.each do |name, subtype|
            type_info = MFTRegisterTypeInfo.new(guid_major_type: MF_MEDIA_TYPE_VIDEO, guid_subtype: subtype)
            if has_mft?(syms, MFT_CATEGORY_VIDEO_ENCODER, Pointer(MFTRegisterTypeInfo).null, pointerof(type_info))
              encode_codecs.add(name)
            end
          end

          ProbeResult.new(
            available: !decode_codecs.empty? || !encode_codecs.empty?,
            decode_codecs: decode_codecs,
            encode_codecs: encode_codecs,
            symbols: syms,
          )
        ensure
          syms.mf_shutdown.call
        end
      end

      private def self.has_mft?(
        syms : Symbols,
        category : GUID,
        input_type : MFTRegisterTypeInfo*,
        output_type : MFTRegisterTypeInfo*,
      ) : Bool
        activates = Pointer(Void*).null
        count = 0_u32
        hr = syms.mft_enum_ex.call(category, MFT_SYNC_FLAGS, input_type, output_type, pointerof(activates), pointerof(count))
        return false if hr < 0

        found = count > 0
        unless activates.null?
          count.times do |i|
            com_release(activates[i])
          end
          syms.co_task_mem_free.try(&.call(activates.as(Void*)))
        end
        found
      end
    end

    def self.available? : Bool
      MediaFoundation.probe.available?
    end

    def self.backend_name : String
      if MediaFoundation.probe.available?
        "MediaFoundation"
      else
        "Software (MediaFoundation unavailable)"
      end
    end

    def self.decode_supported?(codec : String) : Bool
      norm = MediaFoundation.normalize_codec(codec)
      return false unless norm
      MediaFoundation.probe.decode_codecs.includes?(norm)
    end

    def self.encode_supported?(codec : String) : Bool
      norm = MediaFoundation.normalize_codec(codec)
      return false unless norm && (norm == "avc1" || norm == "hvc1")
      MediaFoundation.probe.encode_codecs.includes?(norm)
    end

    # Windows Media Foundation hardware/MFT video decoder accepting compressed
    # H.264, HEVC, VP9, or AV1 samples and emitting planar NV12 frames.
    class VideoDecoder
      getter codec : String
      getter nal_length_size : Int32 = 4
      getter? closed : Bool = false
      property? zero_copy : Bool = false

      @syms : MediaFoundation::Symbols
      @mf_started : Bool = false
      @mft : Void* = Pointer(Void).null
      @activate : Void* = Pointer(Void).null
      @width : Int32
      @height : Int32
      @output_stride : Int32 = 0
      @param_sets_annex_b : Bytes = Bytes.empty
      @sent_param_sets : Bool = false

      def initialize(@codec : String, codec_config : Bytes = Bytes.empty, *, @width : Int32 = 0, @height : Int32 = 0)
        probe = MediaFoundation.probe
        syms = probe.symbols
        subtype = MediaFoundation.subtype_for(@codec)
        unless probe.available? && syms && subtype && Kino::HW.decode_supported?(@codec)
          raise Error.new("Hardware video decoding for '#{@codec}' is not available (#{Kino::HW.backend_name})")
        end
        @syms = syms

        parse_codec_config(codec_config)

        hr = @syms.mf_startup.call(MediaFoundation::MF_VERSION, MediaFoundation::MFSTARTUP_LITE)
        raise Error.new("MFStartup failed (0x#{hr.to_u32!.to_s(16)})") if hr < 0
        @mf_started = true

        begin
          type_info = MediaFoundation::MFTRegisterTypeInfo.new(
            guid_major_type: MediaFoundation::MF_MEDIA_TYPE_VIDEO,
            guid_subtype: subtype,
          )
          activated = MediaFoundation.activate_mft(
            @syms,
            MediaFoundation::MFT_CATEGORY_VIDEO_DECODER,
            pointerof(type_info),
            Pointer(MediaFoundation::MFTRegisterTypeInfo).null,
          )
          raise Error.new("Failed to activate MediaFoundation decoder MFT for '#{@codec}'") unless activated
          @mft, @activate = activated

          MediaFoundation.enable_low_latency(@mft)
          configure_input_type!(subtype)
          select_nv12_output_type!
          MediaFoundation.mft_process_message(@mft, MediaFoundation::MFT_MESSAGE_NOTIFY_BEGIN_STREAMING)
          MediaFoundation.mft_process_message(@mft, MediaFoundation::MFT_MESSAGE_NOTIFY_START_OF_STREAM)
        rescue ex
          close
          raise ex
        end
      end

      def decode_sample(sample : Bytes, *, pts : Float64 = 0.0, duration : Float64 = 0.0,
                        index : Int32 = 0, keyframe : Bool = false) : Kino::Video::Frame?
        raise Error.new("VideoDecoder is closed") if @closed
        return if sample.empty?

        payload = prepare_input_payload(sample, keyframe)
        pts_hns = (pts * 10_000_000.0).round.to_i64
        dur_hns = (duration * 10_000_000.0).round.to_i64
        in_sample = MediaFoundation.create_sample_from_bytes(@syms, payload, pts_hns, dur_hns)
        begin
          in_hr = MediaFoundation.mft_process_input(@mft, in_sample)
          raise Error.new("IMFTransform::ProcessInput failed (0x#{in_hr.to_u32!.to_s(16)})") if in_hr < 0
        ensure
          MediaFoundation.com_release(in_sample)
        end

        pull_decoded_frame(pts, duration, index, keyframe)
      end

      def close : Nil
        return if @closed
        @closed = true
        unless @mft.null?
          MediaFoundation.mft_process_message(@mft, MediaFoundation::MFT_MESSAGE_NOTIFY_END_OF_STREAM)
          MediaFoundation.mft_process_message(@mft, MediaFoundation::MFT_MESSAGE_NOTIFY_END_STREAMING)
          MediaFoundation.com_release(@mft)
          @mft = Pointer(Void).null
        end
        unless @activate.null?
          MediaFoundation.shutdown_activate(@activate)
          @activate = Pointer(Void).null
        end
        if @mf_started
          @syms.mf_shutdown.call
          @mf_started = false
        end
      end

      def finalize
        close
      end

      private def parse_codec_config(codec_config : Bytes) : Nil
        return if codec_config.empty?
        case MediaFoundation.normalize_codec(@codec)
        when "avc1"
          @nal_length_size, @param_sets_annex_b = MediaFoundation.parse_avcc(codec_config)
        when "hvc1"
          @nal_length_size, @param_sets_annex_b = MediaFoundation.parse_hvcc(codec_config)
        end
      end

      private def prepare_input_payload(sample : Bytes, keyframe : Bool) : Bytes
        norm = MediaFoundation.normalize_codec(@codec)
        return sample unless norm == "avc1" || norm == "hvc1"

        prefix = if !@param_sets_annex_b.empty? && (!@sent_param_sets || keyframe)
                   @sent_param_sets = true
                   @param_sets_annex_b
                 else
                   Bytes.empty
                 end
        MediaFoundation.length_prefixed_to_annex_b(sample, @nal_length_size, prefix)
      end

      private def configure_input_type!(subtype : MediaFoundation::GUID) : Nil
        mt = Pointer(Void).null
        hr = @syms.mf_create_media_type.call(pointerof(mt))
        raise Error.new("MFCreateMediaType failed (0x#{hr.to_u32!.to_s(16)})") if hr < 0 || mt.null?

        begin
          MediaFoundation.attr_set_guid(mt, MediaFoundation::MF_MT_MAJOR_TYPE, MediaFoundation::MF_MEDIA_TYPE_VIDEO)
          MediaFoundation.attr_set_guid(mt, MediaFoundation::MF_MT_SUBTYPE, subtype)
          MediaFoundation.attr_set_u32(mt, MediaFoundation::MF_MT_INTERLACE_MODE, MediaFoundation::MF_VIDEO_INTERLACE_PROGRESSIVE)
          if @width > 0 && @height > 0
            MediaFoundation.attr_set_u64(mt, MediaFoundation::MF_MT_FRAME_SIZE, MediaFoundation.pack_u64(@width, @height))
          end
          unless @param_sets_annex_b.empty?
            MediaFoundation.attr_set_blob(mt, MediaFoundation::MF_MT_MPEG_SEQUENCE_HEADER, @param_sets_annex_b)
          end
          set_hr = MediaFoundation.mft_set_input_type(@mft, mt)
          raise Error.new("IMFTransform::SetInputType failed (0x#{set_hr.to_u32!.to_s(16)})") if set_hr < 0
        ensure
          MediaFoundation.com_release(mt)
        end
      end

      private def select_nv12_output_type! : Nil
        idx = 0_u32
        while mt = MediaFoundation.mft_get_output_available_type(@mft, idx)
          begin
            if sub = MediaFoundation.attr_get_guid(mt, MediaFoundation::MF_MT_SUBTYPE)
              if MediaFoundation.guids_equal?(sub, MediaFoundation::MF_VIDEO_FORMAT_NV12)
                set_hr = MediaFoundation.mft_set_output_type(@mft, mt)
                if set_hr >= 0
                  update_output_dimensions(mt)
                  return
                end
              end
            end
          ensure
            MediaFoundation.com_release(mt)
          end
          idx += 1_u32
        end
        raise Error.new("MediaFoundation decoder MFT for '#{@codec}' does not offer NV12 output")
      end

      private def update_output_dimensions(mt : Void*) : Nil
        if packed = MediaFoundation.attr_get_u64(mt, MediaFoundation::MF_MT_FRAME_SIZE)
          w = (packed >> 32).to_i32
          h = (packed & 0xFFFF_FFFF_u64).to_i32
          if w > 0 && h > 0
            @width = w
            @height = h
          end
        end
        if stride_u32 = MediaFoundation.attr_get_u32(mt, MediaFoundation::MF_MT_DEFAULT_STRIDE)
          stride = stride_u32.to_i32!.abs
          @output_stride = stride if stride > 0
        end
      end

      private def pull_decoded_frame(pts : Float64, duration : Float64, index : Int32, keyframe : Bool) : Kino::Video::Frame?
        2.times do
          stream_info = MediaFoundation.mft_get_output_stream_info(@mft)
          mft_provides = (stream_info.dw_flags & (MediaFoundation::MFT_OUTPUT_STREAM_PROVIDES_SAMPLES | MediaFoundation::MFT_OUTPUT_STREAM_CAN_PROVIDE_SAMPLES)) != 0_u32

          out_sample = mft_provides ? Pointer(Void).null : MediaFoundation.create_empty_sample(@syms, stream_info.cb_size)
          out_buf = MediaFoundation::MFTOutputDataBuffer.new(
            dw_stream_id: 0_u32,
            p_sample: out_sample,
            dw_status: 0_u32,
            p_events: Pointer(Void).null,
          )

          hr, _status = MediaFoundation.mft_process_output(@mft, pointerof(out_buf))
          MediaFoundation.com_release(out_buf.p_events) unless out_buf.p_events.null?

          if hr == MediaFoundation::MF_E_TRANSFORM_STREAM_CHANGE
            MediaFoundation.com_release(out_sample) unless out_sample.null?
            select_nv12_output_type!
            next
          end

          if hr == MediaFoundation::MF_E_TRANSFORM_NEED_MORE_INPUT
            MediaFoundation.com_release(out_sample) unless out_sample.null?
            return
          end

          if hr < 0
            MediaFoundation.com_release(out_sample) unless out_sample.null?
            raise Error.new("IMFTransform::ProcessOutput failed (0x#{hr.to_u32!.to_s(16)})")
          end

          result_sample = out_buf.p_sample
          begin
            return if result_sample.null? || @width <= 0 || @height <= 0
            raw = MediaFoundation.read_sample_bytes(result_sample)
            return build_nv12_frame(raw, pts, duration, index, keyframe)
          ensure
            MediaFoundation.com_release(result_sample) unless result_sample.null?
          end
        end
        nil
      end

      private def build_nv12_frame(raw : Bytes, pts : Float64, duration : Float64, index : Int32, keyframe : Bool) : Kino::Video::Frame?
        stride = @output_stride >= @width ? @output_stride : @width
        y_size = stride * @height
        uv_h = (@height + 1) // 2
        uv_size = stride * uv_h
        return if raw.size < y_size + uv_size

        y_bytes = Bytes.new(y_size)
        y_bytes.copy_from(raw[0, y_size])
        uv_bytes = Bytes.new(uv_size)
        uv_bytes.copy_from(raw[y_size, uv_size])

        Kino::Video::Frame.new(
          @width,
          @height,
          PixelFormat::NV12,
          [y_bytes, uv_bytes],
          [stride, stride],
          pts: pts,
          duration: duration,
          index: index,
          keyframe: keyframe,
          color_space: ColorSpace::BT709,
          color_range: ColorRange::Limited,
        )
      end
    end

    # Windows Media Foundation hardware/MFT video encoder accepting NV12, I420,
    # or RGBA8 frames and emitting AVCC/HVCC-framed H.264/HEVC samples.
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

      @syms : MediaFoundation::Symbols
      @mf_started : Bool = false
      @mft : Void* = Pointer(Void).null
      @activate : Void* = Pointer(Void).null
      @frame_index : Int64 = 0_i64
      @sps : Bytes? = nil
      @pps : Bytes? = nil

      def initialize(@width : Int32, @height : Int32, *, @fps : Int32 = 30, @bitrate : Int32 = 2_000_000, @codec : String = "avc1", @bit_depth : Int32 = 8)
        raise ArgumentError.new("Video dimensions must be positive") unless @width > 0 && @height > 0
        raise ArgumentError.new("Unsupported bit_depth #{@bit_depth} (expected 8 or 10)") unless @bit_depth == 8 || @bit_depth == 10
        raise Error.new("10-bit Media Foundation encoding is not supported") if @bit_depth != 8

        probe = MediaFoundation.probe
        syms = probe.symbols
        subtype = MediaFoundation.subtype_for(@codec)
        unless probe.available? && syms && subtype && Kino::HW.encode_supported?(@codec)
          raise Error.new("Hardware video encoding for '#{@codec}' is not available (#{Kino::HW.backend_name})")
        end
        @syms = syms

        hr = @syms.mf_startup.call(MediaFoundation::MF_VERSION, MediaFoundation::MFSTARTUP_LITE)
        raise Error.new("MFStartup failed (0x#{hr.to_u32!.to_s(16)})") if hr < 0
        @mf_started = true

        begin
          type_info = MediaFoundation::MFTRegisterTypeInfo.new(
            guid_major_type: MediaFoundation::MF_MEDIA_TYPE_VIDEO,
            guid_subtype: subtype,
          )
          activated = MediaFoundation.activate_mft(
            @syms,
            MediaFoundation::MFT_CATEGORY_VIDEO_ENCODER,
            Pointer(MediaFoundation::MFTRegisterTypeInfo).null,
            pointerof(type_info),
          )
          raise Error.new("Failed to activate MediaFoundation encoder MFT for '#{@codec}'") unless activated
          @mft, @activate = activated

          MediaFoundation.enable_low_latency(@mft)
          configure_output_type!(subtype)
          configure_input_type!
          MediaFoundation.mft_process_message(@mft, MediaFoundation::MFT_MESSAGE_NOTIFY_BEGIN_STREAMING)
          MediaFoundation.mft_process_message(@mft, MediaFoundation::MFT_MESSAGE_NOTIFY_START_OF_STREAM)
        rescue ex
          close
          raise ex
        end
      end

      def encode_frame(frame : Kino::Video::Frame) : Array(EncodedSample)
        raise Error.new("VideoEncoder is closed") if @closed

        y_size = @width * @height
        uv_size = ((@width + 1) // 2) * 2 * ((@height + 1) // 2)
        nv12 = Bytes.new(y_size + uv_size)
        frame.to_nv12(nv12[0, y_size], nv12[y_size, uv_size])

        pts_hns = (@frame_index * 10_000_000_i64) // @fps
        dur_hns = 10_000_000_i64 // @fps
        in_sample = MediaFoundation.create_sample_from_bytes(@syms, nv12, pts_hns, dur_hns)
        begin
          in_hr = MediaFoundation.mft_process_input(@mft, in_sample)
          raise Error.new("IMFTransform::ProcessInput failed (0x#{in_hr.to_u32!.to_s(16)})") if in_hr < 0
        ensure
          MediaFoundation.com_release(in_sample)
        end
        @frame_index += 1

        collect_encoded_samples
      end

      def close : Nil
        return if @closed
        @closed = true
        unless @mft.null?
          MediaFoundation.mft_process_message(@mft, MediaFoundation::MFT_MESSAGE_NOTIFY_END_OF_STREAM)
          MediaFoundation.mft_process_message(@mft, MediaFoundation::MFT_MESSAGE_NOTIFY_END_STREAMING)
          MediaFoundation.com_release(@mft)
          @mft = Pointer(Void).null
        end
        unless @activate.null?
          MediaFoundation.shutdown_activate(@activate)
          @activate = Pointer(Void).null
        end
        if @mf_started
          @syms.mf_shutdown.call
          @mf_started = false
        end
      end

      def finalize
        close
      end

      private def configure_output_type!(subtype : MediaFoundation::GUID) : Nil
        mt = Pointer(Void).null
        hr = @syms.mf_create_media_type.call(pointerof(mt))
        raise Error.new("MFCreateMediaType failed (0x#{hr.to_u32!.to_s(16)})") if hr < 0 || mt.null?

        begin
          MediaFoundation.attr_set_guid(mt, MediaFoundation::MF_MT_MAJOR_TYPE, MediaFoundation::MF_MEDIA_TYPE_VIDEO)
          MediaFoundation.attr_set_guid(mt, MediaFoundation::MF_MT_SUBTYPE, subtype)
          MediaFoundation.attr_set_u32(mt, MediaFoundation::MF_MT_AVG_BITRATE, @bitrate.to_u32)
          MediaFoundation.attr_set_u32(mt, MediaFoundation::MF_MT_INTERLACE_MODE, MediaFoundation::MF_VIDEO_INTERLACE_PROGRESSIVE)
          MediaFoundation.attr_set_u64(mt, MediaFoundation::MF_MT_FRAME_SIZE, MediaFoundation.pack_u64(@width, @height))
          MediaFoundation.attr_set_u64(mt, MediaFoundation::MF_MT_FRAME_RATE, MediaFoundation.pack_u64(@fps, 1))
          if MediaFoundation.normalize_codec(@codec) == "avc1"
            MediaFoundation.attr_set_u32(mt, MediaFoundation::MF_MT_MPEG2_PROFILE, MediaFoundation::AV_ENC_H264_PROFILE_BASE)
          end
          set_hr = MediaFoundation.mft_set_output_type(@mft, mt)
          raise Error.new("IMFTransform::SetOutputType failed (0x#{set_hr.to_u32!.to_s(16)})") if set_hr < 0
        ensure
          MediaFoundation.com_release(mt)
        end
      end

      private def configure_input_type! : Nil
        mt = Pointer(Void).null
        hr = @syms.mf_create_media_type.call(pointerof(mt))
        raise Error.new("MFCreateMediaType failed (0x#{hr.to_u32!.to_s(16)})") if hr < 0 || mt.null?

        begin
          MediaFoundation.attr_set_guid(mt, MediaFoundation::MF_MT_MAJOR_TYPE, MediaFoundation::MF_MEDIA_TYPE_VIDEO)
          MediaFoundation.attr_set_guid(mt, MediaFoundation::MF_MT_SUBTYPE, MediaFoundation::MF_VIDEO_FORMAT_NV12)
          MediaFoundation.attr_set_u32(mt, MediaFoundation::MF_MT_INTERLACE_MODE, MediaFoundation::MF_VIDEO_INTERLACE_PROGRESSIVE)
          MediaFoundation.attr_set_u64(mt, MediaFoundation::MF_MT_FRAME_SIZE, MediaFoundation.pack_u64(@width, @height))
          MediaFoundation.attr_set_u64(mt, MediaFoundation::MF_MT_FRAME_RATE, MediaFoundation.pack_u64(@fps, 1))
          set_hr = MediaFoundation.mft_set_input_type(@mft, mt)
          raise Error.new("IMFTransform::SetInputType failed (0x#{set_hr.to_u32!.to_s(16)})") if set_hr < 0
        ensure
          MediaFoundation.com_release(mt)
        end
      end

      private def collect_encoded_samples : Array(EncodedSample)
        samples = [] of EncodedSample
        stream_info = MediaFoundation.mft_get_output_stream_info(@mft)
        mft_provides = (stream_info.dw_flags & (MediaFoundation::MFT_OUTPUT_STREAM_PROVIDES_SAMPLES | MediaFoundation::MFT_OUTPUT_STREAM_CAN_PROVIDE_SAMPLES)) != 0_u32

        loop do
          out_sample = mft_provides ? Pointer(Void).null : MediaFoundation.create_empty_sample(@syms, stream_info.cb_size)
          out_buf = MediaFoundation::MFTOutputDataBuffer.new(
            dw_stream_id: 0_u32,
            p_sample: out_sample,
            dw_status: 0_u32,
            p_events: Pointer(Void).null,
          )

          hr, _status = MediaFoundation.mft_process_output(@mft, pointerof(out_buf))
          MediaFoundation.com_release(out_buf.p_events) unless out_buf.p_events.null?

          if hr == MediaFoundation::MF_E_TRANSFORM_NEED_MORE_INPUT
            MediaFoundation.com_release(out_sample) unless out_sample.null?
            break
          end

          if hr < 0
            MediaFoundation.com_release(out_sample) unless out_sample.null?
            raise Error.new("IMFTransform::ProcessOutput failed (0x#{hr.to_u32!.to_s(16)})")
          end

          result_sample = out_buf.p_sample
          begin
            next if result_sample.null?
            raw = MediaFoundation.read_sample_bytes(result_sample)
            if encoded = package_encoded_sample(raw)
              samples << encoded
            end
          ensure
            MediaFoundation.com_release(result_sample) unless result_sample.null?
          end
        end

        samples
      end

      private def package_encoded_sample(raw : Bytes) : EncodedSample?
        return if raw.empty?
        nals = AnnexB.split_nals(raw)
        return if nals.empty?

        hevc = MediaFoundation.normalize_codec(@codec) == "hvc1"
        is_keyframe = false
        nals.each do |nal|
          next if nal.empty?
          if hevc
            nal_type = (nal[0] >> 1) & 0x3F_u8
            is_keyframe = true if nal_type >= 16_u8 && nal_type <= 21_u8
          else
            nal_type = nal[0] & 0x1F_u8
            case nal_type
            when 7_u8 then @sps = nal
            when 8_u8 then @pps = nal
            when 5_u8 then is_keyframe = true
            end
          end
        end

        if !hevc && @avcc_config.empty?
          if (sps = @sps) && (pps = @pps)
            @avcc_config = AnnexB.build_avcc(sps, pps)
          end
        end

        EncodedSample.new(AnnexB.pack_avcc(nals), is_keyframe)
      end
    end
  end
{% end %}
