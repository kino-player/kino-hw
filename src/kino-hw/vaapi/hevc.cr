{% if flag?(:linux) %}
  module Kino::HW::VAAPI
    # HEVC VA-API C ABI structures matching <va/va_dec_hevc.h> (libva 1.x/2.x).
    lib LibHEVC
      struct VAPictureHEVC
        picture_id : UInt32
        pic_order_cnt : Int32
        flags : UInt32
        va_reserved : StaticArray(UInt32, 4)
      end

      struct VAPictureParameterBufferHEVC
        curr_pic : VAPictureHEVC
        reference_frames : StaticArray(VAPictureHEVC, 15)
        pic_width_in_luma_samples : UInt16
        pic_height_in_luma_samples : UInt16
        pic_fields : UInt32
        sps_max_dec_pic_buffering_minus1 : UInt8
        bit_depth_luma_minus8 : UInt8
        bit_depth_chroma_minus8 : UInt8
        pcm_sample_bit_depth_luma_minus1 : UInt8
        pcm_sample_bit_depth_chroma_minus1 : UInt8
        log2_min_luma_coding_block_size_minus3 : UInt8
        log2_diff_max_min_luma_coding_block_size : UInt8
        log2_min_transform_block_size_minus2 : UInt8
        log2_diff_max_min_transform_block_size : UInt8
        log2_min_pcm_luma_coding_block_size_minus3 : UInt8
        log2_diff_max_min_pcm_luma_coding_block_size : UInt8
        max_transform_hierarchy_depth_intra : UInt8
        max_transform_hierarchy_depth_inter : UInt8
        init_qp_minus26 : Int8
        diff_cu_qp_delta_depth : UInt8
        pps_cb_qp_offset : Int8
        pps_cr_qp_offset : Int8
        log2_parallel_merge_level_minus2 : UInt8
        num_tile_columns_minus1 : UInt8
        num_tile_rows_minus1 : UInt8
        column_width_minus1 : StaticArray(UInt16, 19)
        row_height_minus1 : StaticArray(UInt16, 21)
        slice_parsing_fields : UInt32
        log2_max_pic_order_cnt_lsb_minus4 : UInt8
        num_short_term_ref_pic_sets : UInt8
        num_long_term_ref_pic_sps : UInt8
        num_ref_idx_l0_default_active_minus1 : UInt8
        num_ref_idx_l1_default_active_minus1 : UInt8
        pps_beta_offset_div2 : Int8
        pps_tc_offset_div2 : Int8
        num_extra_slice_header_bits : UInt8
        st_rps_bits : UInt32
        va_reserved : StaticArray(UInt32, 8)
      end

      struct VAIQMatrixBufferHEVC
        scaling_list_4x4 : StaticArray(StaticArray(UInt8, 16), 6)
        scaling_list_8x8 : StaticArray(StaticArray(UInt8, 64), 6)
        scaling_list_16x16 : StaticArray(StaticArray(UInt8, 64), 6)
        scaling_list_32x32 : StaticArray(StaticArray(UInt8, 64), 2)
        scaling_list_dc_16x16 : StaticArray(UInt8, 6)
        scaling_list_dc_32x32 : StaticArray(UInt8, 2)
        va_reserved : StaticArray(UInt32, 4)
      end

      struct VASliceParameterBufferHEVC
        slice_data_size : UInt32
        slice_data_offset : UInt32
        slice_data_flag : UInt32
        slice_data_byte_offset : UInt32
        slice_segment_address : UInt32
        ref_pic_list : StaticArray(StaticArray(UInt8, 15), 2)
        _pad0 : UInt16
        long_slice_flags : UInt32
        collocated_ref_idx : UInt8
        num_ref_idx_l0_active_minus1 : UInt8
        num_ref_idx_l1_active_minus1 : UInt8
        slice_qp_delta : Int8
        slice_cb_qp_offset : Int8
        slice_cr_qp_offset : Int8
        slice_beta_offset_div2 : Int8
        slice_tc_offset_div2 : Int8
        luma_log2_weight_denom : UInt8
        delta_chroma_log2_weight_denom : Int8
        delta_luma_weight_l0 : StaticArray(Int8, 15)
        luma_offset_l0 : StaticArray(Int8, 15)
        delta_chroma_weight_l0 : StaticArray(StaticArray(Int8, 2), 15)
        chroma_offset_l0 : StaticArray(StaticArray(Int8, 2), 15)
        delta_luma_weight_l1 : StaticArray(Int8, 15)
        luma_offset_l1 : StaticArray(Int8, 15)
        delta_chroma_weight_l1 : StaticArray(StaticArray(Int8, 2), 15)
        chroma_offset_l1 : StaticArray(StaticArray(Int8, 2), 15)
        five_minus_max_num_merge_cand : UInt8
        _pad1 : UInt8
        num_entry_point_offsets : UInt16
        entry_offset_to_subset_array : UInt16
        slice_data_num_emu_prevn_bytes : UInt16
        _pad2 : UInt16
        va_reserved : StaticArray(UInt32, 2)
      end
    end

    VA_PICTURE_HEVC_INVALID             = 0x00000001_u32
    VA_PICTURE_HEVC_FIELD_PIC           = 0x00000002_u32
    VA_PICTURE_HEVC_BOTTOM_FIELD        = 0x00000004_u32
    VA_PICTURE_HEVC_LONG_TERM_REFERENCE = 0x00000008_u32
    VA_PICTURE_HEVC_RPS_ST_CURR_BEFORE  = 0x00000010_u32
    VA_PICTURE_HEVC_RPS_ST_CURR_AFTER   = 0x00000020_u32
    VA_PICTURE_HEVC_RPS_LT_CURR         = 0x00000040_u32

    # Self-contained HEVC/H.265 Main profile (8-bit 4:2:0) SPS, PPS, slice
    # segment header parser, RPS/DPB manager, and VA-API buffer builder.
    class HEVCContext
      # Up-right diagonal scan order -> raster index (ITU-T H.265 Table 6-1)
      private DIAG_4X4 = StaticArray[
        0, 4, 1, 8, 5, 2, 12, 9, 6, 3, 13, 10, 7, 14, 11, 15,
      ]

      private DIAG_8X8 = StaticArray[
        0, 8, 1, 16, 9, 2, 24, 17,
        10, 3, 32, 25, 18, 11, 4, 40,
        33, 26, 19, 12, 5, 48, 41, 34,
        27, 20, 13, 6, 56, 49, 42, 35,
        28, 21, 14, 7, 57, 50, 43, 36,
        29, 22, 15, 58, 51, 44, 37, 30,
        23, 59, 52, 45, 38, 31, 60, 53,
        46, 39, 61, 54, 47, 62, 55, 63,
      ]

      # Default HEVC 8x8 intra & inter scaling lists in up-right diagonal order (Table 7-6)
      private DEFAULT_8X8_INTRA = StaticArray[
        16_u8, 16_u8, 16_u8, 16_u8, 17_u8, 18_u8, 21_u8, 24_u8,
        16_u8, 16_u8, 16_u8, 16_u8, 17_u8, 19_u8, 22_u8, 25_u8,
        16_u8, 16_u8, 17_u8, 18_u8, 20_u8, 22_u8, 25_u8, 29_u8,
        16_u8, 16_u8, 18_u8, 21_u8, 24_u8, 27_u8, 31_u8, 36_u8,
        17_u8, 17_u8, 20_u8, 24_u8, 30_u8, 35_u8, 41_u8, 47_u8,
        18_u8, 19_u8, 22_u8, 27_u8, 35_u8, 44_u8, 54_u8, 65_u8,
        21_u8, 22_u8, 25_u8, 31_u8, 41_u8, 54_u8, 70_u8, 88_u8,
        24_u8, 25_u8, 29_u8, 36_u8, 47_u8, 65_u8, 88_u8, 115_u8,
      ]

      private DEFAULT_8X8_INTER = StaticArray[
        16_u8, 16_u8, 16_u8, 16_u8, 17_u8, 18_u8, 20_u8, 24_u8,
        16_u8, 16_u8, 16_u8, 17_u8, 18_u8, 20_u8, 24_u8, 25_u8,
        16_u8, 16_u8, 17_u8, 18_u8, 20_u8, 24_u8, 25_u8, 28_u8,
        16_u8, 17_u8, 18_u8, 20_u8, 24_u8, 25_u8, 28_u8, 33_u8,
        17_u8, 18_u8, 20_u8, 24_u8, 25_u8, 28_u8, 33_u8, 41_u8,
        18_u8, 20_u8, 24_u8, 25_u8, 28_u8, 33_u8, 41_u8, 54_u8,
        20_u8, 24_u8, 25_u8, 28_u8, 33_u8, 41_u8, 54_u8, 71_u8,
        24_u8, 25_u8, 28_u8, 33_u8, 41_u8, 54_u8, 71_u8, 91_u8,
      ]

      private FLAT_16 = StaticArray(UInt8, 16).new(16_u8)
      private FLAT_64 = StaticArray(UInt8, 64).new(16_u8)

      struct ShortTermRPS
        property num_negative_pics : Int32 = 0
        property num_positive_pics : Int32 = 0
        property delta_poc_s0 : Array(Int32) = [] of Int32
        property used_s0 : Array(Bool) = [] of Bool
        property delta_poc_s1 : Array(Int32) = [] of Int32
        property used_s1 : Array(Bool) = [] of Bool

        def num_delta_pocs : Int32
          @num_negative_pics + @num_positive_pics
        end
      end

      struct ScalingListData
        property sl4 : StaticArray(StaticArray(UInt8, 16), 6) = StaticArray(StaticArray(UInt8, 16), 6).new(FLAT_16)
        property sl8 : StaticArray(StaticArray(UInt8, 64), 6) = StaticArray(StaticArray(UInt8, 64), 6).new(FLAT_64)
        property sl16 : StaticArray(StaticArray(UInt8, 64), 6) = StaticArray(StaticArray(UInt8, 64), 6).new(FLAT_64)
        property sl32 : StaticArray(StaticArray(UInt8, 64), 2) = StaticArray(StaticArray(UInt8, 64), 2).new(FLAT_64)
        property dc16 : StaticArray(UInt8, 6) = StaticArray(UInt8, 6).new(16_u8)
        property dc32 : StaticArray(UInt8, 2) = StaticArray(UInt8, 2).new(16_u8)

        def self.default_tables : ScalingListData
          d = ScalingListData.new
          6.times do |m|
            d.sl8[m] = m < 3 ? DEFAULT_8X8_INTRA : DEFAULT_8X8_INTER
            d.sl16[m] = m < 3 ? DEFAULT_8X8_INTRA : DEFAULT_8X8_INTER
          end
          d.sl32[0] = DEFAULT_8X8_INTRA
          d.sl32[1] = DEFAULT_8X8_INTER
          d
        end
      end

      struct SPS
        property sps_id : Int32 = 0
        property chroma_format_idc : Int32 = 1
        property separate_colour_plane_flag : Bool = false
        property width : Int32 = 0
        property height : Int32 = 0
        property crop_left : Int32 = 0
        property crop_right : Int32 = 0
        property crop_top : Int32 = 0
        property crop_bottom : Int32 = 0
        property bit_depth_luma_minus8 : Int32 = 0
        property bit_depth_chroma_minus8 : Int32 = 0
        property log2_max_pic_order_cnt_lsb_minus4 : Int32 = 0
        property max_dec_pic_buffering_minus1 : Int32 = 0
        property max_num_reorder_pics : Int32 = 0
        property log2_min_luma_cb_size_minus3 : Int32 = 0
        property log2_diff_max_min_luma_cb_size : Int32 = 0
        property log2_min_tb_size_minus2 : Int32 = 0
        property log2_diff_max_min_tb_size : Int32 = 0
        property max_transform_hierarchy_depth_inter : Int32 = 0
        property max_transform_hierarchy_depth_intra : Int32 = 0
        property scaling_list_enabled : Bool = false
        property scaling_list : ScalingListData = ScalingListData.default_tables
        property amp_enabled : Bool = false
        property sao_enabled : Bool = false
        property pcm_enabled : Bool = false
        property pcm_bit_depth_luma_minus1 : Int32 = 0
        property pcm_bit_depth_chroma_minus1 : Int32 = 0
        property log2_min_pcm_cb_size_minus3 : Int32 = 0
        property log2_diff_max_min_pcm_cb_size : Int32 = 0
        property pcm_loop_filter_disabled : Bool = false
        property st_rps : Array(ShortTermRPS) = [] of ShortTermRPS
        property long_term_ref_pics_present : Bool = false
        property num_lt_ref_pics_sps : Int32 = 0
        property lt_ref_pic_poc_lsb_sps : Array(Int32) = [] of Int32
        property used_by_curr_pic_lt_sps : Array(Bool) = [] of Bool
        property temporal_mvp_enabled : Bool = false
        property strong_intra_smoothing_enabled : Bool = false

        def ctb_size : Int32
          1 << (@log2_min_luma_cb_size_minus3 + 3 + @log2_diff_max_min_luma_cb_size)
        end

        def pic_width_in_ctbs : Int32
          (@width + ctb_size - 1) // ctb_size
        end

        def pic_height_in_ctbs : Int32
          (@height + ctb_size - 1) // ctb_size
        end

        def pic_size_in_ctbs : Int32
          pic_width_in_ctbs * pic_height_in_ctbs
        end

        def crop_unit_x : Int32
          (@chroma_format_idc == 1 || @chroma_format_idc == 2) ? 2 : 1
        end

        def crop_unit_y : Int32
          @chroma_format_idc == 1 ? 2 : 1
        end

        def display_width : Int32
          @width - (@crop_left + @crop_right) * crop_unit_x
        end

        def display_height : Int32
          @height - (@crop_top + @crop_bottom) * crop_unit_y
        end

        def crop_left_px : Int32
          @crop_left * crop_unit_x
        end

        def bit_depth : Int32
          @bit_depth_luma_minus8 + 8
        end

        def crop_top_px : Int32
          @crop_top * crop_unit_y
        end
      end

      struct PPS
        property pps_id : Int32 = 0
        property sps_id : Int32 = 0
        property dependent_slice_segments_enabled : Bool = false
        property output_flag_present : Bool = false
        property num_extra_slice_header_bits : Int32 = 0
        property sign_data_hiding_enabled : Bool = false
        property cabac_init_present : Bool = false
        property num_ref_idx_l0_default_active_minus1 : Int32 = 0
        property num_ref_idx_l1_default_active_minus1 : Int32 = 0
        property init_qp_minus26 : Int32 = 0
        property constrained_intra_pred : Bool = false
        property transform_skip_enabled : Bool = false
        property cu_qp_delta_enabled : Bool = false
        property diff_cu_qp_delta_depth : Int32 = 0
        property cb_qp_offset : Int32 = 0
        property cr_qp_offset : Int32 = 0
        property slice_chroma_qp_offsets_present : Bool = false
        property weighted_pred_flag : Bool = false
        property weighted_bipred_flag : Bool = false
        property transquant_bypass_enabled : Bool = false
        property tiles_enabled : Bool = false
        property entropy_coding_sync_enabled : Bool = false
        property num_tile_columns_minus1 : Int32 = 0
        property num_tile_rows_minus1 : Int32 = 0
        property uniform_spacing : Bool = true
        property column_width_minus1 : Array(Int32) = [] of Int32
        property row_height_minus1 : Array(Int32) = [] of Int32
        property loop_filter_across_tiles_enabled : Bool = true
        property loop_filter_across_slices_enabled : Bool = true
        property deblocking_filter_control_present : Bool = false
        property deblocking_filter_override_enabled : Bool = false
        property pps_disable_deblocking_filter : Bool = false
        property beta_offset_div2 : Int32 = 0
        property tc_offset_div2 : Int32 = 0
        property scaling_list_data_present : Bool = false
        property scaling_list : ScalingListData = ScalingListData.default_tables
        property lists_modification_present : Bool = false
        property log2_parallel_merge_level_minus2 : Int32 = 0
        property slice_header_extension_present : Bool = false
      end

      struct ParsedSlice
        property nal_type : Int32 = 0
        property raw_nal : Bytes = Bytes.empty
        property slice_data_byte_offset : Int32 = 0
        property first_slice_segment_in_pic : Bool = true
        property pps_id : Int32 = 0
        property dependent_slice_segment : Bool = false
        property slice_segment_address : Int32 = 0
        property slice_type : Int32 = 2 # 0=B, 1=P, 2=I
        property colour_plane_id : Int32 = 0
        property pic_order_cnt_lsb : Int32 = 0
        property st_rps_sps_flag : Bool = true
        property st_rps : ShortTermRPS = ShortTermRPS.new
        property st_rps_bits : Int32 = 0
        property lt_pocs : Array(Int32) = [] of Int32
        property lt_used : Array(Bool) = [] of Bool
        property lt_msb_present : Array(Bool) = [] of Bool
        property slice_temporal_mvp_enabled : Bool = false
        property slice_sao_luma_flag : Bool = false
        property slice_sao_chroma_flag : Bool = false
        property num_ref_idx_l0_active_minus1 : Int32 = 0
        property num_ref_idx_l1_active_minus1 : Int32 = 0
        property ref_mod_l0_flag : Bool = false
        property list_entry_l0 : Array(Int32) = [] of Int32
        property ref_mod_l1_flag : Bool = false
        property list_entry_l1 : Array(Int32) = [] of Int32
        property mvd_l1_zero_flag : Bool = false
        property cabac_init_flag : Bool = false
        property collocated_from_l0_flag : Bool = true
        property collocated_ref_idx : Int32 = 0
        property luma_log2_weight_denom : Int32 = 0
        property delta_chroma_log2_weight_denom : Int32 = 0
        property delta_luma_weight_l0 : StaticArray(Int8, 15) = StaticArray(Int8, 15).new(0_i8)
        property luma_offset_l0 : StaticArray(Int8, 15) = StaticArray(Int8, 15).new(0_i8)
        property delta_chroma_weight_l0 : StaticArray(StaticArray(Int8, 2), 15) = StaticArray(StaticArray(Int8, 2), 15).new(StaticArray[0_i8, 0_i8])
        property chroma_offset_l0 : StaticArray(StaticArray(Int8, 2), 15) = StaticArray(StaticArray(Int8, 2), 15).new(StaticArray[0_i8, 0_i8])
        property delta_luma_weight_l1 : StaticArray(Int8, 15) = StaticArray(Int8, 15).new(0_i8)
        property luma_offset_l1 : StaticArray(Int8, 15) = StaticArray(Int8, 15).new(0_i8)
        property delta_chroma_weight_l1 : StaticArray(StaticArray(Int8, 2), 15) = StaticArray(StaticArray(Int8, 2), 15).new(StaticArray[0_i8, 0_i8])
        property chroma_offset_l1 : StaticArray(StaticArray(Int8, 2), 15) = StaticArray(StaticArray(Int8, 2), 15).new(StaticArray[0_i8, 0_i8])
        property five_minus_max_num_merge_cand : Int32 = 0
        property slice_qp_delta : Int32 = 0
        property slice_cb_qp_offset : Int32 = 0
        property slice_cr_qp_offset : Int32 = 0
        property slice_deblocking_filter_disabled : Bool = false
        property slice_beta_offset_div2 : Int32 = 0
        property slice_tc_offset_div2 : Int32 = 0
        property slice_loop_filter_across_slices_enabled : Bool = true
        property num_entry_point_offsets : Int32 = 0

        def idr? : Bool
          @nal_type == 19 || @nal_type == 20
        end

        def irap? : Bool
          @nal_type >= 16 && @nal_type <= 21
        end
      end

      class DPBEntry
        property surface_id : UInt32
        property poc : Int32
        property long_term : Bool = false

        def initialize(@surface_id, @poc, @long_term = false)
        end
      end

      struct PreparedPicture
        getter sps : SPS
        getter pps : PPS
        getter keyframe : Bool
        getter poc : Int32
        getter pic_param : LibHEVC::VAPictureParameterBufferHEVC
        getter iq_matrix : LibHEVC::VAIQMatrixBufferHEVC?
        getter slice_params : Array(LibHEVC::VASliceParameterBufferHEVC)
        getter slice_nals : Array(Bytes)

        def initialize(@sps, @pps, @keyframe, @poc, @pic_param, @iq_matrix, @slice_params, @slice_nals)
        end
      end

      private class BitReader
        @data : Bytes
        @bit_pos : Int32 = 0

        def initialize(@data : Bytes)
        end

        getter bit_pos : Int32

        def read_bit : Int32
          byte_idx = @bit_pos >> 3
          raise Error.new("Unexpected end of HEVC RBSP") if byte_idx >= @data.size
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

        def skip(n : Int32) : Nil
          @bit_pos += n
        end

        def read_ue : Int32
          zeros = 0
          while read_bit == 0
            zeros += 1
            raise Error.new("Invalid HEVC Exp-Golomb code") if zeros > 31
          end
          zeros == 0 ? 0 : ((1 << zeros) - 1 + read_bits(zeros))
        end

        def read_se : Int32
          code = read_ue
          (code & 1) == 1 ? ((code + 1) >> 1) : -(code >> 1)
        end

        def byte_align : Nil
          # HEVC byte_alignment(): 1 stop bit + zero padding to byte boundary
          read_bit
          rem = @bit_pos & 7
          @bit_pos += (8 - rem) if rem != 0
        end

        def byte_pos : Int32
          @bit_pos >> 3
        end
      end

      getter nal_length_size : Int32 = 4
      getter sps_map = Hash(Int32, SPS).new
      getter pps_map = Hash(Int32, PPS).new
      getter dpb = Array(DPBEntry).new

      @prev_tid0_poc_msb : Int32 = 0
      @prev_tid0_poc_lsb : Int32 = 0

      def self.invalid_va_pic : LibHEVC::VAPictureHEVC
        pic = LibHEVC::VAPictureHEVC.new
        pic.picture_id = VA_INVALID_ID
        pic.flags = VA_PICTURE_HEVC_INVALID
        pic
      end

      def load_hvcc(hvcc : Bytes) : Nil
        return if hvcc.size < 23
        be = IO::ByteFormat::BigEndian
        @nal_length_size = (hvcc[21] & 0x03_u8).to_i32 + 1
        num_arrays = hvcc[22].to_i32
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
            ingest_param_nal(hvcc[pos, len])
            pos += len
          end
        end
      end

      def ingest_param_nal(nal : Bytes) : Nil
        return if nal.size < 2
        nal_type = ((nal[0] >> 1) & 0x3F_u8).to_i32
        case nal_type
        when 33 then parse_sps(nal)
        when 34 then parse_pps(nal)
        end
      end

      def active_sps : SPS?
        @sps_map.values.first?
      end

      def reset_dpb : Nil
        @dpb.clear
        @prev_tid0_poc_msb = 0
        @prev_tid0_poc_lsb = 0
      end

      def pick_free_surface(pool : Array(UInt32)) : UInt32
        pool.each do |surf|
          return surf unless @dpb.any? { |e| e.surface_id == surf }
        end
        raise Error.new("VA-API HEVC surface pool exhausted (pool size #{pool.size}, dpb #{@dpb.size})")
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
        raise Error.new("Truncated HEVC SPS NAL") if nal.size < 4
        rbsp = H264Context.strip_emulation_prevention(nal[2..])
        br = BitReader.new(rbsp)

        sps = SPS.new
        _vps_id = br.read_bits(4)
        max_sub_layers_minus1 = br.read_bits(3)
        _temporal_id_nesting = br.read_bit
        skip_profile_tier_level(br, max_sub_layers_minus1)

        sps.sps_id = br.read_ue
        sps.chroma_format_idc = br.read_ue
        sps.separate_colour_plane_flag = br.read_bool if sps.chroma_format_idc == 3
        sps.width = br.read_ue
        sps.height = br.read_ue

        if br.read_bool # conformance_window_flag
          sps.crop_left = br.read_ue
          sps.crop_right = br.read_ue
          sps.crop_top = br.read_ue
          sps.crop_bottom = br.read_ue
        end

        sps.bit_depth_luma_minus8 = br.read_ue
        sps.bit_depth_chroma_minus8 = br.read_ue
        unless (sps.bit_depth_luma_minus8 == 0 && sps.bit_depth_chroma_minus8 == 0) ||
               (sps.bit_depth_luma_minus8 == 2 && sps.bit_depth_chroma_minus8 == 2)
          raise Error.new("VA-API HEVC decoder supports 8-bit Main and 10-bit Main 10 profiles (got #{sps.bit_depth_luma_minus8 + 8}-bit)")
        end
        sps.log2_max_pic_order_cnt_lsb_minus4 = br.read_ue

        sub_layer_ordering_info = br.read_bool
        start_layer = sub_layer_ordering_info ? 0 : max_sub_layers_minus1
        (start_layer..max_sub_layers_minus1).each do
          sps.max_dec_pic_buffering_minus1 = br.read_ue
          sps.max_num_reorder_pics = br.read_ue
          _max_latency = br.read_ue
        end

        sps.log2_min_luma_cb_size_minus3 = br.read_ue
        sps.log2_diff_max_min_luma_cb_size = br.read_ue
        sps.log2_min_tb_size_minus2 = br.read_ue
        sps.log2_diff_max_min_tb_size = br.read_ue
        sps.max_transform_hierarchy_depth_inter = br.read_ue
        sps.max_transform_hierarchy_depth_intra = br.read_ue

        sps.scaling_list_enabled = br.read_bool
        if sps.scaling_list_enabled
          if br.read_bool # sps_scaling_list_data_present_flag
            sps.scaling_list = parse_scaling_list_data(br)
          else
            sps.scaling_list = ScalingListData.default_tables
          end
        end

        sps.amp_enabled = br.read_bool
        sps.sao_enabled = br.read_bool
        sps.pcm_enabled = br.read_bool
        if sps.pcm_enabled
          sps.pcm_bit_depth_luma_minus1 = br.read_bits(4)
          sps.pcm_bit_depth_chroma_minus1 = br.read_bits(4)
          sps.log2_min_pcm_cb_size_minus3 = br.read_ue
          sps.log2_diff_max_min_pcm_cb_size = br.read_ue
          sps.pcm_loop_filter_disabled = br.read_bool
        end

        num_st_rps = br.read_ue
        st_rps_list = Array(ShortTermRPS).new(num_st_rps)
        num_st_rps.times do |i|
          st_rps_list << parse_short_term_rps(br, i, num_st_rps, st_rps_list)
        end
        sps.st_rps = st_rps_list

        sps.long_term_ref_pics_present = br.read_bool
        if sps.long_term_ref_pics_present
          sps.num_lt_ref_pics_sps = br.read_ue
          poc_bits = sps.log2_max_pic_order_cnt_lsb_minus4 + 4
          lt_lsbs = Array(Int32).new(sps.num_lt_ref_pics_sps)
          lt_used = Array(Bool).new(sps.num_lt_ref_pics_sps)
          sps.num_lt_ref_pics_sps.times do
            lt_lsbs << br.read_bits(poc_bits)
            lt_used << br.read_bool
          end
          sps.lt_ref_pic_poc_lsb_sps = lt_lsbs
          sps.used_by_curr_pic_lt_sps = lt_used
        end

        sps.temporal_mvp_enabled = br.read_bool
        sps.strong_intra_smoothing_enabled = br.read_bool

        @sps_map[sps.sps_id] = sps
        sps
      end

      def parse_pps(nal : Bytes) : PPS
        raise Error.new("Truncated HEVC PPS NAL") if nal.size < 4
        rbsp = H264Context.strip_emulation_prevention(nal[2..])
        br = BitReader.new(rbsp)

        pps = PPS.new
        pps.pps_id = br.read_ue
        pps.sps_id = br.read_ue
        pps.dependent_slice_segments_enabled = br.read_bool
        pps.output_flag_present = br.read_bool
        pps.num_extra_slice_header_bits = br.read_bits(3)
        pps.sign_data_hiding_enabled = br.read_bool
        pps.cabac_init_present = br.read_bool
        pps.num_ref_idx_l0_default_active_minus1 = br.read_ue
        pps.num_ref_idx_l1_default_active_minus1 = br.read_ue
        pps.init_qp_minus26 = br.read_se
        pps.constrained_intra_pred = br.read_bool
        pps.transform_skip_enabled = br.read_bool
        pps.cu_qp_delta_enabled = br.read_bool
        pps.diff_cu_qp_delta_depth = br.read_ue if pps.cu_qp_delta_enabled
        pps.cb_qp_offset = br.read_se
        pps.cr_qp_offset = br.read_se
        pps.slice_chroma_qp_offsets_present = br.read_bool
        pps.weighted_pred_flag = br.read_bool
        pps.weighted_bipred_flag = br.read_bool
        pps.transquant_bypass_enabled = br.read_bool
        pps.tiles_enabled = br.read_bool
        pps.entropy_coding_sync_enabled = br.read_bool

        if pps.tiles_enabled
          pps.num_tile_columns_minus1 = br.read_ue
          pps.num_tile_rows_minus1 = br.read_ue
          pps.uniform_spacing = br.read_bool
          unless pps.uniform_spacing
            cols = Array(Int32).new(pps.num_tile_columns_minus1)
            pps.num_tile_columns_minus1.times { cols << br.read_ue }
            pps.column_width_minus1 = cols
            rows = Array(Int32).new(pps.num_tile_rows_minus1)
            pps.num_tile_rows_minus1.times { rows << br.read_ue }
            pps.row_height_minus1 = rows
          end
          pps.loop_filter_across_tiles_enabled = br.read_bool
        end

        pps.loop_filter_across_slices_enabled = br.read_bool
        pps.deblocking_filter_control_present = br.read_bool
        if pps.deblocking_filter_control_present
          pps.deblocking_filter_override_enabled = br.read_bool
          pps.pps_disable_deblocking_filter = br.read_bool
          unless pps.pps_disable_deblocking_filter
            pps.beta_offset_div2 = br.read_se
            pps.tc_offset_div2 = br.read_se
          end
        end

        pps.scaling_list_data_present = br.read_bool
        if pps.scaling_list_data_present
          pps.scaling_list = parse_scaling_list_data(br)
        end

        pps.lists_modification_present = br.read_bool
        pps.log2_parallel_merge_level_minus2 = br.read_ue
        pps.slice_header_extension_present = br.read_bool

        @pps_map[pps.pps_id] = pps
        pps
      end

      def parse_slice(nal : Bytes, prev_independent : ParsedSlice? = nil) : ParsedSlice
        raise Error.new("Truncated HEVC slice NAL") if nal.size < 3
        nal_type = ((nal[0] >> 1) & 0x3F_u8).to_i32
        rbsp = H264Context.strip_emulation_prevention(nal[2..])
        br = BitReader.new(rbsp)

        sl = ParsedSlice.new
        sl.nal_type = nal_type
        sl.raw_nal = nal
        sl.first_slice_segment_in_pic = br.read_bool
        if nal_type >= 16 && nal_type <= 23
          _no_output_of_prior_pics = br.read_bool
        end
        sl.pps_id = br.read_ue
        pps = @pps_map[sl.pps_id]? || raise Error.new("Unknown HEVC PPS id #{sl.pps_id}")
        sps = @sps_map[pps.sps_id]? || raise Error.new("Unknown HEVC SPS id #{pps.sps_id}")

        unless sl.first_slice_segment_in_pic
          sl.dependent_slice_segment = br.read_bool if pps.dependent_slice_segments_enabled
          addr_bits = ceil_log2(sps.pic_size_in_ctbs)
          sl.slice_segment_address = addr_bits > 0 ? br.read_bits(addr_bits) : 0
        end

        if sl.dependent_slice_segment
          if prev = prev_independent
            sl.slice_type = prev.slice_type
            sl.colour_plane_id = prev.colour_plane_id
            sl.pic_order_cnt_lsb = prev.pic_order_cnt_lsb
            sl.st_rps_sps_flag = prev.st_rps_sps_flag
            sl.st_rps = prev.st_rps
            sl.st_rps_bits = prev.st_rps_bits
            sl.lt_pocs = prev.lt_pocs
            sl.lt_used = prev.lt_used
            sl.lt_msb_present = prev.lt_msb_present
            sl.slice_temporal_mvp_enabled = prev.slice_temporal_mvp_enabled
            sl.slice_sao_luma_flag = prev.slice_sao_luma_flag
            sl.slice_sao_chroma_flag = prev.slice_sao_chroma_flag
            sl.num_ref_idx_l0_active_minus1 = prev.num_ref_idx_l0_active_minus1
            sl.num_ref_idx_l1_active_minus1 = prev.num_ref_idx_l1_active_minus1
            sl.ref_mod_l0_flag = prev.ref_mod_l0_flag
            sl.list_entry_l0 = prev.list_entry_l0
            sl.ref_mod_l1_flag = prev.ref_mod_l1_flag
            sl.list_entry_l1 = prev.list_entry_l1
            sl.mvd_l1_zero_flag = prev.mvd_l1_zero_flag
            sl.cabac_init_flag = prev.cabac_init_flag
            sl.collocated_from_l0_flag = prev.collocated_from_l0_flag
            sl.collocated_ref_idx = prev.collocated_ref_idx
            sl.luma_log2_weight_denom = prev.luma_log2_weight_denom
            sl.delta_chroma_log2_weight_denom = prev.delta_chroma_log2_weight_denom
            sl.delta_luma_weight_l0 = prev.delta_luma_weight_l0
            sl.luma_offset_l0 = prev.luma_offset_l0
            sl.delta_chroma_weight_l0 = prev.delta_chroma_weight_l0
            sl.chroma_offset_l0 = prev.chroma_offset_l0
            sl.delta_luma_weight_l1 = prev.delta_luma_weight_l1
            sl.luma_offset_l1 = prev.luma_offset_l1
            sl.delta_chroma_weight_l1 = prev.delta_chroma_weight_l1
            sl.chroma_offset_l1 = prev.chroma_offset_l1
            sl.five_minus_max_num_merge_cand = prev.five_minus_max_num_merge_cand
            sl.slice_qp_delta = prev.slice_qp_delta
            sl.slice_cb_qp_offset = prev.slice_cb_qp_offset
            sl.slice_cr_qp_offset = prev.slice_cr_qp_offset
            sl.slice_deblocking_filter_disabled = prev.slice_deblocking_filter_disabled
            sl.slice_beta_offset_div2 = prev.slice_beta_offset_div2
            sl.slice_tc_offset_div2 = prev.slice_tc_offset_div2
            sl.slice_loop_filter_across_slices_enabled = prev.slice_loop_filter_across_slices_enabled
          end
        else
          br.skip(pps.num_extra_slice_header_bits) if pps.num_extra_slice_header_bits > 0
          sl.slice_type = br.read_ue
          br.read_bit if pps.output_flag_present # pic_output_flag
          sl.colour_plane_id = br.read_bits(2) if sps.separate_colour_plane_flag

          unless sl.idr?
            poc_bits = sps.log2_max_pic_order_cnt_lsb_minus4 + 4
            sl.pic_order_cnt_lsb = br.read_bits(poc_bits)
            sl.st_rps_sps_flag = br.read_bool
            if !sl.st_rps_sps_flag
              start_bit = br.bit_pos
              sl.st_rps = parse_short_term_rps(br, sps.st_rps.size, sps.st_rps.size, sps.st_rps)
              sl.st_rps_bits = br.bit_pos - start_bit
            else
              idx_bits = ceil_log2(sps.st_rps.size)
              rps_idx = idx_bits > 0 ? br.read_bits(idx_bits) : 0
              sl.st_rps = sps.st_rps[rps_idx] if rps_idx < sps.st_rps.size
              sl.st_rps_bits = 0
            end

            if sps.long_term_ref_pics_present
              num_lt_sps = sps.num_lt_ref_pics_sps > 0 ? br.read_ue : 0
              num_lt_pics = br.read_ue
              total_lt = num_lt_sps + num_lt_pics
              lt_pocs = Array(Int32).new(total_lt)
              lt_used = Array(Bool).new(total_lt)
              lt_msb = Array(Bool).new(total_lt)
              prev_msb_cycle = 0
              total_lt.times do |i|
                if i < num_lt_sps
                  idx_bits = ceil_log2(sps.num_lt_ref_pics_sps)
                  lt_idx = idx_bits > 0 ? br.read_bits(idx_bits) : 0
                  lsb = sps.lt_ref_pic_poc_lsb_sps[lt_idx]
                  used = sps.used_by_curr_pic_lt_sps[lt_idx]
                else
                  lsb = br.read_bits(poc_bits)
                  used = br.read_bool
                end
                msb_present = br.read_bool
                msb_cycle = 0
                if msb_present
                  msb_cycle = br.read_ue
                  msb_cycle += prev_msb_cycle if i != 0 && i != num_lt_sps
                  prev_msb_cycle = msb_cycle
                end
                lt_pocs << (msb_present ? (lsb | (msb_cycle << poc_bits)) : lsb)
                lt_used << used
                lt_msb << msb_present
              end
              sl.lt_pocs = lt_pocs
              sl.lt_used = lt_used
              sl.lt_msb_present = lt_msb
            end

            sl.slice_temporal_mvp_enabled = br.read_bool if sps.temporal_mvp_enabled
          end

          if sps.sao_enabled
            sl.slice_sao_luma_flag = br.read_bool
            sl.slice_sao_chroma_flag = br.read_bool if sps.chroma_format_idc != 0
          end

          sl.num_ref_idx_l0_active_minus1 = pps.num_ref_idx_l0_default_active_minus1
          sl.num_ref_idx_l1_active_minus1 = pps.num_ref_idx_l1_default_active_minus1

          if sl.slice_type == 0 || sl.slice_type == 1 # B or P
            if br.read_bool                           # num_ref_idx_active_override_flag
              sl.num_ref_idx_l0_active_minus1 = br.read_ue
              sl.num_ref_idx_l1_active_minus1 = br.read_ue if sl.slice_type == 0
            end

            num_poc_total_curr = count_poc_total_curr(sl)
            if pps.lists_modification_present && num_poc_total_curr > 1
              entry_bits = ceil_log2(num_poc_total_curr)
              sl.ref_mod_l0_flag = br.read_bool
              if sl.ref_mod_l0_flag
                entries = Array(Int32).new(sl.num_ref_idx_l0_active_minus1 + 1)
                (sl.num_ref_idx_l0_active_minus1 + 1).times { entries << br.read_bits(entry_bits) }
                sl.list_entry_l0 = entries
              end
              if sl.slice_type == 0
                sl.ref_mod_l1_flag = br.read_bool
                if sl.ref_mod_l1_flag
                  entries = Array(Int32).new(sl.num_ref_idx_l1_active_minus1 + 1)
                  (sl.num_ref_idx_l1_active_minus1 + 1).times { entries << br.read_bits(entry_bits) }
                  sl.list_entry_l1 = entries
                end
              end
            end

            sl.mvd_l1_zero_flag = br.read_bool if sl.slice_type == 0
            sl.cabac_init_flag = br.read_bool if pps.cabac_init_present

            if sl.slice_temporal_mvp_enabled
              sl.collocated_from_l0_flag = sl.slice_type == 0 ? br.read_bool : true
              if (sl.collocated_from_l0_flag && sl.num_ref_idx_l0_active_minus1 > 0) ||
                 (!sl.collocated_from_l0_flag && sl.num_ref_idx_l1_active_minus1 > 0)
                sl.collocated_ref_idx = br.read_ue
              end
            end

            if (pps.weighted_pred_flag && sl.slice_type == 1) || (pps.weighted_bipred_flag && sl.slice_type == 0)
              sl = read_pred_weight_table(br, sl, sps)
            end

            sl.five_minus_max_num_merge_cand = br.read_ue
          end

          sl.slice_qp_delta = br.read_se
          if pps.slice_chroma_qp_offsets_present
            sl.slice_cb_qp_offset = br.read_se
            sl.slice_cr_qp_offset = br.read_se
          end

          sl.slice_deblocking_filter_disabled = pps.pps_disable_deblocking_filter
          sl.slice_beta_offset_div2 = pps.beta_offset_div2
          sl.slice_tc_offset_div2 = pps.tc_offset_div2
          deblock_override = pps.deblocking_filter_override_enabled ? br.read_bool : false
          if deblock_override
            sl.slice_deblocking_filter_disabled = br.read_bool
            unless sl.slice_deblocking_filter_disabled
              sl.slice_beta_offset_div2 = br.read_se
              sl.slice_tc_offset_div2 = br.read_se
            end
          end

          sl.slice_loop_filter_across_slices_enabled = pps.loop_filter_across_slices_enabled
          if pps.loop_filter_across_slices_enabled &&
             (sl.slice_sao_luma_flag || sl.slice_sao_chroma_flag || !sl.slice_deblocking_filter_disabled)
            sl.slice_loop_filter_across_slices_enabled = br.read_bool
          end
        end

        if pps.tiles_enabled || pps.entropy_coding_sync_enabled
          num_ep = br.read_ue
          sl.num_entry_point_offsets = num_ep
          if num_ep > 0
            offset_len = br.read_ue + 1
            num_ep.times { br.skip(offset_len) }
          end
        end

        if pps.slice_header_extension_present
          ext_len = br.read_ue
          br.skip(ext_len * 8)
        end

        br.byte_align
        sl.slice_data_byte_offset = 2 + br.byte_pos
        sl
      end

      def prepare_picture(slice_nals : Array(Bytes), target_surface : UInt32) : PreparedPicture
        slices = Array(ParsedSlice).new(slice_nals.size)
        prev_indep : ParsedSlice? = nil
        slice_nals.each do |nal|
          sl = parse_slice(nal, prev_indep)
          prev_indep = sl unless sl.dependent_slice_segment
          slices << sl
        end

        first = slices.first
        pps = @pps_map[first.pps_id]? || raise Error.new("Missing HEVC PPS #{first.pps_id}")
        sps = @sps_map[pps.sps_id]? || raise Error.new("Missing HEVC SPS #{pps.sps_id}")

        poc = compute_poc(sps, first)

        # Build Reference Picture Set & prune DPB
        st_curr_before = [] of DPBEntry
        st_curr_after = [] of DPBEntry
        st_foll = [] of DPBEntry
        lt_curr = [] of DPBEntry
        lt_foll = [] of DPBEntry

        if first.idr?
          @dpb.clear
        else
          rps = first.st_rps
          rps.num_negative_pics.times do |i|
            target_poc = poc + rps.delta_poc_s0[i]
            if entry = @dpb.find { |e| e.poc == target_poc }
              entry.long_term = false
              if rps.used_s0[i]
                st_curr_before << entry
              else
                st_foll << entry
              end
            end
          end
          rps.num_positive_pics.times do |i|
            target_poc = poc + rps.delta_poc_s1[i]
            if entry = @dpb.find { |e| e.poc == target_poc }
              entry.long_term = false
              if rps.used_s1[i]
                st_curr_after << entry
              else
                st_foll << entry
              end
            end
          end

          poc_mask = (1 << (sps.log2_max_pic_order_cnt_lsb_minus4 + 4)) - 1
          first.lt_pocs.each_with_index do |lt_val, i|
            entry = if first.lt_msb_present[i]
                      msb_cycle = lt_val >> (sps.log2_max_pic_order_cnt_lsb_minus4 + 4)
                      lsb = lt_val & poc_mask
                      target_poc = poc - msb_cycle * (poc_mask + 1) - (poc & poc_mask) + lsb
                      @dpb.find { |e| e.poc == target_poc }
                    else
                      @dpb.find { |e| (e.poc & poc_mask) == lt_val }
                    end
            if entry
              entry.long_term = true
              if first.lt_used[i]
                lt_curr << entry
              else
                lt_foll << entry
              end
            end
          end

          # Retain only referenced pictures in DPB
          keep_ids = Set(UInt32).new
          {st_curr_before, st_curr_after, st_foll, lt_curr, lt_foll}.each do |grp|
            grp.each { |e| keep_ids.add(e.surface_id) }
          end
          @dpb.select! { |e| keep_ids.includes?(e.surface_id) }
        end

        # Build VAPictureParameterBufferHEVC
        pic = LibHEVC::VAPictureParameterBufferHEVC.new
        curr = LibHEVC::VAPictureHEVC.new
        curr.picture_id = target_surface
        curr.pic_order_cnt = poc
        curr.flags = 0_u32
        pic.curr_pic = curr

        refs = StaticArray(LibHEVC::VAPictureHEVC, 15).new(self.class.invalid_va_pic)
        ref_idx_map = Hash(UInt32, UInt8).new
        @dpb.each_with_index do |entry, i|
          break if i >= 15
          vp = LibHEVC::VAPictureHEVC.new
          vp.picture_id = entry.surface_id
          vp.pic_order_cnt = entry.poc
          flags = 0_u32
          flags |= VA_PICTURE_HEVC_LONG_TERM_REFERENCE if entry.long_term
          if st_curr_before.any? { |e| e.surface_id == entry.surface_id }
            flags |= VA_PICTURE_HEVC_RPS_ST_CURR_BEFORE
          elsif st_curr_after.any? { |e| e.surface_id == entry.surface_id }
            flags |= VA_PICTURE_HEVC_RPS_ST_CURR_AFTER
          elsif lt_curr.any? { |e| e.surface_id == entry.surface_id }
            flags |= VA_PICTURE_HEVC_RPS_LT_CURR
          end
          vp.flags = flags
          refs[i] = vp
          ref_idx_map[entry.surface_id] = i.to_u8
        end
        pic.reference_frames = refs

        pic.pic_width_in_luma_samples = sps.width.to_u16
        pic.pic_height_in_luma_samples = sps.height.to_u16

        all_intra = slices.all? { |s| s.slice_type == 2 }
        has_b = slices.any? { |s| s.slice_type == 0 }

        pf = 0_u32
        pf |= (sps.chroma_format_idc & 3).to_u32
        pf |= ((sps.separate_colour_plane_flag ? 1_u32 : 0_u32) << 2)
        pf |= ((sps.pcm_enabled ? 1_u32 : 0_u32) << 3)
        pf |= ((sps.scaling_list_enabled ? 1_u32 : 0_u32) << 4)
        pf |= ((pps.transform_skip_enabled ? 1_u32 : 0_u32) << 5)
        pf |= ((sps.amp_enabled ? 1_u32 : 0_u32) << 6)
        pf |= ((sps.strong_intra_smoothing_enabled ? 1_u32 : 0_u32) << 7)
        pf |= ((pps.sign_data_hiding_enabled ? 1_u32 : 0_u32) << 8)
        pf |= ((pps.constrained_intra_pred ? 1_u32 : 0_u32) << 9)
        pf |= ((pps.cu_qp_delta_enabled ? 1_u32 : 0_u32) << 10)
        pf |= ((pps.weighted_pred_flag ? 1_u32 : 0_u32) << 11)
        pf |= ((pps.weighted_bipred_flag ? 1_u32 : 0_u32) << 12)
        pf |= ((pps.transquant_bypass_enabled ? 1_u32 : 0_u32) << 13)
        pf |= ((pps.tiles_enabled ? 1_u32 : 0_u32) << 14)
        pf |= ((pps.entropy_coding_sync_enabled ? 1_u32 : 0_u32) << 15)
        pf |= ((pps.loop_filter_across_slices_enabled ? 1_u32 : 0_u32) << 16)
        pf |= ((pps.loop_filter_across_tiles_enabled ? 1_u32 : 0_u32) << 17)
        pf |= ((sps.pcm_loop_filter_disabled ? 1_u32 : 0_u32) << 18)
        pf |= ((sps.max_num_reorder_pics == 0 ? 1_u32 : 0_u32) << 19)
        pf |= ((has_b ? 0_u32 : 1_u32) << 20)
        pic.pic_fields = pf

        pic.sps_max_dec_pic_buffering_minus1 = sps.max_dec_pic_buffering_minus1.to_u8
        pic.bit_depth_luma_minus8 = sps.bit_depth_luma_minus8.to_u8
        pic.bit_depth_chroma_minus8 = sps.bit_depth_chroma_minus8.to_u8
        pic.pcm_sample_bit_depth_luma_minus1 = sps.pcm_bit_depth_luma_minus1.to_u8
        pic.pcm_sample_bit_depth_chroma_minus1 = sps.pcm_bit_depth_chroma_minus1.to_u8
        pic.log2_min_luma_coding_block_size_minus3 = sps.log2_min_luma_cb_size_minus3.to_u8
        pic.log2_diff_max_min_luma_coding_block_size = sps.log2_diff_max_min_luma_cb_size.to_u8
        pic.log2_min_transform_block_size_minus2 = sps.log2_min_tb_size_minus2.to_u8
        pic.log2_diff_max_min_transform_block_size = sps.log2_diff_max_min_tb_size.to_u8
        pic.log2_min_pcm_luma_coding_block_size_minus3 = sps.log2_min_pcm_cb_size_minus3.to_u8
        pic.log2_diff_max_min_pcm_luma_coding_block_size = sps.log2_diff_max_min_pcm_cb_size.to_u8
        pic.max_transform_hierarchy_depth_intra = sps.max_transform_hierarchy_depth_intra.to_u8
        pic.max_transform_hierarchy_depth_inter = sps.max_transform_hierarchy_depth_inter.to_u8
        pic.init_qp_minus26 = pps.init_qp_minus26.to_i8
        pic.diff_cu_qp_delta_depth = pps.diff_cu_qp_delta_depth.to_u8
        pic.pps_cb_qp_offset = pps.cb_qp_offset.to_i8
        pic.pps_cr_qp_offset = pps.cr_qp_offset.to_i8
        pic.log2_parallel_merge_level_minus2 = pps.log2_parallel_merge_level_minus2.to_u8

        if pps.tiles_enabled
          pic.num_tile_columns_minus1 = pps.num_tile_columns_minus1.to_u8
          pic.num_tile_rows_minus1 = pps.num_tile_rows_minus1.to_u8
          col_w = StaticArray(UInt16, 19).new(0_u16)
          row_h = StaticArray(UInt16, 21).new(0_u16)
          ncols = pps.num_tile_columns_minus1 + 1
          nrows = pps.num_tile_rows_minus1 + 1
          if pps.uniform_spacing
            w_ctbs = sps.pic_width_in_ctbs
            h_ctbs = sps.pic_height_in_ctbs
            Math.min(ncols, 19).times do |i|
              cw = ((i + 1) * w_ctbs) // ncols - (i * w_ctbs) // ncols
              col_w[i] = (cw - 1).to_u16
            end
            Math.min(nrows, 21).times do |i|
              rh = ((i + 1) * h_ctbs) // nrows - (i * h_ctbs) // nrows
              row_h[i] = (rh - 1).to_u16
            end
          else
            sum_c = 0
            pps.column_width_minus1.each_with_index do |v, i|
              break if i >= 19
              col_w[i] = v.to_u16
              sum_c += v + 1
            end
            if ncols - 1 < 19
              col_w[ncols - 1] = Math.max(0, sps.pic_width_in_ctbs - sum_c - 1).to_u16
            end
            sum_r = 0
            pps.row_height_minus1.each_with_index do |v, i|
              break if i >= 21
              row_h[i] = v.to_u16
              sum_r += v + 1
            end
            if nrows - 1 < 21
              row_h[nrows - 1] = Math.max(0, sps.pic_height_in_ctbs - sum_r - 1).to_u16
            end
          end
          pic.column_width_minus1 = col_w
          pic.row_height_minus1 = row_h
        end

        spf = 0_u32
        spf |= (pps.lists_modification_present ? 1_u32 : 0_u32)
        spf |= ((sps.long_term_ref_pics_present ? 1_u32 : 0_u32) << 1)
        spf |= ((sps.temporal_mvp_enabled ? 1_u32 : 0_u32) << 2)
        spf |= ((pps.cabac_init_present ? 1_u32 : 0_u32) << 3)
        spf |= ((pps.output_flag_present ? 1_u32 : 0_u32) << 4)
        spf |= ((pps.dependent_slice_segments_enabled ? 1_u32 : 0_u32) << 5)
        spf |= ((pps.slice_chroma_qp_offsets_present ? 1_u32 : 0_u32) << 6)
        spf |= ((sps.sao_enabled ? 1_u32 : 0_u32) << 7)
        spf |= ((pps.deblocking_filter_override_enabled ? 1_u32 : 0_u32) << 8)
        spf |= ((pps.pps_disable_deblocking_filter ? 1_u32 : 0_u32) << 9)
        spf |= ((pps.slice_header_extension_present ? 1_u32 : 0_u32) << 10)
        spf |= ((first.irap? ? 1_u32 : 0_u32) << 11)
        spf |= ((first.idr? ? 1_u32 : 0_u32) << 12)
        spf |= ((all_intra ? 1_u32 : 0_u32) << 13)
        pic.slice_parsing_fields = spf

        pic.log2_max_pic_order_cnt_lsb_minus4 = sps.log2_max_pic_order_cnt_lsb_minus4.to_u8
        pic.num_short_term_ref_pic_sets = sps.st_rps.size.to_u8
        pic.num_long_term_ref_pic_sps = sps.num_lt_ref_pics_sps.to_u8
        pic.num_ref_idx_l0_default_active_minus1 = pps.num_ref_idx_l0_default_active_minus1.to_u8
        pic.num_ref_idx_l1_default_active_minus1 = pps.num_ref_idx_l1_default_active_minus1.to_u8
        pic.pps_beta_offset_div2 = pps.beta_offset_div2.to_i8
        pic.pps_tc_offset_div2 = pps.tc_offset_div2.to_i8
        pic.num_extra_slice_header_bits = pps.num_extra_slice_header_bits.to_u8
        pic.st_rps_bits = first.st_rps_sps_flag ? 0_u32 : first.st_rps_bits.to_u32

        # Optional VAIQMatrixBufferHEVC when scaling_list_enabled_flag == 1
        iq : LibHEVC::VAIQMatrixBufferHEVC? = nil
        if sps.scaling_list_enabled
          src_sl = pps.scaling_list_data_present ? pps.scaling_list : sps.scaling_list
          mat = LibHEVC::VAIQMatrixBufferHEVC.new
          mat.scaling_list_4x4 = src_sl.sl4
          mat.scaling_list_8x8 = src_sl.sl8
          mat.scaling_list_16x16 = src_sl.sl16
          mat.scaling_list_32x32 = src_sl.sl32
          mat.scaling_list_dc_16x16 = src_sl.dc16
          mat.scaling_list_dc_32x32 = src_sl.dc32
          iq = mat
        end

        # Build VASliceParameterBufferHEVC per slice
        va_slices = Array(LibHEVC::VASliceParameterBufferHEVC).new(slices.size)
        slices.each_with_index do |sl, idx|
          is_last = (idx == slices.size - 1)
          va_slices << build_slice_param(sl, st_curr_before, st_curr_after, lt_curr, ref_idx_map, is_last)
        end

        PreparedPicture.new(
          sps: sps,
          pps: pps,
          keyframe: first.irap? || all_intra,
          poc: poc,
          pic_param: pic,
          iq_matrix: iq,
          slice_params: va_slices,
          slice_nals: slice_nals,
        )
      end

      def commit_picture(prepared : PreparedPicture, target_surface : UInt32) : Nil
        @dpb << DPBEntry.new(surface_id: target_surface, poc: prepared.poc)
      end

      private def build_slice_param(
        sl : ParsedSlice,
        st_curr_before : Array(DPBEntry),
        st_curr_after : Array(DPBEntry),
        lt_curr : Array(DPBEntry),
        ref_idx_map : Hash(UInt32, UInt8),
        is_last : Bool,
      ) : LibHEVC::VASliceParameterBufferHEVC
        sp = LibHEVC::VASliceParameterBufferHEVC.new
        sp.slice_data_size = sl.raw_nal.size.to_u32
        sp.slice_data_offset = 0_u32
        sp.slice_data_flag = VA_SLICE_DATA_FLAG_ALL
        sp.slice_data_byte_offset = sl.slice_data_byte_offset.to_u32
        sp.slice_segment_address = sl.slice_segment_address.to_u32

        rpl = StaticArray(StaticArray(UInt8, 15), 2).new(StaticArray(UInt8, 15).new(0xFF_u8))
        if sl.slice_type == 0 || sl.slice_type == 1 # B or P
          temp_l0 = Array(UInt8).new
          st_curr_before.each { |e| temp_l0 << (ref_idx_map[e.surface_id]? || 0xFF_u8) }
          st_curr_after.each { |e| temp_l0 << (ref_idx_map[e.surface_id]? || 0xFF_u8) }
          lt_curr.each { |e| temp_l0 << (ref_idx_map[e.surface_id]? || 0xFF_u8) }

          n0 = Math.min(sl.num_ref_idx_l0_active_minus1 + 1, 15)
          l0_row = StaticArray(UInt8, 15).new(0xFF_u8)
          unless temp_l0.empty?
            n0.times do |i|
              src_idx = sl.ref_mod_l0_flag && i < sl.list_entry_l0.size ? sl.list_entry_l0[i] : i
              l0_row[i] = temp_l0[src_idx % temp_l0.size]
            end
          end
          rpl[0] = l0_row

          if sl.slice_type == 0 # B
            temp_l1 = Array(UInt8).new
            st_curr_after.each { |e| temp_l1 << (ref_idx_map[e.surface_id]? || 0xFF_u8) }
            st_curr_before.each { |e| temp_l1 << (ref_idx_map[e.surface_id]? || 0xFF_u8) }
            lt_curr.each { |e| temp_l1 << (ref_idx_map[e.surface_id]? || 0xFF_u8) }

            n1 = Math.min(sl.num_ref_idx_l1_active_minus1 + 1, 15)
            l1_row = StaticArray(UInt8, 15).new(0xFF_u8)
            unless temp_l1.empty?
              n1.times do |i|
                src_idx = sl.ref_mod_l1_flag && i < sl.list_entry_l1.size ? sl.list_entry_l1[i] : i
                l1_row[i] = temp_l1[src_idx % temp_l1.size]
              end
            end
            rpl[1] = l1_row
          end
        end
        sp.ref_pic_list = rpl

        lf = 0_u32
        lf |= (is_last ? 1_u32 : 0_u32)
        lf |= ((sl.dependent_slice_segment ? 1_u32 : 0_u32) << 1)
        lf |= ((sl.slice_type & 3).to_u32 << 2)
        lf |= ((sl.colour_plane_id & 3).to_u32 << 4)
        lf |= ((sl.slice_sao_luma_flag ? 1_u32 : 0_u32) << 6)
        lf |= ((sl.slice_sao_chroma_flag ? 1_u32 : 0_u32) << 7)
        lf |= ((sl.mvd_l1_zero_flag ? 1_u32 : 0_u32) << 8)
        lf |= ((sl.cabac_init_flag ? 1_u32 : 0_u32) << 9)
        lf |= ((sl.slice_temporal_mvp_enabled ? 1_u32 : 0_u32) << 10)
        lf |= ((sl.slice_deblocking_filter_disabled ? 1_u32 : 0_u32) << 11)
        lf |= ((sl.collocated_from_l0_flag ? 1_u32 : 0_u32) << 12)
        lf |= ((sl.slice_loop_filter_across_slices_enabled ? 1_u32 : 0_u32) << 13)
        sp.long_slice_flags = lf

        sp.collocated_ref_idx = sl.slice_temporal_mvp_enabled ? sl.collocated_ref_idx.to_u8 : 0xFF_u8
        sp.num_ref_idx_l0_active_minus1 = (sl.slice_type == 0 || sl.slice_type == 1) ? sl.num_ref_idx_l0_active_minus1.to_u8 : 0_u8
        sp.num_ref_idx_l1_active_minus1 = sl.slice_type == 0 ? sl.num_ref_idx_l1_active_minus1.to_u8 : 0_u8
        sp.slice_qp_delta = sl.slice_qp_delta.to_i8
        sp.slice_cb_qp_offset = sl.slice_cb_qp_offset.to_i8
        sp.slice_cr_qp_offset = sl.slice_cr_qp_offset.to_i8
        sp.slice_beta_offset_div2 = sl.slice_beta_offset_div2.to_i8
        sp.slice_tc_offset_div2 = sl.slice_tc_offset_div2.to_i8
        sp.luma_log2_weight_denom = sl.luma_log2_weight_denom.to_u8
        sp.delta_chroma_log2_weight_denom = sl.delta_chroma_log2_weight_denom.to_i8
        sp.delta_luma_weight_l0 = sl.delta_luma_weight_l0
        sp.luma_offset_l0 = sl.luma_offset_l0
        sp.delta_chroma_weight_l0 = sl.delta_chroma_weight_l0
        sp.chroma_offset_l0 = sl.chroma_offset_l0
        sp.delta_luma_weight_l1 = sl.delta_luma_weight_l1
        sp.luma_offset_l1 = sl.luma_offset_l1
        sp.delta_chroma_weight_l1 = sl.delta_chroma_weight_l1
        sp.chroma_offset_l1 = sl.chroma_offset_l1
        sp.five_minus_max_num_merge_cand = sl.slice_type == 2 ? 0_u8 : sl.five_minus_max_num_merge_cand.to_u8
        sp.num_entry_point_offsets = sl.num_entry_point_offsets.to_u16
        sp
      end

      private def compute_poc(sps : SPS, sl : ParsedSlice) : Int32
        if sl.idr?
          @prev_tid0_poc_msb = 0
          @prev_tid0_poc_lsb = 0
          return 0
        end

        max_poc_lsb = 1 << (sps.log2_max_pic_order_cnt_lsb_minus4 + 4)
        lsb = sl.pic_order_cnt_lsb
        msb = if lsb < @prev_tid0_poc_lsb && (@prev_tid0_poc_lsb - lsb) >= (max_poc_lsb >> 1)
                @prev_tid0_poc_msb + max_poc_lsb
              elsif lsb > @prev_tid0_poc_lsb && (lsb - @prev_tid0_poc_lsb) > (max_poc_lsb >> 1)
                @prev_tid0_poc_msb - max_poc_lsb
              else
                @prev_tid0_poc_msb
              end
        poc = msb + lsb

        # Update prevTid0Pic for temporal_id == 0 non-RASL/RADL/SLNR pictures
        tid = (sl.raw_nal[1] & 0x07_u8).to_i32 - 1
        nt = sl.nal_type
        if tid == 0 && nt != 6 && nt != 7 && nt != 8 && nt != 9 && !(nt >= 0 && nt <= 5 && nt.even?)
          @prev_tid0_poc_msb = msb
          @prev_tid0_poc_lsb = lsb
        end
        poc
      end

      private def count_poc_total_curr(sl : ParsedSlice) : Int32
        c = 0
        sl.st_rps.used_s0.each { |u| c += 1 if u }
        sl.st_rps.used_s1.each { |u| c += 1 if u }
        sl.lt_used.each { |u| c += 1 if u }
        c
      end

      private def read_pred_weight_table(br : BitReader, sl : ParsedSlice, sps : SPS) : ParsedSlice
        sl.luma_log2_weight_denom = br.read_ue
        sl.delta_chroma_log2_weight_denom = sps.chroma_format_idc != 0 ? br.read_se : 0

        n0 = sl.num_ref_idx_l0_active_minus1 + 1
        lw0_f = Array(Bool).new(n0) { br.read_bool }
        cw0_f = sps.chroma_format_idc != 0 ? Array(Bool).new(n0) { br.read_bool } : Array(Bool).new(n0, false)

        dlw0 = StaticArray(Int8, 15).new(0_i8)
        lo0 = StaticArray(Int8, 15).new(0_i8)
        dcw0 = StaticArray(StaticArray(Int8, 2), 15).new(StaticArray[0_i8, 0_i8])
        co0 = StaticArray(StaticArray(Int8, 2), 15).new(StaticArray[0_i8, 0_i8])
        c_denom = sl.luma_log2_weight_denom + sl.delta_chroma_log2_weight_denom
        c_shift = sps.bit_depth_chroma_minus8
        c_half = 1 << (7 + c_shift)

        n0.times do |i|
          if lw0_f[i]
            dw = br.read_se
            off = br.read_se
            if i < 15
              dlw0[i] = dw.to_i8
              lo0[i] = (off >> sps.bit_depth_luma_minus8).clamp(-128, 127).to_i8
            end
          end
          if cw0_f[i]
            dw0 = br.read_se; do0 = br.read_se
            dw1 = br.read_se; do1 = br.read_se
            if i < 15
              dcw0[i] = StaticArray[dw0.to_i8, dw1.to_i8]
              w0 = (1 << c_denom) + dw0
              w1 = (1 << c_denom) + dw1
              off0 = ((c_half + do0 - ((c_half * w0) >> c_denom)) >> c_shift).clamp(-128, 127)
              off1 = ((c_half + do1 - ((c_half * w1) >> c_denom)) >> c_shift).clamp(-128, 127)
              co0[i] = StaticArray[off0.to_i8, off1.to_i8]
            end
          end
        end
        sl.delta_luma_weight_l0 = dlw0
        sl.luma_offset_l0 = lo0
        sl.delta_chroma_weight_l0 = dcw0
        sl.chroma_offset_l0 = co0

        if sl.slice_type == 0 # B slice
          n1 = sl.num_ref_idx_l1_active_minus1 + 1
          lw1_f = Array(Bool).new(n1) { br.read_bool }
          cw1_f = sps.chroma_format_idc != 0 ? Array(Bool).new(n1) { br.read_bool } : Array(Bool).new(n1, false)

          dlw1 = StaticArray(Int8, 15).new(0_i8)
          lo1 = StaticArray(Int8, 15).new(0_i8)
          dcw1 = StaticArray(StaticArray(Int8, 2), 15).new(StaticArray[0_i8, 0_i8])
          co1 = StaticArray(StaticArray(Int8, 2), 15).new(StaticArray[0_i8, 0_i8])

          n1.times do |i|
            if lw1_f[i]
              dw = br.read_se
              off = br.read_se
              if i < 15
                dlw1[i] = dw.to_i8
                lo1[i] = off.to_i8
              end
            end
            if cw1_f[i]
              dw0 = br.read_se; do0 = br.read_se
              dw1 = br.read_se; do1 = br.read_se
              if i < 15
                dcw1[i] = StaticArray[dw0.to_i8, dw1.to_i8]
                w0 = (1 << c_denom) + dw0
                w1 = (1 << c_denom) + dw1
                off0 = (128 + do0 - ((128 * w0) >> c_denom)).clamp(-128, 127)
                off1 = (128 + do1 - ((128 * w1) >> c_denom)).clamp(-128, 127)
                co1[i] = StaticArray[off0.to_i8, off1.to_i8]
              end
            end
          end
          sl.delta_luma_weight_l1 = dlw1
          sl.luma_offset_l1 = lo1
          sl.delta_chroma_weight_l1 = dcw1
          sl.chroma_offset_l1 = co1
        end

        sl
      end

      private def skip_profile_tier_level(br : BitReader, max_sub_layers_minus1 : Int32) : Nil
        br.skip(88) # general_profile_space..general_reserved_zero_43bits + inbld_flag
        br.skip(8)  # general_level_idc
        sub_profile = Array(Bool).new(max_sub_layers_minus1)
        sub_level = Array(Bool).new(max_sub_layers_minus1)
        max_sub_layers_minus1.times do
          sub_profile << br.read_bool
          sub_level << br.read_bool
        end
        if max_sub_layers_minus1 > 0
          (max_sub_layers_minus1...8).each { br.skip(2) }
        end
        max_sub_layers_minus1.times do |i|
          br.skip(88) if sub_profile[i]
          br.skip(8) if sub_level[i]
        end
      end

      private def parse_short_term_rps(br : BitReader, st_idx : Int32, num_st_rps : Int32, prev_list : Array(ShortTermRPS)) : ShortTermRPS
        rps = ShortTermRPS.new
        inter_pred = st_idx != 0 ? br.read_bool : false
        if inter_pred
          delta_idx = st_idx == num_st_rps ? (br.read_ue + 1) : 1
          ref_idx = st_idx - delta_idx
          ref_rps = prev_list[ref_idx]
          delta_rps_sign = br.read_bit
          abs_delta_rps = br.read_ue + 1
          delta_rps = (1 - 2 * delta_rps_sign) * abs_delta_rps

          n_ref = ref_rps.num_delta_pocs
          used_flags = Array(Bool).new(n_ref + 1, false)
          use_delta = Array(Bool).new(n_ref + 1, false)
          (n_ref + 1).times do |j|
            used_flags[j] = br.read_bool
            use_delta[j] = used_flags[j] ? true : br.read_bool
          end

          d_s0 = [] of Int32
          u_s0 = [] of Bool
          (ref_rps.num_positive_pics - 1).downto(0) do |j|
            d_poc = ref_rps.delta_poc_s1[j] + delta_rps
            if d_poc < 0 && use_delta[ref_rps.num_negative_pics + j]
              d_s0 << d_poc
              u_s0 << used_flags[ref_rps.num_negative_pics + j]
            end
          end
          if delta_rps < 0 && use_delta[n_ref]
            d_s0 << delta_rps
            u_s0 << used_flags[n_ref]
          end
          ref_rps.num_negative_pics.times do |j|
            d_poc = ref_rps.delta_poc_s0[j] + delta_rps
            if d_poc < 0 && use_delta[j]
              d_s0 << d_poc
              u_s0 << used_flags[j]
            end
          end

          d_s1 = [] of Int32
          u_s1 = [] of Bool
          (ref_rps.num_negative_pics - 1).downto(0) do |j|
            d_poc = ref_rps.delta_poc_s0[j] + delta_rps
            if d_poc > 0 && use_delta[j]
              d_s1 << d_poc
              u_s1 << used_flags[j]
            end
          end
          if delta_rps > 0 && use_delta[n_ref]
            d_s1 << delta_rps
            u_s1 << used_flags[n_ref]
          end
          ref_rps.num_positive_pics.times do |j|
            d_poc = ref_rps.delta_poc_s1[j] + delta_rps
            if d_poc > 0 && use_delta[ref_rps.num_negative_pics + j]
              d_s1 << d_poc
              u_s1 << used_flags[ref_rps.num_negative_pics + j]
            end
          end

          rps.num_negative_pics = d_s0.size
          rps.num_positive_pics = d_s1.size
          rps.delta_poc_s0 = d_s0
          rps.used_s0 = u_s0
          rps.delta_poc_s1 = d_s1
          rps.used_s1 = u_s1
        else
          num_neg = br.read_ue
          num_pos = br.read_ue
          d_s0 = Array(Int32).new(num_neg)
          u_s0 = Array(Bool).new(num_neg)
          prev = 0
          num_neg.times do
            prev -= (br.read_ue + 1)
            d_s0 << prev
            u_s0 << br.read_bool
          end
          d_s1 = Array(Int32).new(num_pos)
          u_s1 = Array(Bool).new(num_pos)
          prev = 0
          num_pos.times do
            prev += (br.read_ue + 1)
            d_s1 << prev
            u_s1 << br.read_bool
          end
          rps.num_negative_pics = num_neg
          rps.num_positive_pics = num_pos
          rps.delta_poc_s0 = d_s0
          rps.used_s0 = u_s0
          rps.delta_poc_s1 = d_s1
          rps.used_s1 = u_s1
        end
        rps
      end

      private def parse_scaling_list_data(br : BitReader) : ScalingListData
        data = ScalingListData.default_tables
        4.times do |size_id|
          step = size_id == 3 ? 3 : 1
          matrix_id = 0
          while matrix_id < 6
            pred_mode = br.read_bool
            if !pred_mode
              delta_id = br.read_ue
              if delta_id == 0
                # Default scaling list already loaded
              else
                ref_m = matrix_id - delta_id * step
                case size_id
                when 0 then data.sl4[matrix_id] = data.sl4[ref_m]
                when 1 then data.sl8[matrix_id] = data.sl8[ref_m]
                when 2
                  data.sl16[matrix_id] = data.sl16[ref_m]
                  data.dc16[matrix_id] = data.dc16[ref_m]
                when 3
                  data.sl32[matrix_id // 3] = data.sl32[ref_m // 3]
                  data.dc32[matrix_id // 3] = data.dc32[ref_m // 3]
                end
              end
            else
              next_coef = 8
              coef_num = Math.min(64, 1 << (4 + (size_id << 1)))
              if size_id > 1
                dc_val = br.read_se + 8
                next_coef = dc_val
                if size_id == 2
                  data.dc16[matrix_id] = dc_val.to_u8
                else
                  data.dc32[matrix_id // 3] = dc_val.to_u8
                end
              end
              if size_id == 0
                mat = StaticArray(UInt8, 16).new(16_u8)
                coef_num.times do |i|
                  next_coef = (next_coef + br.read_se + 256) & 0xFF
                  mat[DIAG_4X4[i]] = next_coef.to_u8
                end
                data.sl4[matrix_id] = mat
              else
                mat = StaticArray(UInt8, 64).new(16_u8)
                coef_num.times do |i|
                  next_coef = (next_coef + br.read_se + 256) & 0xFF
                  mat[DIAG_8X8[i]] = next_coef.to_u8
                end
                case size_id
                when 1 then data.sl8[matrix_id] = mat
                when 2 then data.sl16[matrix_id] = mat
                when 3 then data.sl32[matrix_id // 3] = mat
                end
              end
            end
            matrix_id += step
          end
        end
        data
      end

      private def ceil_log2(n : Int32) : Int32
        return 0 if n <= 1
        bits = 0
        v = n - 1
        while v > 0
          bits += 1
          v >>= 1
        end
        bits
      end
    end
  end
{% end %}
