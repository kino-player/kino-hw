{% if flag?(:linux) %}
  module Kino::HW::VAAPI
    # VP9 VA-API C ABI structures matching <va/va_dec_vp9.h> (libva 1.x/2.x).
    lib LibVP9
      struct VADecPictureParameterBufferVP9
        frame_width : UInt16
        frame_height : UInt16
        reference_frames : StaticArray(UInt32, 8)
        pic_fields : UInt32
        filter_level : UInt8
        sharpness_level : UInt8
        log2_tile_rows : UInt8
        log2_tile_columns : UInt8
        frame_header_length_in_bytes : UInt8
        _pad0 : UInt8
        first_partition_size : UInt16
        mb_segment_tree_probs : StaticArray(UInt8, 7)
        segment_pred_probs : StaticArray(UInt8, 3)
        profile : UInt8
        bit_depth : UInt8
        va_reserved : StaticArray(UInt32, 8)
      end

      struct VASegmentParameterVP9
        segment_flags : UInt16
        filter_level : StaticArray(UInt8, 8)
        luma_ac_quant_scale : Int16
        luma_dc_quant_scale : Int16
        chroma_ac_quant_scale : Int16
        chroma_dc_quant_scale : Int16
        _pad0 : UInt16
        va_reserved : StaticArray(UInt32, 4)
      end

      struct VASliceParameterBufferVP9
        slice_data_size : UInt32
        slice_data_offset : UInt32
        slice_data_flag : UInt32
        seg_param : StaticArray(VASegmentParameterVP9, 8)
        va_reserved : StaticArray(UInt32, 4)
      end
    end

    # Self-contained VP9 superframe splitter, uncompressed frame header parser,
    # and VA-API picture/slice parameter builder (VP9 Bitstream Spec §6.2 & §8.6-8.8).
    class VP9Context
      private DC_QLOOKUP_8 = StaticArray[
        4, 8, 8, 9, 10, 11, 12, 12, 13, 14, 15, 16,
        17, 18, 19, 19, 20, 21, 22, 23, 24, 25, 26, 26,
        27, 28, 29, 30, 31, 32, 32, 33, 34, 35, 36, 37,
        38, 38, 39, 40, 41, 42, 43, 43, 44, 45, 46, 47,
        48, 48, 49, 50, 51, 52, 53, 53, 54, 55, 56, 57,
        57, 58, 59, 60, 61, 62, 62, 63, 64, 65, 66, 66,
        67, 68, 69, 70, 70, 71, 72, 73, 74, 74, 75, 76,
        77, 78, 78, 79, 80, 81, 81, 82, 83, 84, 85, 85,
        87, 88, 90, 92, 93, 95, 96, 98, 99, 101, 102, 104,
        105, 107, 108, 110, 111, 113, 114, 116, 117, 118, 120, 121,
        123, 125, 127, 129, 131, 134, 136, 138, 140, 142, 144, 146,
        148, 150, 152, 154, 156, 158, 161, 164, 166, 169, 172, 174,
        177, 180, 182, 185, 187, 190, 192, 195, 199, 202, 205, 208,
        211, 214, 217, 220, 223, 226, 230, 233, 237, 240, 243, 247,
        250, 253, 257, 261, 265, 269, 272, 276, 280, 284, 288, 292,
        296, 300, 304, 309, 313, 317, 322, 326, 330, 335, 340, 344,
        349, 354, 359, 364, 369, 374, 379, 384, 389, 395, 400, 406,
        411, 417, 423, 429, 435, 441, 447, 454, 461, 467, 475, 482,
        489, 497, 505, 513, 522, 530, 539, 549, 559, 569, 579, 590,
        602, 614, 626, 640, 654, 668, 684, 700, 717, 736, 755, 775,
        796, 819, 843, 869, 896, 925, 955, 988, 1022, 1058, 1098, 1139,
        1184, 1232, 1282, 1336,
      ]

      private AC_QLOOKUP_8 = StaticArray[
        4, 8, 9, 10, 11, 12, 13, 14, 15, 16, 17, 18,
        19, 20, 21, 22, 23, 24, 25, 26, 27, 28, 29, 30,
        31, 32, 33, 34, 35, 36, 37, 38, 39, 40, 41, 42,
        43, 44, 45, 46, 47, 48, 49, 50, 51, 52, 53, 54,
        55, 56, 57, 58, 59, 60, 61, 62, 63, 64, 65, 66,
        67, 68, 69, 70, 71, 72, 73, 74, 75, 76, 77, 78,
        79, 80, 81, 82, 83, 84, 85, 86, 87, 88, 89, 90,
        91, 92, 93, 94, 95, 96, 97, 98, 99, 100, 101, 102,
        104, 106, 108, 110, 112, 114, 116, 118, 120, 122, 124, 126,
        128, 130, 132, 134, 136, 138, 140, 142, 144, 146, 148, 150,
        152, 155, 158, 161, 164, 167, 170, 173, 176, 179, 182, 185,
        188, 191, 194, 197, 200, 203, 207, 211, 215, 219, 223, 227,
        231, 235, 239, 243, 247, 251, 255, 260, 265, 270, 275, 280,
        285, 290, 295, 300, 305, 311, 317, 323, 329, 335, 341, 347,
        353, 359, 366, 373, 380, 387, 394, 401, 408, 416, 424, 432,
        440, 448, 456, 465, 474, 483, 492, 501, 510, 520, 530, 540,
        550, 560, 571, 582, 593, 604, 615, 627, 639, 651, 663, 676,
        689, 702, 715, 729, 743, 757, 771, 786, 801, 816, 832, 848,
        864, 881, 898, 915, 933, 951, 969, 988, 1007, 1026, 1046, 1066,
        1087, 1108, 1129, 1151, 1173, 1196, 1219, 1243, 1267, 1292, 1317, 1343,
        1369, 1396, 1423, 1451, 1479, 1508, 1537, 1567, 1597, 1628, 1660, 1692,
        1725, 1759, 1793, 1828,
      ]

      private DC_QLOOKUP_10 = StaticArray[
        4, 9, 10, 13, 15, 17, 20, 22, 25, 28, 31, 34, 37, 40, 43, 47,
        50, 53, 57, 60, 64, 68, 71, 75, 78, 82, 86, 90, 93, 97, 101, 105,
        109, 113, 116, 120, 124, 128, 132, 136, 140, 143, 147, 151, 155, 159, 163, 166,
        170, 174, 178, 182, 185, 189, 193, 197, 200, 204, 208, 212, 215, 219, 223, 226,
        230, 233, 237, 241, 244, 248, 251, 255, 259, 262, 266, 269, 273, 276, 280, 283,
        287, 290, 293, 297, 300, 304, 307, 310, 314, 317, 321, 324, 327, 331, 334, 337,
        343, 350, 356, 362, 369, 375, 381, 387, 394, 400, 406, 412, 418, 424, 430, 436,
        442, 448, 454, 460, 466, 472, 478, 484, 490, 499, 507, 516, 525, 533, 542, 550,
        559, 567, 576, 584, 592, 601, 609, 617, 625, 634, 644, 655, 666, 676, 687, 698,
        708, 718, 729, 739, 749, 759, 770, 782, 795, 807, 819, 831, 844, 856, 868, 880,
        891, 906, 920, 933, 947, 961, 975, 988, 1001, 1015, 1030, 1045, 1061, 1076, 1090, 1105,
        1120, 1137, 1153, 1170, 1186, 1202, 1218, 1236, 1253, 1271, 1288, 1306, 1323, 1342, 1361, 1379,
        1398, 1416, 1436, 1456, 1476, 1496, 1516, 1537, 1559, 1580, 1601, 1624, 1647, 1670, 1692, 1717,
        1741, 1766, 1791, 1817, 1844, 1871, 1900, 1929, 1958, 1990, 2021, 2054, 2088, 2123, 2159, 2197,
        2236, 2276, 2319, 2363, 2410, 2458, 2508, 2561, 2616, 2675, 2737, 2802, 2871, 2944, 3020, 3102,
        3188, 3280, 3375, 3478, 3586, 3702, 3823, 3953, 4089, 4236, 4394, 4559, 4737, 4929, 5130, 5347,
      ]

      private AC_QLOOKUP_10 = StaticArray[
        4, 9, 11, 13, 16, 18, 21, 24, 27, 30, 33, 37, 40, 44, 48, 51,
        55, 59, 63, 67, 71, 75, 79, 83, 88, 92, 96, 100, 105, 109, 114, 118,
        122, 127, 131, 136, 140, 145, 149, 154, 158, 163, 168, 172, 177, 181, 186, 190,
        195, 199, 204, 208, 213, 217, 222, 226, 231, 235, 240, 244, 249, 253, 258, 262,
        267, 271, 275, 280, 284, 289, 293, 297, 302, 306, 311, 315, 319, 324, 328, 332,
        337, 341, 345, 349, 354, 358, 362, 367, 371, 375, 379, 384, 388, 392, 396, 401,
        409, 417, 425, 433, 441, 449, 458, 466, 474, 482, 490, 498, 506, 514, 523, 531,
        539, 547, 555, 563, 571, 579, 588, 596, 604, 616, 628, 640, 652, 664, 676, 688,
        700, 713, 725, 737, 749, 761, 773, 785, 797, 809, 825, 841, 857, 873, 889, 905,
        922, 938, 954, 970, 986, 1002, 1018, 1038, 1058, 1078, 1098, 1118, 1138, 1158, 1178, 1198,
        1218, 1242, 1266, 1290, 1314, 1338, 1362, 1386, 1411, 1435, 1463, 1491, 1519, 1547, 1575, 1603,
        1631, 1663, 1695, 1727, 1759, 1791, 1823, 1859, 1895, 1931, 1967, 2003, 2039, 2079, 2119, 2159,
        2199, 2239, 2283, 2327, 2371, 2415, 2459, 2507, 2555, 2603, 2651, 2703, 2755, 2807, 2859, 2915,
        2971, 3027, 3083, 3143, 3203, 3263, 3327, 3391, 3455, 3523, 3591, 3659, 3731, 3803, 3876, 3952,
        4028, 4104, 4184, 4264, 4348, 4432, 4516, 4604, 4692, 4784, 4876, 4972, 5068, 5168, 5268, 5372,
        5476, 5584, 5692, 5804, 5916, 6032, 6148, 6268, 6388, 6512, 6640, 6768, 6900, 7036, 7172, 7312,
      ]

      private LITERAL_TO_INTERP_FILTER = StaticArray[1, 0, 2, 3]
      private SEG_FEATURE_BITS         = StaticArray[8, 6, 2, 0]
      private SEG_FEATURE_SIGNED       = StaticArray[true, true, false, false]

      struct ParsedFrame
        getter? show_existing_frame : Bool
        getter frame_to_show_map_idx : Int32
        getter? keyframe : Bool
        getter? show_frame : Bool
        getter width : Int32
        getter height : Int32
        getter profile : Int32
        getter bit_depth : Int32
        getter refresh_frame_flags : UInt8
        getter color_space : Kino::Video::ColorSpace
        getter color_range : Kino::Video::ColorRange
        getter pic_param : LibVP9::VADecPictureParameterBufferVP9
        getter slice_param : LibVP9::VASliceParameterBufferVP9

        def initialize(
          @show_existing_frame : Bool,
          @frame_to_show_map_idx : Int32,
          @keyframe : Bool,
          @show_frame : Bool,
          @width : Int32,
          @height : Int32,
          @profile : Int32,
          @bit_depth : Int32,
          @refresh_frame_flags : UInt8,
          @color_space : Kino::Video::ColorSpace,
          @color_range : Kino::Video::ColorRange,
          @pic_param : LibVP9::VADecPictureParameterBufferVP9,
          @slice_param : LibVP9::VASliceParameterBufferVP9,
        )
        end
      end

      private class BitReader
        @data : Bytes
        @bit_pos : Int32 = 0

        def initialize(@data : Bytes)
        end

        def read_bit : Int32
          byte_idx = @bit_pos >> 3
          raise Error.new("Unexpected end of VP9 frame header") if byte_idx >= @data.size
          bit = (@data[byte_idx].to_i32 >> (7 - (@bit_pos & 7))) & 1
          @bit_pos += 1
          bit
        end

        def read_bool : Bool
          read_bit == 1
        end

        def read_bits(n : Int32) : Int32
          val = 0
          n.times do
            val = (val << 1) | read_bit
          end
          val
        end

        def read_signed_bits(n : Int32) : Int32
          mag = read_bits(n)
          read_bool ? -mag : mag
        end

        def byte_align : Nil
          rem = @bit_pos & 7
          @bit_pos += (8 - rem) if rem != 0
        end

        def byte_pos : Int32
          @bit_pos >> 3
        end
      end

      getter ref_surfaces : StaticArray(UInt32, 8) = StaticArray(UInt32, 8).new(VA_INVALID_ID)
      getter ref_widths : StaticArray(Int32, 8) = StaticArray(Int32, 8).new(0)
      getter ref_heights : StaticArray(Int32, 8) = StaticArray(Int32, 8).new(0)

      @width : Int32 = 0
      @height : Int32 = 0
      @profile : Int32 = 0
      @bit_depth : Int32 = 8
      @subsampling_x : Int32 = 1
      @subsampling_y : Int32 = 1
      @color_space : Kino::Video::ColorSpace = Kino::Video::ColorSpace::BT709
      @color_range : Kino::Video::ColorRange = Kino::Video::ColorRange::Limited

      # Persistent loop filter deltas across frames.
      @lf_ref_deltas : StaticArray(Int32, 4) = StaticArray[1, 0, -1, -1]
      @lf_mode_deltas : StaticArray(Int32, 2) = StaticArray[0, 0]

      # Persistent segmentation state across frames.
      @seg_tree_probs : StaticArray(UInt8, 7) = StaticArray(UInt8, 7).new(255_u8)
      @seg_pred_probs : StaticArray(UInt8, 3) = StaticArray(UInt8, 3).new(255_u8)
      @seg_abs_delta : Bool = false
      @seg_feature_enabled : StaticArray(StaticArray(Bool, 4), 8) = StaticArray(StaticArray(Bool, 4), 8).new(StaticArray[false, false, false, false])
      @seg_feature_data : StaticArray(StaticArray(Int32, 4), 8) = StaticArray(StaticArray(Int32, 4), 8).new(StaticArray[0, 0, 0, 0])

      def reset_surfaces : Nil
        @ref_surfaces = StaticArray(UInt32, 8).new(VA_INVALID_ID)
        @ref_widths = StaticArray(Int32, 8).new(0)
        @ref_heights = StaticArray(Int32, 8).new(0)
      end

      def update_references(refresh_frame_flags : UInt8, surface_id : UInt32, width : Int32, height : Int32) : Nil
        8.times do |slot|
          if (refresh_frame_flags & (1_u8 << slot)) != 0_u8
            @ref_surfaces[slot] = surface_id
            @ref_widths[slot] = width
            @ref_heights[slot] = height
          end
        end
      end

      def pick_free_surface(pool : Array(UInt32)) : UInt32
        pool.each do |surf|
          used = false
          8.times do |i|
            if @ref_surfaces[i] == surf
              used = true
              break
            end
          end
          return surf unless used
        end
        raise Error.new("VA-API VP9 surface pool exhausted (pool size #{pool.size})")
      end

      # Splits a VP9 packet into 1..8 individual frames (handling VP9 superframe index).
      def self.split_superframe(data : Bytes) : Array(Bytes)
        return [] of Bytes if data.empty?
        marker = data[data.size - 1]
        if (marker & 0xE0_u8) == 0xC0_u8
          bytes_per_framesize = ((marker >> 3) & 0x03_u8).to_i32 + 1
          frames_in_superframe = (marker & 0x07_u8).to_i32 + 1
          index_size = 2 + frames_in_superframe * bytes_per_framesize
          if data.size >= index_size && data[data.size - index_size] == marker
            idx_pos = data.size - index_size + 1
            sizes = Array(Int32).new(frames_in_superframe)
            total = 0_i64
            frames_in_superframe.times do
              sz = 0
              bytes_per_framesize.times do |b|
                sz |= data[idx_pos + b].to_i32 << (b * 8)
              end
              idx_pos += bytes_per_framesize
              sizes << sz
              total += sz
            end
            if total <= data.size - index_size
              frames = Array(Bytes).new(frames_in_superframe)
              pos = 0
              sizes.each do |sz|
                frames << data[pos, sz]
                pos += sz
              end
              return frames
            end
          end
        end
        [data]
      end

      def parse_frame(data : Bytes) : ParsedFrame
        raise Error.new("Empty VP9 frame") if data.empty?
        br = BitReader.new(data)

        frame_marker = br.read_bits(2)
        raise Error.new("Invalid VP9 frame marker: #{frame_marker}") unless frame_marker == 2

        profile_low = br.read_bit
        profile_high = br.read_bit
        profile = (profile_high << 1) | profile_low
        if profile == 3
          reserved = br.read_bit
          raise Error.new("Invalid VP9 profile 3 reserved bit") unless reserved == 0
        end
        if profile != 0 && profile != 2
          raise Error.new("VA-API VP9 decoder supports 8-bit Profile 0 and 10-bit Profile 2 (got profile #{profile})")
        end
        @profile = profile

        if br.read_bool # show_existing_frame
          map_idx = br.read_bits(3)
          w = @ref_widths[map_idx] > 0 ? @ref_widths[map_idx] : @width
          h = @ref_heights[map_idx] > 0 ? @ref_heights[map_idx] : @height
          return ParsedFrame.new(
            show_existing_frame: true,
            frame_to_show_map_idx: map_idx,
            keyframe: false,
            show_frame: true,
            width: w,
            height: h,
            profile: @profile,
            bit_depth: @bit_depth,
            refresh_frame_flags: 0_u8,
            color_space: @color_space,
            color_range: @color_range,
            pic_param: LibVP9::VADecPictureParameterBufferVP9.new,
            slice_param: LibVP9::VASliceParameterBufferVP9.new,
          )
        end

        frame_type = br.read_bit # 0 = key, 1 = inter
        show_frame = br.read_bool
        error_resilient_mode = br.read_bool

        intra_only = false
        reset_frame_context = 0
        refresh_frame_flags = 0xFF_u8
        ref_idx = StaticArray[0, 0, 0]
        ref_sign_bias = StaticArray[0, 0, 0]
        allow_high_precision_mv = false
        mcomp_filter_type = 0
        width = @width
        height = @height

        if frame_type == 0 # KEY_FRAME
          read_sync_code!(br)
          read_color_config!(br, profile)
          width, height = read_frame_size(br)
          skip_render_size(br)
          refresh_frame_flags = 0xFF_u8
        else
          intra_only = show_frame ? false : br.read_bool
          reset_frame_context = error_resilient_mode ? 0 : br.read_bits(2)

          if intra_only
            read_sync_code!(br)
            if profile > 0
              read_color_config!(br, profile)
            else
              @bit_depth = 8
              @subsampling_x = 1
              @subsampling_y = 1
              @color_space = Kino::Video::ColorSpace::BT601
              @color_range = Kino::Video::ColorRange::Limited
            end
            refresh_frame_flags = br.read_bits(8).to_u8
            width, height = read_frame_size(br)
            skip_render_size(br)
          else
            refresh_frame_flags = br.read_bits(8).to_u8
            3.times do |i|
              ref_idx[i] = br.read_bits(3)
              ref_sign_bias[i] = br.read_bit
            end

            found_ref = false
            3.times do |i|
              if br.read_bool
                found_ref = true
                slot = ref_idx[i]
                if @ref_widths[slot] > 0 && @ref_heights[slot] > 0
                  width = @ref_widths[slot]
                  height = @ref_heights[slot]
                end
                break
              end
            end
            unless found_ref
              width, height = read_frame_size(br)
            end
            skip_render_size(br)

            allow_high_precision_mv = br.read_bool
            is_switchable = br.read_bool
            mcomp_filter_type = is_switchable ? 4 : LITERAL_TO_INTERP_FILTER[br.read_bits(2)]
          end
        end

        @width = width
        @height = height

        if error_resilient_mode
          refresh_frame_context = false
          frame_parallel_decoding_mode = true
        else
          refresh_frame_context = br.read_bool
          frame_parallel_decoding_mode = br.read_bool
        end

        frame_context_idx = br.read_bits(2)
        if frame_type == 0 || intra_only || error_resilient_mode
          frame_context_idx = 0
          reset_persistent_state!
        end

        # Loop filter params
        filter_level = br.read_bits(6)
        sharpness_level = br.read_bits(3)
        lf_delta_enabled = br.read_bool
        if lf_delta_enabled
          if br.read_bool # lf_delta_update
            4.times do |i|
              @lf_ref_deltas[i] = br.read_signed_bits(6) if br.read_bool
            end
            2.times do |i|
              @lf_mode_deltas[i] = br.read_signed_bits(6) if br.read_bool
            end
          end
        end

        # Quantization params
        base_q_idx = br.read_bits(8)
        delta_q_y_dc = br.read_bool ? br.read_signed_bits(4) : 0
        delta_q_uv_dc = br.read_bool ? br.read_signed_bits(4) : 0
        delta_q_uv_ac = br.read_bool ? br.read_signed_bits(4) : 0
        lossless = (base_q_idx == 0 && delta_q_y_dc == 0 && delta_q_uv_dc == 0 && delta_q_uv_ac == 0)

        # Segmentation params
        segmentation_enabled = br.read_bool
        segmentation_update_map = false
        segmentation_temporal_update = false
        if segmentation_enabled
          segmentation_update_map = br.read_bool
          if segmentation_update_map
            7.times do |i|
              @seg_tree_probs[i] = br.read_bool ? br.read_bits(8).to_u8 : 255_u8
            end
            segmentation_temporal_update = br.read_bool
            3.times do |i|
              @seg_pred_probs[i] = (segmentation_temporal_update && br.read_bool) ? br.read_bits(8).to_u8 : 255_u8
            end
          end

          if br.read_bool # segmentation_update_data
            @seg_abs_delta = br.read_bool
            8.times do |seg|
              en_arr = StaticArray[false, false, false, false]
              dt_arr = StaticArray[0, 0, 0, 0]
              4.times do |lvl|
                if br.read_bool
                  en_arr[lvl] = true
                  bits = SEG_FEATURE_BITS[lvl]
                  if bits > 0
                    dt_arr[lvl] = SEG_FEATURE_SIGNED[lvl] ? br.read_signed_bits(bits) : br.read_bits(bits)
                  end
                end
              end
              @seg_feature_enabled[seg] = en_arr
              @seg_feature_data[seg] = dt_arr
            end
          end
        end

        # Tile info
        log2_tile_cols, log2_tile_rows = read_tile_info(br, width)

        # Compressed header size
        first_partition_size = br.read_bits(16)
        br.byte_align
        frame_header_length = br.byte_pos

        # Build VADecPictureParameterBufferVP9
        pic = LibVP9::VADecPictureParameterBufferVP9.new
        pic.frame_width = width.to_u16
        pic.frame_height = height.to_u16
        pic.reference_frames = @ref_surfaces

        fields = 0_u32
        fields |= (@subsampling_x & 1).to_u32
        fields |= ((@subsampling_y & 1).to_u32 << 1)
        fields |= ((frame_type & 1).to_u32 << 2)
        fields |= ((show_frame ? 1_u32 : 0_u32) << 3)
        fields |= ((error_resilient_mode ? 1_u32 : 0_u32) << 4)
        fields |= ((intra_only ? 1_u32 : 0_u32) << 5)
        fields |= ((allow_high_precision_mv ? 1_u32 : 0_u32) << 6)
        fields |= ((mcomp_filter_type & 7).to_u32 << 7)
        fields |= ((frame_parallel_decoding_mode ? 1_u32 : 0_u32) << 10)
        fields |= ((reset_frame_context & 3).to_u32 << 11)
        fields |= ((refresh_frame_context ? 1_u32 : 0_u32) << 13)
        fields |= ((frame_context_idx & 3).to_u32 << 14)
        fields |= ((segmentation_enabled ? 1_u32 : 0_u32) << 16)
        fields |= ((segmentation_temporal_update ? 1_u32 : 0_u32) << 17)
        fields |= ((segmentation_update_map ? 1_u32 : 0_u32) << 18)
        fields |= ((ref_idx[0] & 7).to_u32 << 19)
        fields |= ((ref_sign_bias[0] & 1).to_u32 << 22)
        fields |= ((ref_idx[1] & 7).to_u32 << 23)
        fields |= ((ref_sign_bias[1] & 1).to_u32 << 26)
        fields |= ((ref_idx[2] & 7).to_u32 << 27)
        fields |= ((ref_sign_bias[2] & 1).to_u32 << 30)
        fields |= ((lossless ? 1_u32 : 0_u32) << 31)
        pic.pic_fields = fields

        pic.filter_level = filter_level.to_u8
        pic.sharpness_level = sharpness_level.to_u8
        pic.log2_tile_rows = log2_tile_rows.to_u8
        pic.log2_tile_columns = log2_tile_cols.to_u8
        pic.frame_header_length_in_bytes = frame_header_length.to_u8
        pic.first_partition_size = first_partition_size.to_u16
        pic.mb_segment_tree_probs = @seg_tree_probs
        pic.segment_pred_probs = @seg_pred_probs
        pic.profile = profile.to_u8
        pic.bit_depth = @bit_depth.to_u8

        # Build VASliceParameterBufferVP9
        slice = LibVP9::VASliceParameterBufferVP9.new
        slice.slice_data_size = data.size.to_u32
        slice.slice_data_offset = 0_u32
        slice.slice_data_flag = VA_SLICE_DATA_FLAG_ALL

        seg_count = segmentation_enabled ? 8 : 1
        n_shift = filter_level >> 5
        seg_params = slice.seg_param

        seg_count.times do |seg|
          sp = LibVP9::VASegmentParameterVP9.new

          # Segment flags (ref enabled, ref frame, skip)
          sflags = 0_u16
          if segmentation_enabled
            if @seg_feature_enabled[seg][2]
              sflags |= 1_u16
              sflags |= ((@seg_feature_data[seg][2] & 3).to_u16 << 1)
            end
            if @seg_feature_enabled[seg][3]
              sflags |= (1_u16 << 3)
            end
          end
          sp.segment_flags = sflags

          # Segment filter_level[4][2]
          lvl_seg = filter_level
          if segmentation_enabled && @seg_feature_enabled[seg][1]
            lvl_seg = @seg_abs_delta ? @seg_feature_data[seg][1] : (filter_level + @seg_feature_data[seg][1])
            lvl_seg = lvl_seg.clamp(0, 63)
          end
          fl_arr = StaticArray(UInt8, 8).new(0_u8)
          if !lf_delta_enabled
            8.times { |k| fl_arr[k] = lvl_seg.to_u8 }
          else
            intra_lvl = (lvl_seg + (@lf_ref_deltas[0] << n_shift)).clamp(0, 63).to_u8
            fl_arr[0] = intra_lvl
            fl_arr[1] = intra_lvl
            (1..3).each do |ref|
              fl_arr[ref * 2] = (lvl_seg + (@lf_ref_deltas[ref] << n_shift) + (@lf_mode_deltas[0] << n_shift)).clamp(0, 63).to_u8
              fl_arr[ref * 2 + 1] = (lvl_seg + (@lf_ref_deltas[ref] << n_shift) + (@lf_mode_deltas[1] << n_shift)).clamp(0, 63).to_u8
            end
          end
          sp.filter_level = fl_arr

          # Segment quantization scales (8-bit Profile 0 or 10-bit Profile 2)
          q_idx = base_q_idx
          if segmentation_enabled && @seg_feature_enabled[seg][0]
            q_idx = @seg_abs_delta ? @seg_feature_data[seg][0] : (base_q_idx + @seg_feature_data[seg][0])
            q_idx = q_idx.clamp(0, 255)
          end
          dc_lut = @bit_depth == 10 ? DC_QLOOKUP_10.to_unsafe : DC_QLOOKUP_8.to_unsafe
          ac_lut = @bit_depth == 10 ? AC_QLOOKUP_10.to_unsafe : AC_QLOOKUP_8.to_unsafe
          sp.luma_dc_quant_scale = dc_lut[(q_idx + delta_q_y_dc).clamp(0, 255)].to_i16
          sp.luma_ac_quant_scale = ac_lut[q_idx].to_i16
          sp.chroma_dc_quant_scale = dc_lut[(q_idx + delta_q_uv_dc).clamp(0, 255)].to_i16
          sp.chroma_ac_quant_scale = ac_lut[(q_idx + delta_q_uv_ac).clamp(0, 255)].to_i16

          seg_params[seg] = sp
        end
        slice.seg_param = seg_params

        ParsedFrame.new(
          show_existing_frame: false,
          frame_to_show_map_idx: 0,
          keyframe: frame_type == 0,
          show_frame: show_frame,
          width: width,
          height: height,
          profile: @profile,
          bit_depth: @bit_depth,
          refresh_frame_flags: refresh_frame_flags,
          color_space: @color_space,
          color_range: @color_range,
          pic_param: pic,
          slice_param: slice,
        )
      end

      private def reset_persistent_state! : Nil
        @lf_ref_deltas = StaticArray[1, 0, -1, -1]
        @lf_mode_deltas = StaticArray[0, 0]
        @seg_tree_probs = StaticArray(UInt8, 7).new(255_u8)
        @seg_pred_probs = StaticArray(UInt8, 3).new(255_u8)
        @seg_abs_delta = false
        @seg_feature_enabled = StaticArray(StaticArray(Bool, 4), 8).new(StaticArray[false, false, false, false])
        @seg_feature_data = StaticArray(StaticArray(Int32, 4), 8).new(StaticArray[0, 0, 0, 0])
      end

      private def read_sync_code!(br : BitReader) : Nil
        b0 = br.read_bits(8)
        b1 = br.read_bits(8)
        b2 = br.read_bits(8)
        unless b0 == 0x49 && b1 == 0x83 && b2 == 0x42
          raise Error.new("Invalid VP9 sync code: #{b0.to_s(16)} #{b1.to_s(16)} #{b2.to_s(16)}")
        end
      end

      private def read_color_config!(br : BitReader, profile : Int32) : Nil
        @bit_depth = if profile >= 2
                       br.read_bool ? 12 : 10
                     else
                       8
                     end
        if @bit_depth != 8 && @bit_depth != 10
          raise Error.new("VA-API VP9 decoder supports 8-bit and 10-bit 4:2:0 (got #{@bit_depth}-bit)")
        end
        cs = br.read_bits(3)
        @color_space = case cs
                       when 2       then Kino::Video::ColorSpace::BT709
                       when 5       then Kino::Video::ColorSpace::BT2020
                       when 1, 3, 4 then Kino::Video::ColorSpace::BT601
                       else              @height >= 720 ? Kino::Video::ColorSpace::BT709 : Kino::Video::ColorSpace::BT601
                       end
        if cs != 7 # non-RGB
          @color_range = br.read_bool ? Kino::Video::ColorRange::Full : Kino::Video::ColorRange::Limited
          if profile == 1 || profile == 3
            @subsampling_x = br.read_bit
            @subsampling_y = br.read_bit
            br.read_bit # reserved_zero
          else
            @subsampling_x = 1
            @subsampling_y = 1
          end
        else
          @color_range = Kino::Video::ColorRange::Full
          @subsampling_x = 0
          @subsampling_y = 0
          br.read_bit if profile == 1 || profile == 3
        end
      end

      private def read_frame_size(br : BitReader) : {Int32, Int32}
        w = br.read_bits(16) + 1
        h = br.read_bits(16) + 1
        {w, h}
      end

      private def skip_render_size(br : BitReader) : Nil
        if br.read_bool
          br.read_bits(16)
          br.read_bits(16)
        end
      end

      private def read_tile_info(br : BitReader, width : Int32) : {Int32, Int32}
        sb64_cols = (width + 63) >> 6
        min_log2 = 0
        while (64 << min_log2) < sb64_cols
          min_log2 += 1
        end
        max_log2 = 0
        while (sb64_cols >> (max_log2 + 1)) >= 4
          max_log2 += 1
        end

        tile_cols_log2 = min_log2
        while tile_cols_log2 < max_log2
          break unless br.read_bool
          tile_cols_log2 += 1
        end

        tile_rows_log2 = br.read_bit
        if tile_rows_log2 != 0
          tile_rows_log2 += br.read_bit
        end
        {tile_cols_log2, tile_rows_log2}
      end
    end
  end
{% end %}
