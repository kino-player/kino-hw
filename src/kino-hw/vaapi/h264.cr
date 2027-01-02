{% if flag?(:linux) %}
  module Kino::HW::VAAPI
    # H.264 VA-API C ABI structures matching <va/va.h> (libva 1.x/2.x).
    lib LibH264
      struct VAPictureH264
        picture_id : UInt32
        frame_idx : UInt32
        flags : UInt32
        top_field_order_cnt : Int32
        bottom_field_order_cnt : Int32
        va_reserved : StaticArray(UInt32, 4)
      end

      struct VAPictureParameterBufferH264
        curr_pic : VAPictureH264
        reference_frames : StaticArray(VAPictureH264, 16)
        picture_width_in_mbs_minus1 : UInt16
        picture_height_in_mbs_minus1 : UInt16
        bit_depth_luma_minus8 : UInt8
        bit_depth_chroma_minus8 : UInt8
        num_ref_frames : UInt8
        _pad0 : UInt8
        seq_fields : UInt32
        num_slice_groups_minus1 : UInt8
        slice_group_map_type : UInt8
        slice_group_change_rate_minus1 : UInt16
        pic_init_qp_minus26 : Int8
        pic_init_qs_minus26 : Int8
        chroma_qp_index_offset : Int8
        second_chroma_qp_index_offset : Int8
        pic_fields : UInt32
        frame_num : UInt16
        _pad1 : UInt16
        va_reserved : StaticArray(UInt32, 8)
      end

      struct VAIQMatrixBufferH264
        scaling_list_4x4 : StaticArray(StaticArray(UInt8, 16), 6)
        scaling_list_8x8 : StaticArray(StaticArray(UInt8, 64), 2)
        va_reserved : StaticArray(UInt32, 4)
      end

      struct VASliceParameterBufferH264
        slice_data_size : UInt32
        slice_data_offset : UInt32
        slice_data_flag : UInt32
        slice_data_bit_offset : UInt16
        first_mb_in_slice : UInt16
        slice_type : UInt8
        direct_spatial_mv_pred_flag : UInt8
        num_ref_idx_l0_active_minus1 : UInt8
        num_ref_idx_l1_active_minus1 : UInt8
        cabac_init_idc : UInt8
        slice_qp_delta : Int8
        disable_deblocking_filter_idc : UInt8
        slice_alpha_c0_offset_div2 : Int8
        slice_beta_offset_div2 : Int8
        _pad0 : StaticArray(UInt8, 3)
        ref_pic_list0 : StaticArray(VAPictureH264, 32)
        ref_pic_list1 : StaticArray(VAPictureH264, 32)
        luma_log2_weight_denom : UInt8
        chroma_log2_weight_denom : UInt8
        luma_weight_l0_flag : UInt8
        _pad1 : UInt8
        luma_weight_l0 : StaticArray(Int16, 32)
        luma_offset_l0 : StaticArray(Int16, 32)
        chroma_weight_l0_flag : UInt8
        _pad2 : UInt8
        chroma_weight_l0 : StaticArray(StaticArray(Int16, 2), 32)
        chroma_offset_l0 : StaticArray(StaticArray(Int16, 2), 32)
        luma_weight_l1_flag : UInt8
        _pad3 : UInt8
        luma_weight_l1 : StaticArray(Int16, 32)
        luma_offset_l1 : StaticArray(Int16, 32)
        chroma_weight_l1_flag : UInt8
        _pad4 : UInt8
        chroma_weight_l1 : StaticArray(StaticArray(Int16, 2), 32)
        chroma_offset_l1 : StaticArray(StaticArray(Int16, 2), 32)
        _pad5 : UInt16
        va_reserved : StaticArray(UInt32, 4)
      end
    end

    VA_PICTURE_H264_INVALID              = 0x00000001_u32
    VA_PICTURE_H264_TOP_FIELD            = 0x00000002_u32
    VA_PICTURE_H264_BOTTOM_FIELD         = 0x00000004_u32
    VA_PICTURE_H264_SHORT_TERM_REFERENCE = 0x00000008_u32
    VA_PICTURE_H264_LONG_TERM_REFERENCE  = 0x00000010_u32

    # Self-contained H.264/AVC SPS, PPS, slice header parser, lightweight DPB
    # (short-term & long-term refs, POC types 0/1/2, RefPicList0/1, MMCO), and
    # VA-API parameter buffer builder supporting Baseline, Main, and High profiles
    # (including CABAC, 8x8 transform, custom scaling lists, weighted pred, and B-frames).
    class H264Context
      # Zigzag scan order -> raster index (ITU-T H.264 Table 8-13 & Table 8-14)
      private ZIGZAG_4X4 = StaticArray[
        0, 1, 4, 8, 5, 2, 3, 6, 9, 12, 13, 10, 7, 11, 14, 15,
      ]

      private ZIGZAG_8X8 = StaticArray[
        0, 1, 8, 16, 9, 2, 3, 10,
        17, 24, 32, 25, 18, 11, 4, 5,
        12, 19, 26, 33, 40, 48, 41, 34,
        27, 20, 13, 6, 7, 14, 21, 28,
        35, 42, 49, 56, 57, 50, 43, 36,
        29, 22, 15, 23, 30, 37, 44, 51,
        58, 59, 52, 45, 38, 31, 39, 46,
        53, 60, 61, 54, 47, 55, 62, 63,
      ]

      # Default 4x4 scaling lists in zigzag scan order (Table 7-3)
      private DEFAULT_4X4_INTRA = StaticArray[
        6_u8, 13_u8, 13_u8, 20_u8, 20_u8, 20_u8, 28_u8, 28_u8,
        28_u8, 28_u8, 32_u8, 32_u8, 32_u8, 37_u8, 37_u8, 42_u8,
      ]

      private DEFAULT_4X4_INTER = StaticArray[
        10_u8, 14_u8, 14_u8, 20_u8, 20_u8, 20_u8, 24_u8, 24_u8,
        24_u8, 24_u8, 27_u8, 27_u8, 27_u8, 30_u8, 30_u8, 34_u8,
      ]

      # Default 8x8 scaling lists in zigzag scan order (Table 7-4)
      private DEFAULT_8X8_INTRA = StaticArray[
        6_u8, 10_u8, 10_u8, 13_u8, 11_u8, 13_u8, 16_u8, 16_u8,
        16_u8, 16_u8, 18_u8, 18_u8, 18_u8, 18_u8, 18_u8, 23_u8,
        23_u8, 23_u8, 23_u8, 23_u8, 23_u8, 25_u8, 25_u8, 25_u8,
        25_u8, 25_u8, 25_u8, 25_u8, 27_u8, 27_u8, 27_u8, 27_u8,
        27_u8, 27_u8, 27_u8, 27_u8, 29_u8, 29_u8, 29_u8, 29_u8,
        29_u8, 29_u8, 29_u8, 31_u8, 31_u8, 31_u8, 31_u8, 31_u8,
        31_u8, 33_u8, 33_u8, 33_u8, 33_u8, 33_u8, 36_u8, 36_u8,
        36_u8, 36_u8, 38_u8, 38_u8, 38_u8, 40_u8, 40_u8, 42_u8,
      ]

      private DEFAULT_8X8_INTER = StaticArray[
        9_u8, 13_u8, 13_u8, 15_u8, 13_u8, 15_u8, 17_u8, 17_u8,
        17_u8, 17_u8, 19_u8, 19_u8, 19_u8, 19_u8, 19_u8, 21_u8,
        21_u8, 21_u8, 21_u8, 21_u8, 21_u8, 22_u8, 22_u8, 22_u8,
        22_u8, 22_u8, 22_u8, 22_u8, 24_u8, 24_u8, 24_u8, 24_u8,
        24_u8, 24_u8, 24_u8, 24_u8, 25_u8, 25_u8, 25_u8, 25_u8,
        25_u8, 25_u8, 25_u8, 27_u8, 27_u8, 27_u8, 27_u8, 27_u8,
        27_u8, 28_u8, 28_u8, 28_u8, 28_u8, 28_u8, 30_u8, 30_u8,
        30_u8, 30_u8, 32_u8, 32_u8, 32_u8, 33_u8, 33_u8, 35_u8,
      ]

      private FLAT_4X4 = StaticArray(UInt8, 16).new(16_u8)
      private FLAT_8X8 = StaticArray(UInt8, 64).new(16_u8)

      struct SPS
        property sps_id : Int32 = 0
        property profile_idc : Int32 = 66
        property level_idc : Int32 = 30
        property chroma_format_idc : Int32 = 1
        property separate_colour_plane_flag : Bool = false
        property bit_depth_luma_minus8 : Int32 = 0
        property bit_depth_chroma_minus8 : Int32 = 0
        property seq_scaling_matrix_present : Bool = false
        property scaling_list_4x4 : StaticArray(StaticArray(UInt8, 16), 6) = StaticArray(StaticArray(UInt8, 16), 6).new(FLAT_4X4)
        property scaling_list_8x8 : StaticArray(StaticArray(UInt8, 64), 2) = StaticArray(StaticArray(UInt8, 64), 2).new(FLAT_8X8)
        property log2_max_frame_num_minus4 : Int32 = 0
        property pic_order_cnt_type : Int32 = 0
        property log2_max_pic_order_cnt_lsb_minus4 : Int32 = 0
        property delta_pic_order_always_zero_flag : Bool = false
        property offset_for_non_ref_pic : Int32 = 0
        property offset_for_top_to_bottom_field : Int32 = 0
        property offset_for_ref_frame : Array(Int32) = [] of Int32
        property max_num_ref_frames : Int32 = 1
        property gaps_in_frame_num_value_allowed_flag : Bool = false
        property pic_width_in_mbs_minus1 : Int32 = 0
        property pic_height_in_map_units_minus1 : Int32 = 0
        property frame_mbs_only_flag : Bool = true
        property mb_adaptive_frame_field_flag : Bool = false
        property direct_8x8_inference_flag : Bool = true
        property crop_left : Int32 = 0
        property crop_right : Int32 = 0
        property crop_top : Int32 = 0
        property crop_bottom : Int32 = 0
        property video_full_range_flag : Bool = false
        property matrix_coefficients : Int32 = 2

        def color_space : Kino::Video::ColorSpace
          case @matrix_coefficients
          when 1    then Kino::Video::ColorSpace::BT709
          when 9    then Kino::Video::ColorSpace::BT2020
          when 5, 6 then Kino::Video::ColorSpace::BT601
          else           display_height >= 720 ? Kino::Video::ColorSpace::BT709 : Kino::Video::ColorSpace::BT601
          end
        end

        def color_range : Kino::Video::ColorRange
          @video_full_range_flag ? Kino::Video::ColorRange::Full : Kino::Video::ColorRange::Limited
        end

        def coded_width : Int32
          (@pic_width_in_mbs_minus1 + 1) * 16
        end

        def coded_height : Int32
          (2 - (@frame_mbs_only_flag ? 1 : 0)) * (@pic_height_in_map_units_minus1 + 1) * 16
        end

        def height_in_mbs_minus1 : Int32
          (2 - (@frame_mbs_only_flag ? 1 : 0)) * (@pic_height_in_map_units_minus1 + 1) - 1
        end

        def crop_unit_x : Int32
          (@chroma_format_idc == 0 || @separate_colour_plane_flag) ? 1 : (@chroma_format_idc == 3 ? 1 : 2)
        end

        def crop_unit_y : Int32
          base = (@chroma_format_idc == 0 || @separate_colour_plane_flag) ? 1 : (@chroma_format_idc == 1 ? 2 : 1)
          base * (2 - (@frame_mbs_only_flag ? 1 : 0))
        end

        def display_width : Int32
          coded_width - (@crop_left + @crop_right) * crop_unit_x
        end

        def display_height : Int32
          coded_height - (@crop_top + @crop_bottom) * crop_unit_y
        end

        def crop_left_px : Int32
          @crop_left * crop_unit_x
        end

        def crop_top_px : Int32
          @crop_top * crop_unit_y
        end
      end

      struct PPS
        property pps_id : Int32 = 0
        property sps_id : Int32 = 0
        property entropy_coding_mode_flag : Bool = false
        property pic_order_present_flag : Bool = false
        property num_slice_groups_minus1 : Int32 = 0
        property num_ref_idx_l0_default_active_minus1 : Int32 = 0
        property num_ref_idx_l1_default_active_minus1 : Int32 = 0
        property weighted_pred_flag : Bool = false
        property weighted_bipred_idc : Int32 = 0
        property pic_init_qp_minus26 : Int32 = 0
        property pic_init_qs_minus26 : Int32 = 0
        property chroma_qp_index_offset : Int32 = 0
        property second_chroma_qp_index_offset : Int32 = 0
        property deblocking_filter_control_present_flag : Bool = false
        property constrained_intra_pred_flag : Bool = false
        property redundant_pic_cnt_present_flag : Bool = false
        property transform_8x8_mode_flag : Bool = false
        property pic_scaling_matrix_present : Bool = false
        property scaling_list_4x4 : StaticArray(StaticArray(UInt8, 16), 6) = StaticArray(StaticArray(UInt8, 16), 6).new(FLAT_4X4)
        property scaling_list_8x8 : StaticArray(StaticArray(UInt8, 64), 2) = StaticArray(StaticArray(UInt8, 64), 2).new(FLAT_8X8)
      end

      record RefPicModOp, op : Int32, val : Int32
      record MmcoOp, op : Int32, arg1 : Int32, arg2 : Int32

      struct ParsedSlice
        property nal_ref_idc : Int32 = 0
        property nal_unit_type : Int32 = 0
        property raw_nal : Bytes = Bytes.empty
        property slice_data_bit_offset : Int32 = 0
        property first_mb_in_slice : Int32 = 0
        property slice_type : Int32 = 2
        property pps_id : Int32 = 0
        property frame_num : Int32 = 0
        property field_pic_flag : Bool = false
        property bottom_field_flag : Bool = false
        property idr_pic_id : Int32 = 0
        property pic_order_cnt_lsb : Int32 = 0
        property delta_pic_order_cnt_bottom : Int32 = 0
        property delta_pic_order_cnt_0 : Int32 = 0
        property delta_pic_order_cnt_1 : Int32 = 0
        property direct_spatial_mv_pred_flag : Bool = true
        property num_ref_idx_l0_active_minus1 : Int32 = 0
        property num_ref_idx_l1_active_minus1 : Int32 = 0
        property ref_mod_l0 : Array(RefPicModOp) = [] of RefPicModOp
        property ref_mod_l1 : Array(RefPicModOp) = [] of RefPicModOp
        property luma_log2_weight_denom : Int32 = 0
        property chroma_log2_weight_denom : Int32 = 0
        property luma_weight_l0_flag : Bool = false
        property chroma_weight_l0_flag : Bool = false
        property luma_weight_l0 : StaticArray(Int16, 32) = StaticArray(Int16, 32).new(1_i16)
        property luma_offset_l0 : StaticArray(Int16, 32) = StaticArray(Int16, 32).new(0_i16)
        property chroma_weight_l0 : StaticArray(StaticArray(Int16, 2), 32) = StaticArray(StaticArray(Int16, 2), 32).new(StaticArray[1_i16, 1_i16])
        property chroma_offset_l0 : StaticArray(StaticArray(Int16, 2), 32) = StaticArray(StaticArray(Int16, 2), 32).new(StaticArray[0_i16, 0_i16])
        property luma_weight_l1_flag : Bool = false
        property chroma_weight_l1_flag : Bool = false
        property luma_weight_l1 : StaticArray(Int16, 32) = StaticArray(Int16, 32).new(1_i16)
        property luma_offset_l1 : StaticArray(Int16, 32) = StaticArray(Int16, 32).new(0_i16)
        property chroma_weight_l1 : StaticArray(StaticArray(Int16, 2), 32) = StaticArray(StaticArray(Int16, 2), 32).new(StaticArray[1_i16, 1_i16])
        property chroma_offset_l1 : StaticArray(StaticArray(Int16, 2), 32) = StaticArray(StaticArray(Int16, 2), 32).new(StaticArray[0_i16, 0_i16])
        property no_output_of_prior_pics : Bool = false
        property long_term_reference_flag : Bool = false
        property adaptive_ref_pic_marking : Bool = false
        property mmco_ops : Array(MmcoOp) = [] of MmcoOp
        property cabac_init_idc : Int32 = 0
        property slice_qp_delta : Int32 = 0
        property disable_deblocking_filter_idc : Int32 = 0
        property slice_alpha_c0_offset_div2 : Int32 = 0
        property slice_beta_offset_div2 : Int32 = 0

        def idr? : Bool
          @nal_unit_type == 5
        end
      end

      class DPBEntry
        property surface_id : UInt32
        property frame_num : Int32
        property frame_num_wrap : Int32 = 0
        property pic_num : Int32 = 0
        property long_term : Bool = false
        property long_term_frame_idx : Int32 = 0
        property top_poc : Int32
        property bottom_poc : Int32

        def initialize(@surface_id, @frame_num, @top_poc, @bottom_poc, @long_term = false, @long_term_frame_idx = 0)
          @pic_num = @frame_num
        end

        def to_va_picture : LibH264::VAPictureH264
          pic = LibH264::VAPictureH264.new
          pic.picture_id = @surface_id
          pic.frame_idx = (@long_term ? @long_term_frame_idx : @frame_num).to_u32
          pic.flags = @long_term ? VA_PICTURE_H264_LONG_TERM_REFERENCE : VA_PICTURE_H264_SHORT_TERM_REFERENCE
          pic.top_field_order_cnt = @top_poc
          pic.bottom_field_order_cnt = @bottom_poc
          pic
        end
      end

      struct PreparedPicture
        getter sps : SPS
        getter pps : PPS
        getter keyframe : Bool
        getter pic_param : LibH264::VAPictureParameterBufferH264
        getter iq_matrix : LibH264::VAIQMatrixBufferH264
        getter slice_params : Array(LibH264::VASliceParameterBufferH264)
        getter slice_nals : Array(Bytes)
        getter primary_slice : ParsedSlice
        getter top_poc : Int32
        getter bottom_poc : Int32

        def initialize(
          @sps,
          @pps,
          @keyframe,
          @pic_param,
          @iq_matrix,
          @slice_params,
          @slice_nals,
          @primary_slice,
          @top_poc,
          @bottom_poc,
        )
        end
      end

      private class BitReader
        @data : Bytes
        @bit_pos : Int32 = 0

        def initialize(@data : Bytes)
        end

        getter bit_pos : Int32

        def remaining_bits : Int32
          @data.size * 8 - @bit_pos
        end

        def more_rbsp_data? : Bool
          return false if @bit_pos >= @data.size * 8
          # Find the trailing rbsp_stop_one_bit (last '1' bit in RBSP).
          last_byte = @data.size - 1
          while last_byte >= 0 && @data[last_byte] == 0_u8
            last_byte -= 1
          end
          return false if last_byte < 0
          b = @data[last_byte]
          tz = 0
          while tz < 8 && ((b >> tz) & 1_u8) == 0_u8
            tz += 1
          end
          stop_bit_pos = last_byte * 8 + (7 - tz)
          @bit_pos < stop_bit_pos
        end

        def read_bit : Int32
          byte_idx = @bit_pos >> 3
          raise Error.new("Unexpected end of H.264 RBSP") if byte_idx >= @data.size
          bit = (@data[byte_idx].to_i32 >> (7 - (@bit_pos & 7))) & 1
          @bit_pos += 1
          bit
        end

        def read_bool : Bool
          read_bit == 1
        end

        def read_bits(n : Int32) : Int32
          val = 0
          n.times { val = (val << 1) | read_bit }
          val
        end

        def read_ue : Int32
          zeros = 0
          while read_bit == 0
            zeros += 1
            raise Error.new("Invalid Exp-Golomb code") if zeros > 31
          end
          zeros == 0 ? 0 : ((1 << zeros) - 1 + read_bits(zeros))
        end

        def read_se : Int32
          code = read_ue
          (code & 1) == 1 ? ((code + 1) >> 1) : -(code >> 1)
        end
      end

      getter nal_length_size : Int32 = 4
      getter sps_map = Hash(Int32, SPS).new
      getter pps_map = Hash(Int32, PPS).new
      getter dpb = Array(DPBEntry).new

      @prev_poc_msb : Int32 = 0
      @prev_poc_lsb : Int32 = 0
      @prev_frame_num : Int32 = 0
      @prev_frame_num_offset : Int32 = 0
      @max_long_term_frame_idx : Int32 = -1

      def self.invalid_va_pic : LibH264::VAPictureH264
        pic = LibH264::VAPictureH264.new
        pic.picture_id = VA_INVALID_ID
        pic.flags = VA_PICTURE_H264_INVALID
        pic
      end

      def self.strip_emulation_prevention(src : Bytes) : Bytes
        dst = IO::Memory.new(src.size)
        zeros = 0
        src.each do |b|
          if zeros == 2 && b == 0x03_u8
            zeros = 0
            next
          end
          dst.write_byte(b)
          zeros = b == 0x00_u8 ? zeros + 1 : 0
        end
        dst.to_slice
      end

      def load_avcc(avcc : Bytes) : Nil
        return if avcc.size < 7
        be = IO::ByteFormat::BigEndian
        @nal_length_size = (avcc[4] & 0x03_u8).to_i32 + 1
        pos = 5
        num_sps = (avcc[pos] & 0x1F_u8).to_i32
        pos += 1
        num_sps.times do
          break if pos + 2 > avcc.size
          len = be.decode(UInt16, avcc[pos, 2]).to_i32
          pos += 2
          break if pos + len > avcc.size
          parse_sps(avcc[pos, len])
          pos += len
        end
        return if pos >= avcc.size
        num_pps = avcc[pos].to_i32
        pos += 1
        num_pps.times do
          break if pos + 2 > avcc.size
          len = be.decode(UInt16, avcc[pos, 2]).to_i32
          pos += 2
          break if pos + len > avcc.size
          parse_pps(avcc[pos, len])
          pos += len
        end
      end

      def active_sps : SPS?
        @sps_map.values.first?
      end

      def reset_dpb : Nil
        @dpb.clear
        @prev_poc_msb = 0
        @prev_poc_lsb = 0
        @prev_frame_num = 0
        @prev_frame_num_offset = 0
        @max_long_term_frame_idx = -1
      end

      def pick_free_surface(pool : Array(UInt32)) : UInt32
        pool.each do |surf|
          return surf unless @dpb.any? { |e| e.surface_id == surf }
        end
        raise Error.new("VA-API H.264 surface pool exhausted (pool size #{pool.size}, dpb #{@dpb.size})")
      end

      def extract_nals(sample : Bytes) : Array(Bytes)
        nals = [] of Bytes
        pos = 0
        while pos + @nal_length_size <= sample.size
          len = 0
          @nal_length_size.times { |i| len = (len << 8) | sample[pos + i].to_i32 }
          pos += @nal_length_size
          break if len <= 0 || pos + len > sample.size
          nals << sample[pos, len]
          pos += len
        end
        nals
      end

      def parse_sps(nal : Bytes) : SPS
        raise Error.new("Truncated H.264 SPS NAL") if nal.size < 4
        rbsp = self.class.strip_emulation_prevention(nal[1..])
        br = BitReader.new(rbsp)

        sps = SPS.new
        sps.profile_idc = br.read_bits(8)
        _constraints = br.read_bits(8)
        sps.level_idc = br.read_bits(8)
        sps.sps_id = br.read_ue

        if {100, 110, 122, 244, 44, 83, 86, 118, 128, 138, 139, 134, 135}.includes?(sps.profile_idc)
          sps.chroma_format_idc = br.read_ue
          sps.separate_colour_plane_flag = br.read_bool if sps.chroma_format_idc == 3
          sps.bit_depth_luma_minus8 = br.read_ue
          sps.bit_depth_chroma_minus8 = br.read_ue
          _qpprime_bypass = br.read_bit
          sps.seq_scaling_matrix_present = br.read_bool
          if sps.seq_scaling_matrix_present
            s4, s8 = parse_scaling_matrices(br, sps.chroma_format_idc, nil, nil)
            sps.scaling_list_4x4 = s4
            sps.scaling_list_8x8 = s8
          end
        end

        sps.log2_max_frame_num_minus4 = br.read_ue
        sps.pic_order_cnt_type = br.read_ue
        if sps.pic_order_cnt_type == 0
          sps.log2_max_pic_order_cnt_lsb_minus4 = br.read_ue
        elsif sps.pic_order_cnt_type == 1
          sps.delta_pic_order_always_zero_flag = br.read_bool
          sps.offset_for_non_ref_pic = br.read_se
          sps.offset_for_top_to_bottom_field = br.read_se
          n_ref = br.read_ue
          offsets = Array(Int32).new(n_ref)
          n_ref.times { offsets << br.read_se }
          sps.offset_for_ref_frame = offsets
        end

        sps.max_num_ref_frames = br.read_ue
        sps.gaps_in_frame_num_value_allowed_flag = br.read_bool
        sps.pic_width_in_mbs_minus1 = br.read_ue
        sps.pic_height_in_map_units_minus1 = br.read_ue
        sps.frame_mbs_only_flag = br.read_bool
        sps.mb_adaptive_frame_field_flag = br.read_bool unless sps.frame_mbs_only_flag
        sps.direct_8x8_inference_flag = br.read_bool

        if br.read_bool # frame_cropping_flag
          sps.crop_left = br.read_ue
          sps.crop_right = br.read_ue
          sps.crop_top = br.read_ue
          sps.crop_bottom = br.read_ue
        end

        if br.remaining_bits > 0 && br.read_bool   # vui_parameters_present_flag
          if br.remaining_bits > 0 && br.read_bool # aspect_ratio_info_present_flag
            idc = br.read_bits(8)
            br.read_bits(32) if idc == 255
          end
          br.read_bit if br.remaining_bits > 0 && br.read_bool # overscan_info_present_flag
          if br.remaining_bits > 0 && br.read_bool             # video_signal_type_present_flag
            br.read_bits(3)                                    # video_format
            sps.video_full_range_flag = br.read_bool
            if br.remaining_bits > 0 && br.read_bool # colour_description_present_flag
              br.read_bits(16)                       # colour_primaries + transfer_characteristics
              sps.matrix_coefficients = br.read_bits(8)
            end
          end
        end

        @sps_map[sps.sps_id] = sps
        sps
      end

      def parse_pps(nal : Bytes) : PPS
        raise Error.new("Truncated H.264 PPS NAL") if nal.size < 2
        rbsp = self.class.strip_emulation_prevention(nal[1..])
        br = BitReader.new(rbsp)

        pps = PPS.new
        pps.pps_id = br.read_ue
        pps.sps_id = br.read_ue
        pps.entropy_coding_mode_flag = br.read_bool
        pps.pic_order_present_flag = br.read_bool
        pps.num_slice_groups_minus1 = br.read_ue
        if pps.num_slice_groups_minus1 > 0
          raise Error.new("H.264 FMO (num_slice_groups > 1) is not supported by VA-API")
        end
        pps.num_ref_idx_l0_default_active_minus1 = br.read_ue
        pps.num_ref_idx_l1_default_active_minus1 = br.read_ue
        pps.weighted_pred_flag = br.read_bool
        pps.weighted_bipred_idc = br.read_bits(2)
        pps.pic_init_qp_minus26 = br.read_se
        pps.pic_init_qs_minus26 = br.read_se
        pps.chroma_qp_index_offset = br.read_se
        pps.second_chroma_qp_index_offset = pps.chroma_qp_index_offset
        pps.deblocking_filter_control_present_flag = br.read_bool
        pps.constrained_intra_pred_flag = br.read_bool
        pps.redundant_pic_cnt_present_flag = br.read_bool

        sps = @sps_map[pps.sps_id]?
        if sps && sps.seq_scaling_matrix_present
          pps.scaling_list_4x4 = sps.scaling_list_4x4
          pps.scaling_list_8x8 = sps.scaling_list_8x8
        end

        if br.more_rbsp_data?
          pps.transform_8x8_mode_flag = br.read_bool
          pps.pic_scaling_matrix_present = br.read_bool
          if pps.pic_scaling_matrix_present
            chroma_idc = sps ? sps.chroma_format_idc : 1
            base4 = (sps && sps.seq_scaling_matrix_present) ? sps.scaling_list_4x4 : nil
            base8 = (sps && sps.seq_scaling_matrix_present) ? sps.scaling_list_8x8 : nil
            s4, s8 = parse_scaling_matrices(br, chroma_idc, base4, base8, pps.transform_8x8_mode_flag)
            pps.scaling_list_4x4 = s4
            pps.scaling_list_8x8 = s8
          end
          pps.second_chroma_qp_index_offset = br.read_se if br.more_rbsp_data?
        end

        @pps_map[pps.pps_id] = pps
        pps
      end

      def parse_slice(nal : Bytes) : ParsedSlice
        raise Error.new("Truncated H.264 slice NAL") if nal.size < 2
        header_byte = nal[0]
        nal_ref_idc = ((header_byte >> 5) & 0x03_u8).to_i32
        nal_unit_type = (header_byte & 0x1F_u8).to_i32

        rbsp = self.class.strip_emulation_prevention(nal[1..])
        br = BitReader.new(rbsp)

        sl = ParsedSlice.new
        sl.nal_ref_idc = nal_ref_idc
        sl.nal_unit_type = nal_unit_type
        sl.raw_nal = nal
        sl.first_mb_in_slice = br.read_ue
        sl.slice_type = br.read_ue % 5
        sl.pps_id = br.read_ue

        pps = @pps_map[sl.pps_id]? || raise Error.new("Unknown H.264 PPS id #{sl.pps_id}")
        sps = @sps_map[pps.sps_id]? || raise Error.new("Unknown H.264 SPS id #{pps.sps_id}")

        br.read_bits(2) if sps.separate_colour_plane_flag
        sl.frame_num = br.read_bits(sps.log2_max_frame_num_minus4 + 4)

        unless sps.frame_mbs_only_flag
          sl.field_pic_flag = br.read_bool
          sl.bottom_field_flag = br.read_bool if sl.field_pic_flag
        end

        sl.idr_pic_id = br.read_ue if nal_unit_type == 5

        if sps.pic_order_cnt_type == 0
          sl.pic_order_cnt_lsb = br.read_bits(sps.log2_max_pic_order_cnt_lsb_minus4 + 4)
          if pps.pic_order_present_flag && !sl.field_pic_flag
            sl.delta_pic_order_cnt_bottom = br.read_se
          end
        elsif sps.pic_order_cnt_type == 1 && !sps.delta_pic_order_always_zero_flag
          sl.delta_pic_order_cnt_0 = br.read_se
          if pps.pic_order_present_flag && !sl.field_pic_flag
            sl.delta_pic_order_cnt_1 = br.read_se
          end
        end

        br.read_ue if pps.redundant_pic_cnt_present_flag

        is_p = sl.slice_type == 0 || sl.slice_type == 3
        is_b = sl.slice_type == 1
        is_i = sl.slice_type == 2 || sl.slice_type == 4

        sl.direct_spatial_mv_pred_flag = br.read_bool if is_b

        sl.num_ref_idx_l0_active_minus1 = pps.num_ref_idx_l0_default_active_minus1
        sl.num_ref_idx_l1_active_minus1 = pps.num_ref_idx_l1_default_active_minus1
        if is_p || is_b
          if br.read_bool # num_ref_idx_active_override_flag
            sl.num_ref_idx_l0_active_minus1 = br.read_ue
            sl.num_ref_idx_l1_active_minus1 = br.read_ue if is_b
          end
        end

        # ref_pic_list_modification
        if !is_i
          if br.read_bool # ref_pic_list_modification_flag_l0
            sl.ref_mod_l0 = read_ref_pic_list_mod(br)
          end
        end
        if is_b
          if br.read_bool # ref_pic_list_modification_flag_l1
            sl.ref_mod_l1 = read_ref_pic_list_mod(br)
          end
        end

        # pred_weight_table
        if (pps.weighted_pred_flag && is_p) || (pps.weighted_bipred_idc == 1 && is_b)
          sl = read_pred_weight_table(br, sl, sps, is_b)
        end

        # dec_ref_pic_marking
        if nal_ref_idc != 0
          if nal_unit_type == 5
            sl.no_output_of_prior_pics = br.read_bool
            sl.long_term_reference_flag = br.read_bool
          else
            sl.adaptive_ref_pic_marking = br.read_bool
            if sl.adaptive_ref_pic_marking
              ops = [] of MmcoOp
              loop do
                op = br.read_ue
                break if op == 0
                case op
                when 1, 2, 4, 6
                  ops << MmcoOp.new(op, br.read_ue, 0)
                when 3
                  ops << MmcoOp.new(op, br.read_ue, br.read_ue)
                when 5
                  ops << MmcoOp.new(op, 0, 0)
                else
                  break
                end
              end
              sl.mmco_ops = ops
            end
          end
        end

        sl.cabac_init_idc = br.read_ue if pps.entropy_coding_mode_flag && !is_i
        sl.slice_qp_delta = br.read_se
        if sl.slice_type == 3 || sl.slice_type == 4
          br.read_bit if sl.slice_type == 3
          br.read_se
        end

        if pps.deblocking_filter_control_present_flag
          sl.disable_deblocking_filter_idc = br.read_ue
          if sl.disable_deblocking_filter_idc != 1
            sl.slice_alpha_c0_offset_div2 = br.read_se
            sl.slice_beta_offset_div2 = br.read_se
          end
        end

        sl.slice_data_bit_offset = 8 + br.bit_pos
        sl
      end

      # Prepares VA-API Picture, IQ Matrix, and Slice parameter buffers for an access
      # unit's slice NALs using the given target VASurfaceID.
      def prepare_picture(slice_nals : Array(Bytes), target_surface : UInt32) : PreparedPicture
        slices = slice_nals.map { |nal| parse_slice(nal) }
        first = slices.first
        pps = @pps_map[first.pps_id]? || raise Error.new("Missing PPS #{first.pps_id}")
        sps = @sps_map[pps.sps_id]? || raise Error.new("Missing SPS #{pps.sps_id}")

        if first.idr?
          reset_dpb
        end

        top_poc, bottom_poc = compute_poc(sps, first)
        update_frame_num_wraps(sps, first.frame_num)

        # Build VAPictureParameterBufferH264
        pic = LibH264::VAPictureParameterBufferH264.new
        curr = LibH264::VAPictureH264.new
        curr.picture_id = target_surface
        curr.frame_idx = first.frame_num.to_u32
        curr.flags = if first.field_pic_flag
                       first.bottom_field_flag ? VA_PICTURE_H264_BOTTOM_FIELD : VA_PICTURE_H264_TOP_FIELD
                     else
                       0_u32
                     end
        curr.flags |= VA_PICTURE_H264_SHORT_TERM_REFERENCE if first.nal_ref_idc != 0
        curr.top_field_order_cnt = top_poc
        curr.bottom_field_order_cnt = bottom_poc
        pic.curr_pic = curr

        refs = StaticArray(LibH264::VAPictureH264, 16).new(self.class.invalid_va_pic)
        @dpb.each_with_index do |entry, i|
          break if i >= 16
          refs[i] = entry.to_va_picture
        end
        pic.reference_frames = refs

        pic.picture_width_in_mbs_minus1 = sps.pic_width_in_mbs_minus1.to_u16
        pic.picture_height_in_mbs_minus1 = sps.height_in_mbs_minus1.to_u16
        pic.bit_depth_luma_minus8 = sps.bit_depth_luma_minus8.to_u8
        pic.bit_depth_chroma_minus8 = sps.bit_depth_chroma_minus8.to_u8
        pic.num_ref_frames = sps.max_num_ref_frames.to_u8

        seq_f = 0_u32
        seq_f |= (sps.chroma_format_idc & 3).to_u32
        seq_f |= ((sps.separate_colour_plane_flag ? 1_u32 : 0_u32) << 2)
        seq_f |= ((sps.gaps_in_frame_num_value_allowed_flag ? 1_u32 : 0_u32) << 3)
        seq_f |= ((sps.frame_mbs_only_flag ? 1_u32 : 0_u32) << 4)
        seq_f |= ((sps.mb_adaptive_frame_field_flag ? 1_u32 : 0_u32) << 5)
        seq_f |= ((sps.direct_8x8_inference_flag ? 1_u32 : 0_u32) << 6)
        seq_f |= ((sps.level_idc >= 31 ? 1_u32 : 0_u32) << 7) # MinLumaBiPredSize8x8
        seq_f |= ((sps.log2_max_frame_num_minus4 & 0xF).to_u32 << 8)
        seq_f |= ((sps.pic_order_cnt_type & 3).to_u32 << 12)
        seq_f |= ((sps.log2_max_pic_order_cnt_lsb_minus4 & 0xF).to_u32 << 14)
        seq_f |= ((sps.delta_pic_order_always_zero_flag ? 1_u32 : 0_u32) << 18)
        pic.seq_fields = seq_f

        pic.pic_init_qp_minus26 = pps.pic_init_qp_minus26.to_i8
        pic.pic_init_qs_minus26 = pps.pic_init_qs_minus26.to_i8
        pic.chroma_qp_index_offset = pps.chroma_qp_index_offset.to_i8
        pic.second_chroma_qp_index_offset = pps.second_chroma_qp_index_offset.to_i8

        pic_f = 0_u32
        pic_f |= (pps.entropy_coding_mode_flag ? 1_u32 : 0_u32)
        pic_f |= ((pps.weighted_pred_flag ? 1_u32 : 0_u32) << 1)
        pic_f |= ((pps.weighted_bipred_idc & 3).to_u32 << 2)
        pic_f |= ((pps.transform_8x8_mode_flag ? 1_u32 : 0_u32) << 4)
        pic_f |= ((first.field_pic_flag ? 1_u32 : 0_u32) << 5)
        pic_f |= ((pps.constrained_intra_pred_flag ? 1_u32 : 0_u32) << 6)
        pic_f |= ((pps.pic_order_present_flag ? 1_u32 : 0_u32) << 7)
        pic_f |= ((pps.deblocking_filter_control_present_flag ? 1_u32 : 0_u32) << 8)
        pic_f |= ((pps.redundant_pic_cnt_present_flag ? 1_u32 : 0_u32) << 9)
        pic_f |= ((first.nal_ref_idc != 0 ? 1_u32 : 0_u32) << 10)
        pic.pic_fields = pic_f
        pic.frame_num = first.frame_num.to_u16

        # Build VAIQMatrixBufferH264
        iq = LibH264::VAIQMatrixBufferH264.new
        iq.scaling_list_4x4 = pps.scaling_list_4x4
        iq.scaling_list_8x8 = pps.scaling_list_8x8

        # Build VASliceParameterBufferH264 for each slice
        va_slices = slices.map do |sl|
          build_slice_param(sps, pps, sl, top_poc)
        end

        PreparedPicture.new(
          sps: sps,
          pps: pps,
          keyframe: first.idr? || first.slice_type == 2,
          pic_param: pic,
          iq_matrix: iq,
          slice_params: va_slices,
          slice_nals: slice_nals,
          primary_slice: first,
          top_poc: top_poc,
          bottom_poc: bottom_poc,
        )
      end

      # Applies decoded reference picture marking (sliding window or MMCO) after
      # a picture finishes decoding onto `target_surface`.
      def commit_picture(prepared : PreparedPicture, target_surface : UInt32) : Nil
        sps = prepared.sps
        sl = prepared.primary_slice

        # Update POC tracking state
        if sl.nal_ref_idc != 0 && sps.pic_order_cnt_type == 0
          max_poc_lsb = 1 << (sps.log2_max_pic_order_cnt_lsb_minus4 + 4)
          @prev_poc_lsb = sl.pic_order_cnt_lsb
          @prev_poc_msb = (prepared.top_poc // max_poc_lsb) * max_poc_lsb
        end
        @prev_frame_num = sl.frame_num

        return if sl.nal_ref_idc == 0

        if sl.idr?
          @dpb.clear
          @max_long_term_frame_idx = sl.long_term_reference_flag ? 0 : -1
          @dpb << DPBEntry.new(
            surface_id: target_surface,
            frame_num: sl.frame_num,
            top_poc: prepared.top_poc,
            bottom_poc: prepared.bottom_poc,
            long_term: sl.long_term_reference_flag,
            long_term_frame_idx: 0,
          )
          return
        end

        curr_long_term = false
        curr_lt_idx = 0

        if sl.adaptive_ref_pic_marking
          sl.mmco_ops.each do |op|
            case op.op
            when 1 # mark short-term unused
              target_pic_num = sl.frame_num - (op.arg1 + 1)
              @dpb.reject! { |e| !e.long_term && e.pic_num == target_pic_num }
            when 2 # mark long-term unused
              @dpb.reject! { |e| e.long_term && e.long_term_frame_idx == op.arg1 }
            when 3 # assign long-term idx to short-term
              target_pic_num = sl.frame_num - (op.arg1 + 1)
              @dpb.reject! { |e| e.long_term && e.long_term_frame_idx == op.arg2 }
              if entry = @dpb.find { |e| !e.long_term && e.pic_num == target_pic_num }
                entry.long_term = true
                entry.long_term_frame_idx = op.arg2
              end
            when 4 # set max_long_term_frame_idx
              @max_long_term_frame_idx = op.arg1 - 1
              @dpb.reject! { |e| e.long_term && e.long_term_frame_idx > @max_long_term_frame_idx }
            when 5 # mark all unused
              @dpb.clear
              @max_long_term_frame_idx = -1
              @prev_poc_msb = 0
              @prev_poc_lsb = 0
            when 6 # mark current picture long-term
              @dpb.reject! { |e| e.long_term && e.long_term_frame_idx == op.arg1 }
              curr_long_term = true
              curr_lt_idx = op.arg1
            end
          end
        else
          # Sliding window: evict oldest short-term ref if at capacity
          max_refs = Math.max(1, sps.max_num_ref_frames)
          while @dpb.size >= max_refs
            st = @dpb.select { |e| !e.long_term }.min_by?(&.frame_num_wrap)
            break unless st
            @dpb.delete(st)
          end
        end

        @dpb << DPBEntry.new(
          surface_id: target_surface,
          frame_num: sl.frame_num,
          top_poc: prepared.top_poc,
          bottom_poc: prepared.bottom_poc,
          long_term: curr_long_term,
          long_term_frame_idx: curr_lt_idx,
        )
      end

      private def build_slice_param(
        sps : SPS,
        pps : PPS,
        sl : ParsedSlice,
        cur_poc : Int32,
      ) : LibH264::VASliceParameterBufferH264
        sp = LibH264::VASliceParameterBufferH264.new
        sp.slice_data_size = sl.raw_nal.size.to_u32
        sp.slice_data_offset = 0_u32
        sp.slice_data_flag = VA_SLICE_DATA_FLAG_ALL
        sp.slice_data_bit_offset = sl.slice_data_bit_offset.to_u16
        sp.first_mb_in_slice = sl.first_mb_in_slice.to_u16
        sp.slice_type = sl.slice_type.to_u8
        sp.direct_spatial_mv_pred_flag = (sl.slice_type == 1 && sl.direct_spatial_mv_pred_flag) ? 1_u8 : 0_u8

        is_p = sl.slice_type == 0 || sl.slice_type == 3
        is_b = sl.slice_type == 1

        sp.num_ref_idx_l0_active_minus1 = (is_p || is_b) ? sl.num_ref_idx_l0_active_minus1.to_u8 : 0_u8
        sp.num_ref_idx_l1_active_minus1 = is_b ? sl.num_ref_idx_l1_active_minus1.to_u8 : 0_u8
        sp.cabac_init_idc = sl.cabac_init_idc.to_u8
        sp.slice_qp_delta = sl.slice_qp_delta.to_i8
        sp.disable_deblocking_filter_idc = sl.disable_deblocking_filter_idc.to_u8
        sp.slice_alpha_c0_offset_div2 = sl.slice_alpha_c0_offset_div2.to_i8
        sp.slice_beta_offset_div2 = sl.slice_beta_offset_div2.to_i8

        l0_va = StaticArray(LibH264::VAPictureH264, 32).new(self.class.invalid_va_pic)
        l1_va = StaticArray(LibH264::VAPictureH264, 32).new(self.class.invalid_va_pic)

        if is_p || is_b
          list0, list1 = build_ref_lists(sps, sl, cur_poc)
          n0 = Math.min(sl.num_ref_idx_l0_active_minus1 + 1, Math.min(list0.size, 32))
          n0.times { |i| l0_va[i] = list0[i].to_va_picture }
          if is_b
            n1 = Math.min(sl.num_ref_idx_l1_active_minus1 + 1, Math.min(list1.size, 32))
            n1.times { |i| l1_va[i] = list1[i].to_va_picture }
          end
        end

        sp.ref_pic_list0 = l0_va
        sp.ref_pic_list1 = l1_va

        sp.luma_log2_weight_denom = sl.luma_log2_weight_denom.to_u8
        sp.chroma_log2_weight_denom = sl.chroma_log2_weight_denom.to_u8
        sp.luma_weight_l0_flag = sl.luma_weight_l0_flag ? 1_u8 : 0_u8
        sp.chroma_weight_l0_flag = sl.chroma_weight_l0_flag ? 1_u8 : 0_u8
        sp.luma_weight_l1_flag = sl.luma_weight_l1_flag ? 1_u8 : 0_u8
        sp.chroma_weight_l1_flag = sl.chroma_weight_l1_flag ? 1_u8 : 0_u8

        default_lw = (1 << sl.luma_log2_weight_denom).to_i16
        default_cw = (1 << sl.chroma_log2_weight_denom).to_i16
        sp.luma_weight_l0 = sl.luma_weight_l0_flag ? sl.luma_weight_l0 : StaticArray(Int16, 32).new(default_lw)
        sp.luma_offset_l0 = sl.luma_offset_l0
        sp.chroma_weight_l0 = sl.chroma_weight_l0_flag ? sl.chroma_weight_l0 : StaticArray(StaticArray(Int16, 2), 32).new(StaticArray[default_cw, default_cw])
        sp.chroma_offset_l0 = sl.chroma_offset_l0
        sp.luma_weight_l1 = sl.luma_weight_l1_flag ? sl.luma_weight_l1 : StaticArray(Int16, 32).new(default_lw)
        sp.luma_offset_l1 = sl.luma_offset_l1
        sp.chroma_weight_l1 = sl.chroma_weight_l1_flag ? sl.chroma_weight_l1 : StaticArray(StaticArray(Int16, 2), 32).new(StaticArray[default_cw, default_cw])
        sp.chroma_offset_l1 = sl.chroma_offset_l1

        sp
      end

      private def update_frame_num_wraps(sps : SPS, cur_frame_num : Int32) : Nil
        max_fn = 1 << (sps.log2_max_frame_num_minus4 + 4)
        @dpb.each do |e|
          unless e.long_term
            e.frame_num_wrap = e.frame_num > cur_frame_num ? (e.frame_num - max_fn) : e.frame_num
            e.pic_num = e.frame_num_wrap
          end
        end
      end

      private def build_ref_lists(sps : SPS, sl : ParsedSlice, cur_poc : Int32) : {Array(DPBEntry), Array(DPBEntry)}
        st = @dpb.select { |e| !e.long_term }
        lt = @dpb.select(&.long_term).sort_by(&.long_term_frame_idx)

        list0 = [] of DPBEntry
        list1 = [] of DPBEntry

        if sl.slice_type == 1 # B slice
          st_before = st.select { |e| e.top_poc <= cur_poc }.sort_by { |e| -e.top_poc }
          st_after = st.select { |e| e.top_poc > cur_poc }.sort_by(&.top_poc)
          list0.concat(st_before)
          list0.concat(st_after)
          list0.concat(lt)

          list1.concat(st_after)
          list1.concat(st_before)
          list1.concat(lt)

          if list1.size > 1 && list0.size == list1.size && list0.zip(list1).all? { |a, b| a.surface_id == b.surface_id }
            list1[0], list1[1] = list1[1], list1[0]
          end
        else # P / SP slice
          list0.concat(st.sort_by { |e| -e.pic_num })
          list0.concat(lt)
        end

        apply_ref_mod!(sps, sl.frame_num, list0, sl.ref_mod_l0, sl.num_ref_idx_l0_active_minus1 + 1) unless sl.ref_mod_l0.empty?
        if sl.slice_type == 1 && !sl.ref_mod_l1.empty?
          apply_ref_mod!(sps, sl.frame_num, list1, sl.ref_mod_l1, sl.num_ref_idx_l1_active_minus1 + 1)
        end

        {list0, list1}
      end

      private def apply_ref_mod!(sps : SPS, frame_num : Int32, list : Array(DPBEntry), ops : Array(RefPicModOp), max_active : Int32) : Nil
        max_fn = 1 << (sps.log2_max_frame_num_minus4 + 4)
        pic_num_pred = frame_num
        ref_idx = 0

        ops.each do |mod|
          target : DPBEntry? = nil
          case mod.op
          when 0
            pic_num_no_wrap = pic_num_pred - (mod.val + 1)
            pic_num_no_wrap += max_fn if pic_num_no_wrap < 0
            pic_num_pred = pic_num_no_wrap
            pic_num = pic_num_no_wrap > frame_num ? (pic_num_no_wrap - max_fn) : pic_num_no_wrap
            target = @dpb.find { |e| !e.long_term && e.pic_num == pic_num }
          when 1
            pic_num_no_wrap = pic_num_pred + (mod.val + 1)
            pic_num_no_wrap -= max_fn if pic_num_no_wrap >= max_fn
            pic_num_pred = pic_num_no_wrap
            pic_num = pic_num_no_wrap > frame_num ? (pic_num_no_wrap - max_fn) : pic_num_no_wrap
            target = @dpb.find { |e| !e.long_term && e.pic_num == pic_num }
          when 2
            target = @dpb.find { |e| e.long_term && e.long_term_frame_idx == mod.val }
          end

          if entry = target
            insert_at = Math.min(ref_idx, list.size)
            list.insert(insert_at, entry)
            ref_idx += 1
            # H.264 §8.2.4.3.1: only remove duplicate occurrences AFTER ref_idx
            # (never before, so weighted-pred duplicate refs in L0/L1 are preserved).
            k = ref_idx
            while k < list.size
              if list[k].surface_id == entry.surface_id
                list.delete_at(k)
              else
                k += 1
              end
            end
          end
        end

        list.truncate(0, max_active) if list.size > max_active
      end

      private def compute_poc(sps : SPS, sl : ParsedSlice) : {Int32, Int32}
        if sl.idr?
          return {0, 0}
        end

        case sps.pic_order_cnt_type
        when 0
          max_poc_lsb = 1 << (sps.log2_max_pic_order_cnt_lsb_minus4 + 4)
          lsb = sl.pic_order_cnt_lsb
          msb = if lsb < @prev_poc_lsb && (@prev_poc_lsb - lsb) >= (max_poc_lsb >> 1)
                  @prev_poc_msb + max_poc_lsb
                elsif lsb > @prev_poc_lsb && (lsb - @prev_poc_lsb) > (max_poc_lsb >> 1)
                  @prev_poc_msb - max_poc_lsb
                else
                  @prev_poc_msb
                end
          top = msb + lsb
          bottom = top + sl.delta_pic_order_cnt_bottom
          {top, bottom}
        when 1
          max_fn = 1 << (sps.log2_max_frame_num_minus4 + 4)
          fn_off = sl.frame_num < @prev_frame_num ? (@prev_frame_num_offset + max_fn) : @prev_frame_num_offset
          @prev_frame_num_offset = fn_off
          abs_fn = sps.offset_for_ref_frame.empty? ? 0 : (fn_off + sl.frame_num)
          abs_fn -= 1 if sl.nal_ref_idc == 0 && abs_fn > 0
          expected_poc = 0
          if abs_fn > 0 && !sps.offset_for_ref_frame.empty?
            cycle_len = sps.offset_for_ref_frame.size
            cycle_sum = sps.offset_for_ref_frame.sum
            cycles = (abs_fn - 1) // cycle_len
            in_cycle = (abs_fn - 1) % cycle_len
            expected_poc = cycles * cycle_sum
            (0..in_cycle).each { |i| expected_poc += sps.offset_for_ref_frame[i] }
          end
          expected_poc += sps.offset_for_non_ref_pic if sl.nal_ref_idc == 0
          top = expected_poc + sl.delta_pic_order_cnt_0
          bottom = top + sps.offset_for_top_to_bottom_field + sl.delta_pic_order_cnt_1
          {top, bottom}
        else # poc_type == 2
          max_fn = 1 << (sps.log2_max_frame_num_minus4 + 4)
          fn_off = sl.frame_num < @prev_frame_num ? (@prev_frame_num_offset + max_fn) : @prev_frame_num_offset
          @prev_frame_num_offset = fn_off
          temp = sl.nal_ref_idc == 0 ? (2 * (fn_off + sl.frame_num) - 1) : (2 * (fn_off + sl.frame_num))
          {temp, temp}
        end
      end

      private def read_ref_pic_list_mod(br : BitReader) : Array(RefPicModOp)
        ops = [] of RefPicModOp
        loop do
          op = br.read_ue
          break if op == 3
          ops << RefPicModOp.new(op, br.read_ue)
        end
        ops
      end

      private def read_pred_weight_table(br : BitReader, sl : ParsedSlice, sps : SPS, is_b : Bool) : ParsedSlice
        chroma_array_type = sps.separate_colour_plane_flag ? 0 : sps.chroma_format_idc
        sl.luma_log2_weight_denom = br.read_ue
        sl.chroma_log2_weight_denom = chroma_array_type != 0 ? br.read_ue : 0

        def_lw = (1 << sl.luma_log2_weight_denom).to_i16
        def_cw = (1 << sl.chroma_log2_weight_denom).to_i16

        lw0 = StaticArray(Int16, 32).new(def_lw)
        lo0 = StaticArray(Int16, 32).new(0_i16)
        cw0 = StaticArray(StaticArray(Int16, 2), 32).new(StaticArray[def_cw, def_cw])
        co0 = StaticArray(StaticArray(Int16, 2), 32).new(StaticArray[0_i16, 0_i16])

        (sl.num_ref_idx_l0_active_minus1 + 1).times do |i|
          if br.read_bool
            sl.luma_weight_l0_flag = true
            w = br.read_se.to_i16
            o = br.read_se.to_i16
            if i < 32
              lw0[i] = w
              lo0[i] = o
            end
          end
          if chroma_array_type != 0 && br.read_bool
            sl.chroma_weight_l0_flag = true
            w0 = br.read_se.to_i16; o0 = br.read_se.to_i16
            w1 = br.read_se.to_i16; o1 = br.read_se.to_i16
            if i < 32
              cw0[i] = StaticArray[w0, w1]
              co0[i] = StaticArray[o0, o1]
            end
          end
        end
        sl.luma_weight_l0 = lw0
        sl.luma_offset_l0 = lo0
        sl.chroma_weight_l0 = cw0
        sl.chroma_offset_l0 = co0

        if is_b
          lw1 = StaticArray(Int16, 32).new(def_lw)
          lo1 = StaticArray(Int16, 32).new(0_i16)
          cw1 = StaticArray(StaticArray(Int16, 2), 32).new(StaticArray[def_cw, def_cw])
          co1 = StaticArray(StaticArray(Int16, 2), 32).new(StaticArray[0_i16, 0_i16])

          (sl.num_ref_idx_l1_active_minus1 + 1).times do |i|
            if br.read_bool
              sl.luma_weight_l1_flag = true
              w = br.read_se.to_i16
              o = br.read_se.to_i16
              if i < 32
                lw1[i] = w
                lo1[i] = o
              end
            end
            if chroma_array_type != 0 && br.read_bool
              sl.chroma_weight_l1_flag = true
              w0 = br.read_se.to_i16; o0 = br.read_se.to_i16
              w1 = br.read_se.to_i16; o1 = br.read_se.to_i16
              if i < 32
                cw1[i] = StaticArray[w0, w1]
                co1[i] = StaticArray[o0, o1]
              end
            end
          end
          sl.luma_weight_l1 = lw1
          sl.luma_offset_l1 = lo1
          sl.chroma_weight_l1 = cw1
          sl.chroma_offset_l1 = co1
        end

        sl
      end

      private def parse_scaling_matrices(
        br : BitReader,
        chroma_format_idc : Int32,
        fallback_4x4 : StaticArray(StaticArray(UInt8, 16), 6)?,
        fallback_8x8 : StaticArray(StaticArray(UInt8, 64), 2)?,
        has_8x8 : Bool = true,
      ) : {StaticArray(StaticArray(UInt8, 16), 6), StaticArray(StaticArray(UInt8, 64), 2)}
        s4 = fallback_4x4 || StaticArray(StaticArray(UInt8, 16), 6).new(FLAT_4X4)
        s8 = fallback_8x8 || StaticArray(StaticArray(UInt8, 64), 2).new(FLAT_8X8)

        # Fallback Rule A (when no SPS matrix) vs Rule B (PPS inherits SPS)
        count = has_8x8 ? (chroma_format_idc != 3 ? 8 : 12) : 6
        count.times do |i|
          present = br.read_bool
          if i < 6
            if present
              list, use_default = read_scaling_list_4x4(br)
              s4[i] = use_default ? zigzag_to_raster_4x4(i < 3 ? DEFAULT_4X4_INTRA : DEFAULT_4X4_INTER) : list
            else
              if i == 0
                s4[0] = fallback_4x4 ? fallback_4x4[0] : zigzag_to_raster_4x4(DEFAULT_4X4_INTRA)
              elsif i == 3
                s4[3] = fallback_4x4 ? fallback_4x4[3] : zigzag_to_raster_4x4(DEFAULT_4X4_INTER)
              else
                s4[i] = s4[i - 1]
              end
            end
          elsif i < 8
            idx = i - 6
            if present
              list, use_default = read_scaling_list_8x8(br)
              s8[idx] = use_default ? zigzag_to_raster_8x8(idx == 0 ? DEFAULT_8X8_INTRA : DEFAULT_8X8_INTER) : list
            else
              s8[idx] = fallback_8x8 ? fallback_8x8[idx] : zigzag_to_raster_8x8(idx == 0 ? DEFAULT_8X8_INTRA : DEFAULT_8X8_INTER)
            end
          else
            # 4:4:4 extra 8x8 lists (8..11): consume bits
            read_scaling_list_8x8(br) if present
          end
        end

        {s4, s8}
      end

      private def read_scaling_list_4x4(br : BitReader) : {StaticArray(UInt8, 16), Bool}
        raster = StaticArray(UInt8, 16).new(16_u8)
        last_scale = 8
        next_scale = 8
        use_default = false
        16.times do |j|
          if next_scale != 0
            delta = br.read_se
            next_scale = (last_scale + delta + 256) & 0xFF
            use_default = (j == 0 && next_scale == 0)
          end
          val = (next_scale == 0 ? last_scale : next_scale).to_u8
          raster[ZIGZAG_4X4[j]] = val
          last_scale = val.to_i32
        end
        {raster, use_default}
      end

      private def read_scaling_list_8x8(br : BitReader) : {StaticArray(UInt8, 64), Bool}
        raster = StaticArray(UInt8, 64).new(16_u8)
        last_scale = 8
        next_scale = 8
        use_default = false
        64.times do |j|
          if next_scale != 0
            delta = br.read_se
            next_scale = (last_scale + delta + 256) & 0xFF
            use_default = (j == 0 && next_scale == 0)
          end
          val = (next_scale == 0 ? last_scale : next_scale).to_u8
          raster[ZIGZAG_8X8[j]] = val
          last_scale = val.to_i32
        end
        {raster, use_default}
      end

      private def zigzag_to_raster_4x4(zz : StaticArray(UInt8, 16)) : StaticArray(UInt8, 16)
        out = StaticArray(UInt8, 16).new(16_u8)
        16.times { |j| out[ZIGZAG_4X4[j]] = zz[j] }
        out
      end

      private def zigzag_to_raster_8x8(zz : StaticArray(UInt8, 64)) : StaticArray(UInt8, 64)
        out = StaticArray(UInt8, 64).new(16_u8)
        64.times { |j| out[ZIGZAG_8X8[j]] = zz[j] }
        out
      end
    end
  end
{% end %}
