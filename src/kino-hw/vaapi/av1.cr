{% if flag?(:linux) %}
  module Kino::HW::VAAPI
    # AV1 VA-API C ABI structures matching <va/va_dec_av1.h> (libva 1.x/2.x).
    lib LibAV1
      struct VASegmentationStructAV1
        segment_info_fields : UInt32
        feature_data : StaticArray(StaticArray(Int16, 8), 8)
        feature_mask : StaticArray(UInt8, 8)
        va_reserved : StaticArray(UInt32, 4)
      end

      struct VAFilmGrainStructAV1
        film_grain_info_fields : UInt32
        grain_seed : UInt16
        num_y_points : UInt8
        point_y_value : StaticArray(UInt8, 14)
        point_y_scaling : StaticArray(UInt8, 14)
        num_cb_points : UInt8
        point_cb_value : StaticArray(UInt8, 10)
        point_cb_scaling : StaticArray(UInt8, 10)
        num_cr_points : UInt8
        point_cr_value : StaticArray(UInt8, 10)
        point_cr_scaling : StaticArray(UInt8, 10)
        ar_coeffs_y : StaticArray(Int8, 24)
        ar_coeffs_cb : StaticArray(Int8, 25)
        ar_coeffs_cr : StaticArray(Int8, 25)
        cb_mult : UInt8
        cb_luma_mult : UInt8
        _pad0 : UInt8
        cb_offset : UInt16
        cr_mult : UInt8
        cr_luma_mult : UInt8
        cr_offset : UInt16
        va_reserved : StaticArray(UInt32, 4)
      end

      struct VAWarpedMotionParamsAV1
        wmtype : UInt32
        wmmat : StaticArray(Int32, 8)
        invalid : UInt8
        _pad0 : StaticArray(UInt8, 3)
        va_reserved : StaticArray(UInt32, 4)
      end

      struct VADecPictureParameterBufferAV1
        profile : UInt8
        order_hint_bits_minus_1 : UInt8
        bit_depth_idx : UInt8
        matrix_coefficients : UInt8
        seq_info_fields : UInt32
        current_frame : UInt32
        current_display_picture : UInt32
        anchor_frames_num : UInt8
        _pad0 : StaticArray(UInt8, 7)
        anchor_frames_list : UInt32*
        frame_width_minus1 : UInt16
        frame_height_minus1 : UInt16
        output_frame_width_in_tiles_minus_1 : UInt16
        output_frame_height_in_tiles_minus_1 : UInt16
        ref_frame_map : StaticArray(UInt32, 8)
        ref_frame_idx : StaticArray(UInt8, 7)
        primary_ref_frame : UInt8
        order_hint : UInt8
        _pad1 : StaticArray(UInt8, 3)
        seg_info : VASegmentationStructAV1
        film_grain_info : VAFilmGrainStructAV1
        tile_cols : UInt8
        tile_rows : UInt8
        width_in_sbs_minus_1 : StaticArray(UInt16, 63)
        height_in_sbs_minus_1 : StaticArray(UInt16, 63)
        tile_count_minus_1 : UInt16
        context_update_tile_id : UInt16
        _pad2 : UInt16
        pic_info_fields : UInt32
        superres_scale_denominator : UInt8
        interp_filter : UInt8
        filter_level : StaticArray(UInt8, 2)
        filter_level_u : UInt8
        filter_level_v : UInt8
        loop_filter_info_fields : UInt8
        ref_deltas : StaticArray(Int8, 8)
        mode_deltas : StaticArray(Int8, 2)
        base_qindex : UInt8
        y_dc_delta_q : Int8
        u_dc_delta_q : Int8
        u_ac_delta_q : Int8
        v_dc_delta_q : Int8
        v_ac_delta_q : Int8
        _pad3 : UInt8
        qmatrix_fields : UInt16
        _pad4 : UInt16
        mode_control_fields : UInt32
        cdef_damping_minus_3 : UInt8
        cdef_bits : UInt8
        cdef_y_strengths : StaticArray(UInt8, 8)
        cdef_uv_strengths : StaticArray(UInt8, 8)
        loop_restoration_fields : UInt16
        wm : StaticArray(VAWarpedMotionParamsAV1, 7)
        va_reserved : StaticArray(UInt32, 8)
        _pad5 : UInt32
      end

      struct VASliceParameterBufferAV1
        slice_data_size : UInt32
        slice_data_offset : UInt32
        slice_data_flag : UInt32
        tile_row : UInt16
        tile_column : UInt16
        tg_start : UInt16
        tg_end : UInt16
        anchor_frame_idx : UInt8
        _pad0 : UInt8
        tile_idx_in_tile_list : UInt16
        va_reserved : StaticArray(UInt32, 4)
      end
    end

    # Self-contained AV1 Main profile (Profile 0, 8-bit 4:2:0) OBU parser,
    # sequence/frame/tile-group header parser, 8-slot reference tracker, and
    # VA-API picture/tile parameter builder (AV1 Bitstream Spec §5).
    class AV1Context
      private OBU_SEQUENCE_HEADER    = 1
      private OBU_TEMPORAL_DELIMITER = 2
      private OBU_FRAME_HEADER       = 3
      private OBU_TILE_GROUP         = 4
      private OBU_FRAME              = 6
      private OBU_REDUNDANT_HDR      = 7

      private FRAME_KEY        = 0
      private FRAME_INTER      = 1
      private FRAME_INTRA_ONLY = 2
      private FRAME_SWITCH     = 3

      private PRIMARY_REF_NONE = 7

      private SEG_FEATURE_BITS   = StaticArray[8, 6, 6, 6, 6, 3, 0, 0]
      private SEG_FEATURE_SIGNED = StaticArray[true, true, true, true, true, false, false, false]
      private SEG_FEATURE_MAX    = StaticArray[255, 63, 63, 63, 63, 7, 0, 0]
      private REMAP_LR_TYPE      = StaticArray[0_u16, 3_u16, 1_u16, 2_u16]

      private WARPEDMODEL_PREC_BITS   = 16
      private GM_ABS_ALPHA_BITS       = 12
      private GM_ALPHA_PREC_BITS      = 15
      private GM_ABS_TRANS_ONLY_BITS  =  9
      private GM_TRANS_ONLY_PREC_BITS =  3
      private GM_ABS_TRANS_BITS       = 12
      private GM_TRANS_PREC_BITS      =  6

      struct SequenceHeader
        property profile : Int32 = 0
        property still_picture : Bool = false
        property reduced_still_picture_header : Bool = false
        property decoder_model_info_present : Bool = false
        property buffer_delay_length_minus_1 : Int32 = 0
        property frame_width_bits_minus_1 : Int32 = 0
        property frame_height_bits_minus_1 : Int32 = 0
        property max_frame_width_minus_1 : Int32 = 0
        property max_frame_height_minus_1 : Int32 = 0
        property frame_id_numbers_present : Bool = false
        property delta_frame_id_length_minus_2 : Int32 = 0
        property additional_frame_id_length_minus_1 : Int32 = 0
        property use_128x128_superblock : Bool = false
        property enable_filter_intra : Bool = false
        property enable_intra_edge_filter : Bool = false
        property enable_interintra_compound : Bool = false
        property enable_masked_compound : Bool = false
        property enable_warped_motion : Bool = false
        property enable_dual_filter : Bool = false
        property enable_order_hint : Bool = false
        property enable_jnt_comp : Bool = false
        property enable_ref_frame_mvs : Bool = false
        property seq_force_screen_content_tools : Int32 = 2
        property seq_force_integer_mv : Int32 = 2
        property order_hint_bits_minus_1 : Int32 = 0
        property enable_superres : Bool = false
        property enable_cdef : Bool = false
        property enable_restoration : Bool = false
        property bit_depth : Int32 = 8
        property mono_chrome : Bool = false
        property color_range : Bool = false
        property subsampling_x : Int32 = 1
        property subsampling_y : Int32 = 1
        property chroma_sample_position : Int32 = 0
        property color_primaries : Int32 = 2
        property transfer_characteristics : Int32 = 2
        property matrix_coefficients : Int32 = 2
        property separate_uv_delta_q : Bool = false
        property film_grain_params_present : Bool = false

        def order_hint_bits : Int32
          @enable_order_hint ? (@order_hint_bits_minus_1 + 1) : 0
        end

        def num_planes : Int32
          @mono_chrome ? 1 : 3
        end

        def kino_color_space : Kino::Video::ColorSpace
          case @matrix_coefficients
          when 1     then Kino::Video::ColorSpace::BT709
          when 9, 10 then Kino::Video::ColorSpace::BT2020
          when 5, 6  then Kino::Video::ColorSpace::BT601
          else            (@max_frame_height_minus_1 + 1) >= 720 ? Kino::Video::ColorSpace::BT709 : Kino::Video::ColorSpace::BT601
          end
        end

        def kino_color_range : Kino::Video::ColorRange
          @color_range ? Kino::Video::ColorRange::Full : Kino::Video::ColorRange::Limited
        end
      end

      class RefSlot
        property surface_id : UInt32 = VA_INVALID_ID
        property valid : Bool = false
        property width : Int32 = 0
        property height : Int32 = 0
        property upscaled_width : Int32 = 0
        property frame_type : Int32 = 0
        property order_hint : Int32 = 0
        property frame_id : Int32 = 0
        property ref_order_hints : StaticArray(Int32, 8) = StaticArray(Int32, 8).new(0)
        property ref_deltas : StaticArray(Int8, 8) = StaticArray[1_i8, 0_i8, 0_i8, 0_i8, -1_i8, 0_i8, -1_i8, -1_i8]
        property mode_deltas : StaticArray(Int8, 2) = StaticArray[0_i8, 0_i8]
        property seg_feature_enabled : StaticArray(UInt8, 8) = StaticArray(UInt8, 8).new(0_u8)
        property seg_feature_data : StaticArray(StaticArray(Int16, 8), 8) = StaticArray(StaticArray(Int16, 8), 8).new(StaticArray(Int16, 8).new(0_i16))
        property gm_params : StaticArray(StaticArray(Int32, 6), 7) = AV1Context.default_gm_params
        property film_grain : LibAV1::VAFilmGrainStructAV1 = LibAV1::VAFilmGrainStructAV1.new
      end

      struct ParsedHeader
        property show_existing_frame : Bool = false
        property frame_to_show_map_idx : Int32 = 0
        property frame_type : Int32 = 0
        property show_frame : Bool = true
        property showable_frame : Bool = false
        property width : Int32 = 0
        property height : Int32 = 0
        property upscaled_width : Int32 = 0
        property refresh_frame_flags : UInt8 = 0xFF_u8
        property order_hint : Int32 = 0
        property frame_id : Int32 = 0
        property tile_cols : Int32 = 1
        property tile_rows : Int32 = 1
        property tile_cols_log2 : Int32 = 0
        property tile_rows_log2 : Int32 = 0
        property tile_size_bytes : Int32 = 4
        property apply_grain : Bool = false
        property pic_param : LibAV1::VADecPictureParameterBufferAV1 = LibAV1::VADecPictureParameterBufferAV1.new
        property ref_deltas : StaticArray(Int8, 8) = StaticArray[1_i8, 0_i8, 0_i8, 0_i8, -1_i8, 0_i8, -1_i8, -1_i8]
        property mode_deltas : StaticArray(Int8, 2) = StaticArray[0_i8, 0_i8]
        property seg_mask : StaticArray(UInt8, 8) = StaticArray(UInt8, 8).new(0_u8)
        property seg_data : StaticArray(StaticArray(Int16, 8), 8) = StaticArray(StaticArray(Int16, 8), 8).new(StaticArray(Int16, 8).new(0_i16))
        property gm_params : StaticArray(StaticArray(Int32, 6), 7) = AV1Context.default_gm_params
        property ref_order_hints : StaticArray(Int32, 8) = StaticArray(Int32, 8).new(0)
        property header_byte_size : Int32 = 0
      end

      record OBU, obu_type : Int32, payload : Bytes
      record TileGroup, tiles : Array(LibAV1::VASliceParameterBufferAV1), data : Bytes

      private class BitReader
        @data : Bytes
        @bit_pos : Int32 = 0

        def initialize(@data : Bytes)
        end

        getter bit_pos : Int32

        def read_bit : Int32
          byte_idx = @bit_pos >> 3
          raise Error.new("Unexpected end of AV1 OBU") if byte_idx >= @data.size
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

        def read_su(n : Int32) : Int32
          val = read_bits(n)
          sign_mask = 1 << (n - 1)
          (val & sign_mask) != 0 ? (val - (sign_mask << 1)) : val
        end

        def read_uvlc : Int32
          leading_zeros = 0
          loop do
            break if read_bit == 1
            leading_zeros += 1
            return 0x7FFFFFFF if leading_zeros >= 32
          end
          return 0 if leading_zeros == 0
          read_bits(leading_zeros) + (1 << leading_zeros) - 1
        end

        def read_ns(n : Int32) : Int32
          return 0 if n <= 1
          w = floor_log2(n) + 1
          m = (1 << w) - n
          v = read_bits(w - 1)
          return v if v < m
          extra = read_bit
          (v << 1) - m + extra
        end

        def read_delta_q : Int32
          read_bool ? read_su(7) : 0
        end

        def byte_align : Nil
          rem = @bit_pos & 7
          @bit_pos += (8 - rem) if rem != 0
        end

        def byte_pos : Int32
          @bit_pos >> 3
        end

        private def floor_log2(x : Int32) : Int32
          s = 0
          v = x
          while v > 1
            v >>= 1
            s += 1
          end
          s
        end
      end

      getter seq_header : SequenceHeader? = nil
      getter ref_slots : StaticArray(RefSlot, 8)

      def initialize
        @ref_slots = StaticArray(RefSlot, 8).new { RefSlot.new }
      end

      def self.default_gm_params : StaticArray(StaticArray(Int32, 6), 7)
        row = StaticArray[0_i32, 0_i32, 1_i32 << WARPEDMODEL_PREC_BITS, 0_i32, 0_i32, 1_i32 << WARPEDMODEL_PREC_BITS]
        StaticArray(StaticArray(Int32, 6), 7).new(row)
      end

      def load_av1c(av1c : Bytes) : Nil
        return if av1c.size <= 4
        # configOBUs start at offset 4 in ISO BMFF av1C
        parse_obus(av1c[4..]).each do |obu|
          parse_sequence_header(obu.payload) if obu.obu_type == OBU_SEQUENCE_HEADER
        end
      end

      def reset_surfaces : Nil
        8.times do |i|
          @ref_slots[i].surface_id = VA_INVALID_ID
          @ref_slots[i].valid = false
        end
      end

      def pick_free_surface(pool : Array(UInt32), exclude : UInt32 = VA_INVALID_ID) : UInt32
        pool.each do |surf|
          next if surf == exclude
          used = false
          8.times do |i|
            if @ref_slots[i].surface_id == surf
              used = true
              break
            end
          end
          return surf unless used
        end
        raise Error.new("VA-API AV1 surface pool exhausted (pool size #{pool.size})")
      end

      def update_references(hdr : ParsedHeader, surface_id : UInt32) : Nil
        8.times do |slot|
          if (hdr.refresh_frame_flags & (1_u8 << slot)) != 0_u8
            rs = @ref_slots[slot]
            rs.surface_id = surface_id
            rs.valid = true
            rs.width = hdr.width
            rs.height = hdr.height
            rs.upscaled_width = hdr.upscaled_width
            rs.frame_type = hdr.frame_type
            rs.order_hint = hdr.order_hint
            rs.frame_id = hdr.frame_id
            rs.ref_order_hints = hdr.ref_order_hints
            rs.ref_deltas = hdr.ref_deltas
            rs.mode_deltas = hdr.mode_deltas
            rs.seg_feature_enabled = hdr.seg_mask
            rs.seg_feature_data = hdr.seg_data
            rs.gm_params = hdr.gm_params
            rs.film_grain = hdr.pic_param.film_grain_info
          end
        end
      end

      def parse_obus(data : Bytes) : Array(OBU)
        obus = [] of OBU
        pos = 0
        while pos < data.size
          hdr = data[pos]
          pos += 1
          obu_type = ((hdr >> 3) & 0x0F_u8).to_i32
          has_ext = (hdr & 0x04_u8) != 0_u8
          has_size = (hdr & 0x02_u8) != 0_u8
          if has_ext
            break if pos >= data.size
            pos += 1
          end
          obu_size = if has_size
                       sz = 0_i64
                       shift = 0
                       while pos < data.size && shift < 56
                         b = data[pos]
                         pos += 1
                         sz |= (b & 0x7F_u8).to_i64 << shift
                         break if (b & 0x80_u8) == 0_u8
                         shift += 7
                       end
                       sz.to_i32
                     else
                       data.size - pos
                     end
          break if obu_size < 0 || pos + obu_size > data.size
          obus << OBU.new(obu_type, data[pos, obu_size])
          pos += obu_size
        end
        obus
      end

      def parse_sequence_header(payload : Bytes) : SequenceHeader
        br = BitReader.new(payload)
        seq = SequenceHeader.new
        seq.profile = br.read_bits(3)
        if seq.profile != 0
          raise Error.new("VA-API AV1 decoder supports Profile 0 (8-bit and 10-bit 4:2:0, got profile #{seq.profile})")
        end
        seq.still_picture = br.read_bool
        seq.reduced_still_picture_header = br.read_bool

        if seq.reduced_still_picture_header
          br.skip(5) # seq_level_idx[0]
        else
          timing_info_present = br.read_bool
          if timing_info_present
            br.skip(64)     # num_units_in_display_tick + time_scale
            if br.read_bool # equal_picture_interval
              br.read_uvlc
            end
            seq.decoder_model_info_present = br.read_bool
            if seq.decoder_model_info_present
              seq.buffer_delay_length_minus_1 = br.read_bits(5)
              br.skip(32) # num_units_in_decoding_tick
              br.skip(10) # buffer_removal_time_length + frame_presentation_time_length
            end
          end
          initial_display_delay_present = br.read_bool
          op_cnt_minus_1 = br.read_bits(5)
          (op_cnt_minus_1 + 1).times do
            br.skip(12) # operating_point_idc
            lvl = br.read_bits(5)
            br.skip(1) if lvl > 7 # seq_tier
            if seq.decoder_model_info_present
              if br.read_bool # decoder_model_present_for_this_op
                n = seq.buffer_delay_length_minus_1 + 1
                br.skip(n * 2 + 1)
              end
            end
            if initial_display_delay_present
              if br.read_bool # initial_display_delay_present_for_this_op
                br.skip(4)
              end
            end
          end
        end

        seq.frame_width_bits_minus_1 = br.read_bits(4)
        seq.frame_height_bits_minus_1 = br.read_bits(4)
        seq.max_frame_width_minus_1 = br.read_bits(seq.frame_width_bits_minus_1 + 1)
        seq.max_frame_height_minus_1 = br.read_bits(seq.frame_height_bits_minus_1 + 1)

        if !seq.reduced_still_picture_header
          seq.frame_id_numbers_present = br.read_bool
          if seq.frame_id_numbers_present
            seq.delta_frame_id_length_minus_2 = br.read_bits(4)
            seq.additional_frame_id_length_minus_1 = br.read_bits(3)
          end
        end

        seq.use_128x128_superblock = br.read_bool
        seq.enable_filter_intra = br.read_bool
        seq.enable_intra_edge_filter = br.read_bool

        if seq.reduced_still_picture_header
          seq.seq_force_screen_content_tools = 0
          seq.seq_force_integer_mv = 2
        else
          seq.enable_interintra_compound = br.read_bool
          seq.enable_masked_compound = br.read_bool
          seq.enable_warped_motion = br.read_bool
          seq.enable_dual_filter = br.read_bool
          seq.enable_order_hint = br.read_bool
          if seq.enable_order_hint
            seq.enable_jnt_comp = br.read_bool
            seq.enable_ref_frame_mvs = br.read_bool
          end
          seq.seq_force_screen_content_tools = br.read_bool ? 2 : br.read_bit
          if seq.seq_force_screen_content_tools > 0
            seq.seq_force_integer_mv = br.read_bool ? 2 : br.read_bit
          else
            seq.seq_force_integer_mv = 2
          end
          if seq.enable_order_hint
            seq.order_hint_bits_minus_1 = br.read_bits(3)
          end
        end

        seq.enable_superres = br.read_bool
        seq.enable_cdef = br.read_bool
        seq.enable_restoration = br.read_bool

        # color_config()
        high_bitdepth = br.read_bool
        seq.bit_depth = if seq.profile == 2 && high_bitdepth
                          br.read_bool ? 12 : 10
                        elsif seq.profile <= 2
                          high_bitdepth ? 10 : 8
                        else
                          8
                        end
        if seq.bit_depth != 8 && seq.bit_depth != 10
          raise Error.new("VA-API AV1 decoder supports 8-bit and 10-bit 4:2:0 (got #{seq.bit_depth}-bit)")
        end
        seq.mono_chrome = seq.profile == 1 ? false : br.read_bool
        color_desc_present = br.read_bool
        if color_desc_present
          seq.color_primaries = br.read_bits(8)
          seq.transfer_characteristics = br.read_bits(8)
          seq.matrix_coefficients = br.read_bits(8)
        else
          seq.color_primaries = 2
          seq.transfer_characteristics = 2
          seq.matrix_coefficients = 2
        end
        if seq.mono_chrome
          seq.color_range = br.read_bool
          seq.subsampling_x = 1
          seq.subsampling_y = 1
        elsif seq.color_primaries == 1 && seq.transfer_characteristics == 13 && seq.matrix_coefficients == 0
          seq.color_range = true
          seq.subsampling_x = 0
          seq.subsampling_y = 0
        else
          seq.color_range = br.read_bool
          if seq.profile == 0
            seq.subsampling_x = 1
            seq.subsampling_y = 1
          elsif seq.profile == 1
            seq.subsampling_x = 0
            seq.subsampling_y = 0
          else
            if seq.bit_depth == 12
              seq.subsampling_x = br.read_bit
              seq.subsampling_y = seq.subsampling_x == 1 ? br.read_bit : 0
            else
              seq.subsampling_x = 1
              seq.subsampling_y = 0
            end
          end
          seq.chroma_sample_position = br.read_bits(2) if seq.subsampling_x == 1 && seq.subsampling_y == 1
        end
        seq.separate_uv_delta_q = seq.mono_chrome ? false : br.read_bool
        seq.film_grain_params_present = br.read_bool

        @seq_header = seq
        seq
      end

      def parse_frame_header(payload : Bytes) : ParsedHeader
        seq = @seq_header || raise Error.new("AV1 frame received before sequence header")
        br = BitReader.new(payload)
        hdr = ParsedHeader.new
        use_superres = false
        superres_denom = 8

        if seq.reduced_still_picture_header
          hdr.frame_type = FRAME_KEY
          hdr.show_frame = true
          hdr.showable_frame = false
          frame_is_intra = true
          error_resilient_mode = true
          disable_cdf_update = false
          allow_screen_content_tools = seq.seq_force_screen_content_tools == 2 ? false : (seq.seq_force_screen_content_tools != 0)
          force_integer_mv = true
          hdr.refresh_frame_flags = 0xFF_u8
          primary_ref_frame = PRIMARY_REF_NONE
          disable_frame_end_update_cdf = false
          allow_high_precision_mv = false
          interp_filter = 0
          is_motion_mode_switchable = false
          use_ref_frame_mvs = false
          ref_frame_idx = StaticArray(UInt8, 7).new(0_u8)
          allow_warped_motion = false
          allow_intrabc = false
          hdr.width, hdr.height, hdr.upscaled_width, use_superres, superres_denom = read_frame_size_and_superres(br, seq)
          skip_render_size(br)
        else
          if br.read_bool # show_existing_frame
            hdr.show_existing_frame = true
            hdr.frame_to_show_map_idx = br.read_bits(3)
            rs = @ref_slots[hdr.frame_to_show_map_idx]
            hdr.width = rs.upscaled_width > 0 ? rs.upscaled_width : rs.width
            hdr.height = rs.height
            hdr.upscaled_width = hdr.width
            hdr.show_frame = true
            hdr.header_byte_size = payload.size
            return hdr
          end

          hdr.frame_type = br.read_bits(2)
          hdr.show_frame = br.read_bool
          if hdr.show_frame && seq.decoder_model_info_present
            # skip frame_presentation_time if equal_picture_interval == 0 (not typically present in standard streams)
          end
          hdr.showable_frame = hdr.show_frame ? (hdr.frame_type != FRAME_KEY) : br.read_bool

          if hdr.frame_type == FRAME_SWITCH || (hdr.frame_type == FRAME_KEY && hdr.show_frame)
            error_resilient_mode = true
          else
            error_resilient_mode = br.read_bool
          end

          disable_cdf_update = br.read_bool
          allow_screen_content_tools = if seq.seq_force_screen_content_tools == 2
                                         br.read_bool
                                       else
                                         seq.seq_force_screen_content_tools != 0
                                       end
          force_integer_mv = if allow_screen_content_tools
                               if seq.seq_force_integer_mv == 2
                                 br.read_bool
                               else
                                 seq.seq_force_integer_mv != 0
                               end
                             else
                               false
                             end

          if seq.frame_id_numbers_present
            id_len = seq.additional_frame_id_length_minus_1 + seq.delta_frame_id_length_minus_2 + 3
            hdr.frame_id = br.read_bits(id_len)
          end

          frame_size_override_flag = if hdr.frame_type == FRAME_SWITCH
                                       true
                                     else
                                       br.read_bool
                                     end
          hdr.order_hint = seq.enable_order_hint ? br.read_bits(seq.order_hint_bits) : 0

          frame_is_intra = (hdr.frame_type == FRAME_KEY || hdr.frame_type == FRAME_INTRA_ONLY)
          primary_ref_frame = if frame_is_intra || error_resilient_mode
                                PRIMARY_REF_NONE
                              else
                                br.read_bits(3)
                              end

          if hdr.frame_type == FRAME_SWITCH || (hdr.frame_type == FRAME_KEY && hdr.show_frame)
            hdr.refresh_frame_flags = 0xFF_u8
          else
            hdr.refresh_frame_flags = br.read_bits(8).to_u8
          end

          if !frame_is_intra || hdr.refresh_frame_flags != 0xFF_u8
            if error_resilient_mode && seq.enable_order_hint
              8.times do |i|
                oh = br.read_bits(seq.order_hint_bits)
                hdr.ref_order_hints[i] = oh
              end
            end
          end

          ref_frame_idx = StaticArray(UInt8, 7).new(0_u8)
          allow_high_precision_mv = false
          interp_filter = 0
          is_motion_mode_switchable = false
          use_ref_frame_mvs = false
          allow_warped_motion = false
          allow_intrabc = false

          if frame_is_intra
            if frame_size_override_flag
              hdr.width, hdr.height, hdr.upscaled_width, use_superres, superres_denom = read_frame_size_and_superres(br, seq)
            else
              w = seq.max_frame_width_minus_1 + 1
              h = seq.max_frame_height_minus_1 + 1
              hdr.width, hdr.height, hdr.upscaled_width, use_superres, superres_denom = apply_superres(br, seq, w, h)
            end
            skip_render_size(br)
            if allow_screen_content_tools && hdr.upscaled_width == hdr.width
              allow_intrabc = br.read_bool
            end
            force_integer_mv = true
          else
            frame_refs_short_signaling = seq.enable_order_hint ? br.read_bool : false
            if frame_refs_short_signaling
              last_idx = br.read_bits(3)
              gold_idx = br.read_bits(3)
              ref_frame_idx = set_frame_refs(seq, hdr.order_hint, last_idx, gold_idx)
            else
              7.times do |i|
                ref_frame_idx[i] = br.read_bits(3).to_u8
                if seq.frame_id_numbers_present
                  br.skip(seq.delta_frame_id_length_minus_2 + 2)
                end
              end
            end

            if frame_size_override_flag && !error_resilient_mode
              found_ref = false
              7.times do |i|
                if br.read_bool
                  rs = @ref_slots[ref_frame_idx[i]]
                  hdr.upscaled_width = rs.upscaled_width > 0 ? rs.upscaled_width : rs.width
                  hdr.height = rs.height
                  hdr.width, hdr.height, hdr.upscaled_width, use_superres, superres_denom = apply_superres(br, seq, hdr.upscaled_width, hdr.height)
                  found_ref = true
                  break
                end
              end
              unless found_ref
                hdr.width, hdr.height, hdr.upscaled_width, use_superres, superres_denom = read_frame_size_and_superres(br, seq)
                skip_render_size(br)
              end
            elsif frame_size_override_flag
              hdr.width, hdr.height, hdr.upscaled_width, use_superres, superres_denom = read_frame_size_and_superres(br, seq)
              skip_render_size(br)
            else
              w = seq.max_frame_width_minus_1 + 1
              h = seq.max_frame_height_minus_1 + 1
              hdr.width, hdr.height, hdr.upscaled_width, use_superres, superres_denom = apply_superres(br, seq, w, h)
              skip_render_size(br)
            end

            allow_high_precision_mv = force_integer_mv ? false : br.read_bool
            is_switchable = br.read_bool
            interp_filter = is_switchable ? 4 : br.read_bits(2)
            is_motion_mode_switchable = br.read_bool
            if !error_resilient_mode && seq.enable_ref_frame_mvs
              use_ref_frame_mvs = br.read_bool
            end
          end

          # Capture current ref order hints for future frames
          8.times { |i| hdr.ref_order_hints[i] = @ref_slots[i].order_hint } unless error_resilient_mode && seq.enable_order_hint

          disable_frame_end_update_cdf = (seq.reduced_still_picture_header || disable_cdf_update) ? true : br.read_bool
        end

        # tile_info()
        tile_cols, tile_rows, tile_cols_log2, tile_rows_log2, uniform_tile, width_sbs, height_sbs, ctx_tile_id, tile_size_bytes =
          read_tile_info(br, seq, hdr.width, hdr.height)
        hdr.tile_cols = tile_cols
        hdr.tile_rows = tile_rows
        hdr.tile_cols_log2 = tile_cols_log2
        hdr.tile_rows_log2 = tile_rows_log2
        hdr.tile_size_bytes = tile_size_bytes

        # quantization_params()
        base_q_idx = br.read_bits(8)
        y_dc_dq = br.read_delta_q
        u_dc_dq = 0; u_ac_dq = 0; v_dc_dq = 0; v_ac_dq = 0
        if seq.num_planes > 1
          diff_uv_delta = seq.separate_uv_delta_q ? br.read_bool : false
          u_dc_dq = br.read_delta_q
          u_ac_dq = br.read_delta_q
          if diff_uv_delta
            v_dc_dq = br.read_delta_q
            v_ac_dq = br.read_delta_q
          else
            v_dc_dq = u_dc_dq
            v_ac_dq = u_ac_dq
          end
        end
        using_qmatrix = br.read_bool
        qm_y = 15; qm_u = 15; qm_v = 15
        if using_qmatrix
          qm_y = br.read_bits(4)
          qm_u = br.read_bits(4)
          qm_v = seq.separate_uv_delta_q ? br.read_bits(4) : qm_u
        end
        coded_lossless_base = (base_q_idx == 0 && y_dc_dq == 0 && u_dc_dq == 0 && u_ac_dq == 0 && v_dc_dq == 0 && v_ac_dq == 0)

        # segmentation_params()
        seg_enabled = br.read_bool
        seg_update_map = false
        seg_temporal_update = false
        seg_update_data = false
        seg_mask = StaticArray(UInt8, 8).new(0_u8)
        seg_data = StaticArray(StaticArray(Int16, 8), 8).new(StaticArray(Int16, 8).new(0_i16))

        if seg_enabled
          if primary_ref_frame == PRIMARY_REF_NONE
            seg_update_map = true
            seg_temporal_update = false
            seg_update_data = true
          else
            seg_update_map = br.read_bool
            seg_temporal_update = seg_update_map ? br.read_bool : false
            seg_update_data = br.read_bool
          end

          if seg_update_data
            8.times do |i|
              mask = 0_u8
              row = StaticArray(Int16, 8).new(0_i16)
              8.times do |j|
                if br.read_bool
                  mask |= (1_u8 << j)
                  bits = SEG_FEATURE_BITS[j]
                  val = if bits > 0
                          SEG_FEATURE_SIGNED[j] ? br.read_su(bits + 1) : br.read_bits(bits)
                        else
                          0
                        end
                  max_v = SEG_FEATURE_MAX[j]
                  row[j] = (SEG_FEATURE_SIGNED[j] ? val.clamp(-max_v, max_v) : val.clamp(0, max_v)).to_i16
                end
              end
              seg_mask[i] = mask
              seg_data[i] = row
            end
          elsif primary_ref_frame != PRIMARY_REF_NONE
            p_slot = @ref_slots[ref_frame_idx[primary_ref_frame]]
            seg_mask = p_slot.seg_feature_enabled
            seg_data = p_slot.seg_feature_data
          end
        end
        hdr.seg_mask = seg_mask
        hdr.seg_data = seg_data

        coded_lossless = coded_lossless_base
        if seg_enabled && coded_lossless
          8.times do |i|
            if (seg_mask[i] & 1_u8) != 0_u8 && seg_data[i][0] != 0
              coded_lossless = false
            end
          end
        end
        all_lossless = coded_lossless && (hdr.width == hdr.upscaled_width)

        # delta_q_params()
        delta_q_present = base_q_idx > 0 ? br.read_bool : false
        delta_q_res = delta_q_present ? br.read_bits(2) : 0

        # delta_lf_params()
        delta_lf_present = (delta_q_present && !allow_intrabc) ? br.read_bool : false
        delta_lf_res = delta_lf_present ? br.read_bits(2) : 0
        delta_lf_multi = delta_lf_present ? br.read_bool : false

        # loop_filter_params()
        fl0 = 0; fl1 = 0; flu = 0; flv = 0; lf_sharpness = 0
        lf_delta_enabled = false; lf_delta_update = false
        ref_deltas = StaticArray[1_i8, 0_i8, 0_i8, 0_i8, -1_i8, 0_i8, -1_i8, -1_i8]
        mode_deltas = StaticArray[0_i8, 0_i8]
        if primary_ref_frame != PRIMARY_REF_NONE
          p_slot = @ref_slots[ref_frame_idx[primary_ref_frame]]
          ref_deltas = p_slot.ref_deltas
          mode_deltas = p_slot.mode_deltas
        end

        unless coded_lossless || allow_intrabc
          fl0 = br.read_bits(6)
          fl1 = br.read_bits(6)
          if seq.num_planes > 1 && (fl0 > 0 || fl1 > 0)
            flu = br.read_bits(6)
            flv = br.read_bits(6)
          end
          lf_sharpness = br.read_bits(3)
          lf_delta_enabled = br.read_bool
          if lf_delta_enabled
            lf_delta_update = br.read_bool
            if lf_delta_update
              8.times do |i|
                ref_deltas[i] = br.read_su(7).to_i8 if br.read_bool
              end
              2.times do |i|
                mode_deltas[i] = br.read_su(7).to_i8 if br.read_bool
              end
            end
          end
        end
        hdr.ref_deltas = ref_deltas
        hdr.mode_deltas = mode_deltas

        # cdef_params()
        cdef_damping_minus_3 = 0
        cdef_bits = 0
        cdef_y = StaticArray(UInt8, 8).new(0_u8)
        cdef_uv = StaticArray(UInt8, 8).new(0_u8)
        if !(coded_lossless || allow_intrabc || !seq.enable_cdef)
          cdef_damping_minus_3 = br.read_bits(2)
          cdef_bits = br.read_bits(2)
          (1 << cdef_bits).times do |i|
            yp = br.read_bits(4)
            ys = br.read_bits(2)
            cdef_y[i] = ((yp << 2) | (ys & 3)).to_u8
            if seq.num_planes > 1
              uvp = br.read_bits(4)
              uvs = br.read_bits(2)
              cdef_uv[i] = ((uvp << 2) | (uvs & 3)).to_u8
            end
          end
        end

        # lr_params()
        lr_type = StaticArray[0, 0, 0]
        lr_unit_shift = 0
        lr_uv_shift = 0
        if !(all_lossless || allow_intrabc || !seq.enable_restoration)
          uses_lr = false
          uses_chroma_lr = false
          seq.num_planes.times do |p|
            t = br.read_bits(2)
            lr_type[p] = t
            if t != 0
              uses_lr = true
              uses_chroma_lr = true if p > 0
            end
          end
          if uses_lr
            if seq.use_128x128_superblock
              lr_unit_shift = br.read_bit + 1
            else
              lr_unit_shift = br.read_bit
              lr_unit_shift += br.read_bit if lr_unit_shift > 0
            end
            if seq.subsampling_x == 1 && seq.subsampling_y == 1 && uses_chroma_lr
              lr_uv_shift = br.read_bit
            end
          end
        end

        # read_tx_mode()
        tx_mode = if coded_lossless
                    0 # ONLY_4X4
                  else
                    br.read_bool ? 2 : 1 # TX_MODE_SELECT : TX_MODE_LARGEST
                  end

        # frame_reference_mode()
        reference_select = frame_is_intra ? false : br.read_bool

        # skip_mode_params()
        skip_mode_allowed = compute_skip_mode_allowed(seq, frame_is_intra, reference_select, hdr.order_hint, ref_frame_idx)
        skip_mode_present = skip_mode_allowed ? br.read_bool : false

        # allow_warped_motion
        if !(frame_is_intra || error_resilient_mode || !seq.enable_warped_motion)
          allow_warped_motion = br.read_bool
        end

        # reduced_tx_set
        reduced_tx_set = br.read_bool

        # global_motion_params()
        wm_arr, gm_params = read_global_motion_params(br, frame_is_intra, allow_high_precision_mv, primary_ref_frame, ref_frame_idx)
        hdr.gm_params = gm_params

        # film_grain_params()
        fg = read_film_grain_params(br, seq, hdr.frame_type, hdr.show_frame, hdr.showable_frame)
        hdr.apply_grain = (fg.film_grain_info_fields & 1_u32) != 0_u32

        br.byte_align
        hdr.header_byte_size = br.byte_pos

        # Populate VADecPictureParameterBufferAV1
        pic = LibAV1::VADecPictureParameterBufferAV1.new
        pic.profile = seq.profile.to_u8
        pic.order_hint_bits_minus_1 = seq.order_hint_bits_minus_1.to_u8
        pic.bit_depth_idx = seq.bit_depth == 10 ? 1_u8 : 0_u8
        pic.matrix_coefficients = seq.matrix_coefficients.to_u8

        sf = 0_u32
        sf |= (seq.still_picture ? 1_u32 : 0_u32)
        sf |= ((seq.use_128x128_superblock ? 1_u32 : 0_u32) << 1)
        sf |= ((seq.enable_filter_intra ? 1_u32 : 0_u32) << 2)
        sf |= ((seq.enable_intra_edge_filter ? 1_u32 : 0_u32) << 3)
        sf |= ((seq.enable_interintra_compound ? 1_u32 : 0_u32) << 4)
        sf |= ((seq.enable_masked_compound ? 1_u32 : 0_u32) << 5)
        sf |= ((seq.enable_dual_filter ? 1_u32 : 0_u32) << 6)
        sf |= ((seq.enable_order_hint ? 1_u32 : 0_u32) << 7)
        sf |= ((seq.enable_jnt_comp ? 1_u32 : 0_u32) << 8)
        sf |= ((seq.enable_cdef ? 1_u32 : 0_u32) << 9)
        sf |= ((seq.mono_chrome ? 1_u32 : 0_u32) << 10)
        sf |= ((seq.color_range ? 1_u32 : 0_u32) << 11)
        sf |= ((seq.subsampling_x & 1).to_u32 << 12)
        sf |= ((seq.subsampling_y & 1).to_u32 << 13)
        sf |= ((seq.chroma_sample_position & 1).to_u32 << 14)
        sf |= ((seq.film_grain_params_present ? 1_u32 : 0_u32) << 15)
        pic.seq_info_fields = sf

        pic.frame_width_minus1 = (hdr.width - 1).to_u16
        pic.frame_height_minus1 = (hdr.height - 1).to_u16

        ref_map = StaticArray(UInt32, 8).new(VA_INVALID_ID)
        unless hdr.frame_type == FRAME_KEY && hdr.show_frame
          8.times { |i| ref_map[i] = @ref_slots[i].surface_id }
        end
        pic.ref_frame_map = ref_map
        pic.ref_frame_idx = ref_frame_idx
        pic.primary_ref_frame = primary_ref_frame.to_u8
        pic.order_hint = hdr.order_hint.to_u8

        seg = LibAV1::VASegmentationStructAV1.new
        seg_f = 0_u32
        seg_f |= (seg_enabled ? 1_u32 : 0_u32)
        seg_f |= ((seg_update_map ? 1_u32 : 0_u32) << 1)
        seg_f |= ((seg_temporal_update ? 1_u32 : 0_u32) << 2)
        seg_f |= ((seg_update_data ? 1_u32 : 0_u32) << 3)
        seg.segment_info_fields = seg_f
        seg.feature_data = seg_data
        seg.feature_mask = seg_mask
        pic.seg_info = seg
        pic.film_grain_info = fg

        pic.tile_cols = tile_cols.to_u8
        pic.tile_rows = tile_rows.to_u8
        pic.width_in_sbs_minus_1 = width_sbs
        pic.height_in_sbs_minus_1 = height_sbs
        pic.context_update_tile_id = ctx_tile_id.to_u16

        pf = 0_u32
        pf |= (hdr.frame_type & 3).to_u32
        pf |= ((hdr.show_frame ? 1_u32 : 0_u32) << 2)
        pf |= ((hdr.showable_frame ? 1_u32 : 0_u32) << 3)
        pf |= ((error_resilient_mode ? 1_u32 : 0_u32) << 4)
        pf |= ((disable_cdf_update ? 1_u32 : 0_u32) << 5)
        pf |= ((allow_screen_content_tools ? 1_u32 : 0_u32) << 6)
        pf |= ((force_integer_mv ? 1_u32 : 0_u32) << 7)
        pf |= ((allow_intrabc ? 1_u32 : 0_u32) << 8)
        pf |= ((use_superres ? 1_u32 : 0_u32) << 9)
        pf |= ((allow_high_precision_mv ? 1_u32 : 0_u32) << 10)
        pf |= ((is_motion_mode_switchable ? 1_u32 : 0_u32) << 11)
        pf |= ((use_ref_frame_mvs ? 1_u32 : 0_u32) << 12)
        pf |= ((disable_frame_end_update_cdf ? 1_u32 : 0_u32) << 13)
        pf |= ((uniform_tile ? 1_u32 : 0_u32) << 14)
        pf |= ((allow_warped_motion ? 1_u32 : 0_u32) << 15)
        pic.pic_info_fields = pf

        pic.superres_scale_denominator = superres_denom.to_u8
        pic.interp_filter = interp_filter.to_u8
        pic.filter_level = StaticArray[fl0.to_u8, fl1.to_u8]
        pic.filter_level_u = flu.to_u8
        pic.filter_level_v = flv.to_u8

        lff = 0_u8
        lff |= (lf_sharpness & 7).to_u8
        lff |= (lf_delta_enabled ? 1_u8 : 0_u8) << 3
        lff |= (lf_delta_update ? 1_u8 : 0_u8) << 4
        pic.loop_filter_info_fields = lff
        pic.ref_deltas = ref_deltas
        pic.mode_deltas = mode_deltas

        pic.base_qindex = base_q_idx.to_u8
        pic.y_dc_delta_q = y_dc_dq.to_i8
        pic.u_dc_delta_q = u_dc_dq.to_i8
        pic.u_ac_delta_q = u_ac_dq.to_i8
        pic.v_dc_delta_q = v_dc_dq.to_i8
        pic.v_ac_delta_q = v_ac_dq.to_i8

        qmf = 0_u16
        qmf |= (using_qmatrix ? 1_u16 : 0_u16)
        qmf |= ((qm_y & 0xF).to_u16 << 1)
        qmf |= ((qm_u & 0xF).to_u16 << 5)
        qmf |= ((qm_v & 0xF).to_u16 << 9)
        pic.qmatrix_fields = qmf

        mcf = 0_u32
        mcf |= (delta_q_present ? 1_u32 : 0_u32)
        mcf |= ((delta_q_res & 3).to_u32 << 1)
        mcf |= ((delta_lf_present ? 1_u32 : 0_u32) << 3)
        mcf |= ((delta_lf_res & 3).to_u32 << 4)
        mcf |= ((delta_lf_multi ? 1_u32 : 0_u32) << 6)
        mcf |= ((tx_mode & 3).to_u32 << 7)
        mcf |= ((reference_select ? 1_u32 : 0_u32) << 9)
        mcf |= ((reduced_tx_set ? 1_u32 : 0_u32) << 10)
        mcf |= ((skip_mode_present ? 1_u32 : 0_u32) << 11)
        pic.mode_control_fields = mcf

        pic.cdef_damping_minus_3 = cdef_damping_minus_3.to_u8
        pic.cdef_bits = cdef_bits.to_u8
        pic.cdef_y_strengths = cdef_y
        pic.cdef_uv_strengths = cdef_uv

        lrf = 0_u16
        lrf |= (REMAP_LR_TYPE[lr_type[0]] & 3_u16)
        lrf |= ((REMAP_LR_TYPE[lr_type[1]] & 3_u16) << 2)
        lrf |= ((REMAP_LR_TYPE[lr_type[2]] & 3_u16) << 4)
        lrf |= ((lr_unit_shift & 3).to_u16 << 6)
        lrf |= ((lr_uv_shift & 1).to_u16 << 8)
        pic.loop_restoration_fields = lrf
        pic.wm = wm_arr

        hdr.pic_param = pic
        hdr
      end

      def parse_tile_group(tg_bytes : Bytes, hdr : ParsedHeader) : TileGroup
        num_tiles = hdr.tile_cols * hdr.tile_rows
        pos = 0
        tg_start = 0
        tg_end = num_tiles - 1

        if num_tiles > 1
          br = BitReader.new(tg_bytes)
          if br.read_bool # tile_start_and_end_present_flag
            tile_bits = hdr.tile_cols_log2 + hdr.tile_rows_log2
            tg_start = br.read_bits(tile_bits)
            tg_end = br.read_bits(tile_bits)
          end
          br.byte_align
          pos = br.byte_pos
        end

        tiles = Array(LibAV1::VASliceParameterBufferAV1).new(tg_end - tg_start + 1)
        (tg_start..tg_end).each do |tile_num|
          tile_row = tile_num // hdr.tile_cols
          tile_col = tile_num % hdr.tile_cols
          if tile_num == tg_end
            tile_size = tg_bytes.size - pos
          else
            raise Error.new("Truncated AV1 tile size") if pos + hdr.tile_size_bytes > tg_bytes.size
            sz = 0
            hdr.tile_size_bytes.times { |b| sz |= tg_bytes[pos + b].to_i32 << (b * 8) }
            pos += hdr.tile_size_bytes
            tile_size = sz + 1
          end
          raise Error.new("AV1 tile exceeds tile group bounds") if tile_size < 0 || pos + tile_size > tg_bytes.size

          sp = LibAV1::VASliceParameterBufferAV1.new
          sp.slice_data_size = tile_size.to_u32
          sp.slice_data_offset = pos.to_u32
          sp.slice_data_flag = VA_SLICE_DATA_FLAG_ALL
          sp.tile_row = tile_row.to_u16
          sp.tile_column = tile_col.to_u16
          sp.tg_start = tg_start.to_u16
          sp.tg_end = tg_end.to_u16
          tiles << sp
          pos += tile_size
        end

        TileGroup.new(tiles, tg_bytes)
      end

      private def read_frame_size_and_superres(br : BitReader, seq : SequenceHeader) : {Int32, Int32, Int32, Bool, Int32}
        w = br.read_bits(seq.frame_width_bits_minus_1 + 1) + 1
        h = br.read_bits(seq.frame_height_bits_minus_1 + 1) + 1
        apply_superres(br, seq, w, h)
      end

      private def apply_superres(br : BitReader, seq : SequenceHeader, w : Int32, h : Int32) : {Int32, Int32, Int32, Bool, Int32}
        use_sr = seq.enable_superres ? br.read_bool : false
        denom = use_sr ? (br.read_bits(3) + 9) : 8
        upscaled = w
        coded_w = (upscaled * 8 + (denom // 2)) // denom
        {coded_w, h, upscaled, use_sr, denom}
      end

      private def skip_render_size(br : BitReader) : Nil
        if br.read_bool
          br.skip(32)
        end
      end

      private def read_tile_info(br : BitReader, seq : SequenceHeader, width : Int32, height : Int32)
        mi_cols = 2 * ((width + 7) >> 3)
        mi_rows = 2 * ((height + 7) >> 3)
        sb_cols = seq.use_128x128_superblock ? ((mi_cols + 31) >> 5) : ((mi_cols + 15) >> 4)
        sb_rows = seq.use_128x128_superblock ? ((mi_rows + 31) >> 5) : ((mi_rows + 15) >> 4)
        sb_shift = seq.use_128x128_superblock ? 5 : 4
        sb_size = sb_shift + 2
        max_tile_width_sb = 4096 >> sb_size
        max_tile_area_sb = (4096 * 2304) >> (2 * sb_size)

        min_log2_cols = tile_log2(max_tile_width_sb, sb_cols)
        max_log2_cols = tile_log2(1, Math.min(sb_cols, 64))
        max_log2_rows = tile_log2(1, Math.min(sb_rows, 64))
        min_log2_tiles = Math.max(min_log2_cols, tile_log2(max_tile_area_sb, sb_rows * sb_cols))

        uniform = br.read_bool
        width_sbs = StaticArray(UInt16, 63).new(0_u16)
        height_sbs = StaticArray(UInt16, 63).new(0_u16)

        if uniform
          tile_cols_log2 = min_log2_cols
          while tile_cols_log2 < max_log2_cols
            break unless br.read_bool
            tile_cols_log2 += 1
          end
          tile_w_sb = (sb_cols + (1 << tile_cols_log2) - 1) >> tile_cols_log2
          tile_cols = 0
          start_sb = 0
          while start_sb < sb_cols
            w_sb = Math.min(tile_w_sb, sb_cols - start_sb)
            width_sbs[tile_cols] = (w_sb - 1).to_u16 if tile_cols < 63
            tile_cols += 1
            start_sb += tile_w_sb
          end

          min_log2_rows = Math.max(min_log2_tiles - tile_cols_log2, 0)
          tile_rows_log2 = min_log2_rows
          while tile_rows_log2 < max_log2_rows
            break unless br.read_bool
            tile_rows_log2 += 1
          end
          tile_h_sb = (sb_rows + (1 << tile_rows_log2) - 1) >> tile_rows_log2
          tile_rows = 0
          start_sb = 0
          while start_sb < sb_rows
            h_sb = Math.min(tile_h_sb, sb_rows - start_sb)
            height_sbs[tile_rows] = (h_sb - 1).to_u16 if tile_rows < 63
            tile_rows += 1
            start_sb += tile_h_sb
          end
        else
          widest = 0
          start_sb = 0
          tile_cols = 0
          while start_sb < sb_cols
            max_w = Math.min(sb_cols - start_sb, max_tile_width_sb)
            size_sb = br.read_ns(max_w) + 1
            width_sbs[tile_cols] = (size_sb - 1).to_u16 if tile_cols < 63
            widest = Math.max(size_sb, widest)
            start_sb += size_sb
            tile_cols += 1
          end
          tile_cols_log2 = tile_log2(1, tile_cols)

          max_tile_area = if min_log2_tiles > 0
                            (sb_rows * sb_cols) >> (min_log2_tiles + 1)
                          else
                            sb_rows * sb_cols
                          end
          max_tile_h_sb = Math.max(max_tile_area // widest, 1)
          start_sb = 0
          tile_rows = 0
          while start_sb < sb_rows
            max_h = Math.min(sb_rows - start_sb, max_tile_h_sb)
            size_sb = br.read_ns(max_h) + 1
            height_sbs[tile_rows] = (size_sb - 1).to_u16 if tile_rows < 63
            start_sb += size_sb
            tile_rows += 1
          end
          tile_rows_log2 = tile_log2(1, tile_rows)
        end

        ctx_tile_id = 0
        tile_size_bytes = 1
        if tile_cols_log2 > 0 || tile_rows_log2 > 0
          ctx_tile_id = br.read_bits(tile_cols_log2 + tile_rows_log2)
          tile_size_bytes = br.read_bits(2) + 1
        end

        {tile_cols, tile_rows, tile_cols_log2, tile_rows_log2, uniform, width_sbs, height_sbs, ctx_tile_id, tile_size_bytes}
      end

      private def tile_log2(blk_size : Int32, target : Int32) : Int32
        k = 0
        while (blk_size << k) < target
          k += 1
        end
        k
      end

      private def get_relative_dist(seq : SequenceHeader, a : Int32, b : Int32) : Int32
        return 0 unless seq.enable_order_hint
        diff = a - b
        m = 1 << seq.order_hint_bits_minus_1
        (diff & (m - 1)) - (diff & m)
      end

      private def set_frame_refs(seq : SequenceHeader, cur_oh : Int32, last_idx : Int32, gold_idx : Int32) : StaticArray(UInt8, 7)
        ref_idx = StaticArray(Int32, 7).new(-1)
        used = StaticArray(Bool, 8).new(false)
        ref_idx[0] = last_idx; used[last_idx] = true
        ref_idx[3] = gold_idx; used[gold_idx] = true

        shifted = StaticArray(Int32, 8).new(0)
        cur_frame_hint = 1 << seq.order_hint_bits_minus_1
        8.times do |i|
          shifted[i] = cur_frame_hint + get_relative_dist(seq, @ref_slots[i].order_hint, cur_oh)
        end

        last_oh = shifted[last_idx]
        gold_oh = shifted[gold_idx]

        # ALTREF (6): latest forward
        if (r = find_latest_forward(shifted, used, cur_frame_hint)) >= 0
          ref_idx[6] = r; used[r] = true
        end
        # BWDREF (4): earliest forward
        if (r = find_earliest_forward(shifted, used, cur_frame_hint)) >= 0
          ref_idx[4] = r; used[r] = true
        end
        # ALTREF2 (5): earliest forward remaining
        if (r = find_earliest_forward(shifted, used, cur_frame_hint)) >= 0
          ref_idx[5] = r; used[r] = true
        end

        # LAST2 (1), LAST3 (2), BWDREF (4), ALTREF2 (5), ALTREF (6): latest backward
        {1, 2, 4, 5, 6}.each do |slot|
          next if ref_idx[slot] >= 0
          if (r = find_latest_backward(shifted, used, cur_frame_hint)) >= 0
            ref_idx[slot] = r; used[r] = true
          end
        end

        # Fill any remaining with earliest overall
        earliest = 0
        (1..7).each { |i| earliest = i if shifted[i] < shifted[earliest] }
        out = StaticArray(UInt8, 7).new(0_u8)
        7.times { |i| out[i] = (ref_idx[i] >= 0 ? ref_idx[i] : earliest).to_u8 }
        out
      end

      private def find_latest_backward(shifted : StaticArray(Int32, 8), used : StaticArray(Bool, 8), cur : Int32) : Int32
        best = -1; best_h = Int32::MIN
        8.times do |i|
          next if used[i] || shifted[i] >= cur
          if shifted[i] >= best_h
            best_h = shifted[i]; best = i
          end
        end
        best
      end

      private def find_latest_forward(shifted : StaticArray(Int32, 8), used : StaticArray(Bool, 8), cur : Int32) : Int32
        best = -1; best_h = Int32::MIN
        8.times do |i|
          next if used[i] || shifted[i] <= cur
          if shifted[i] >= best_h
            best_h = shifted[i]; best = i
          end
        end
        best
      end

      private def find_earliest_forward(shifted : StaticArray(Int32, 8), used : StaticArray(Bool, 8), cur : Int32) : Int32
        best = -1; best_h = Int32::MAX
        8.times do |i|
          next if used[i] || shifted[i] <= cur
          if shifted[i] <= best_h
            best_h = shifted[i]; best = i
          end
        end
        best
      end

      private def compute_skip_mode_allowed(
        seq : SequenceHeader,
        frame_is_intra : Bool,
        reference_select : Bool,
        cur_oh : Int32,
        ref_frame_idx : StaticArray(UInt8, 7),
      ) : Bool
        return false if frame_is_intra || !reference_select || !seq.enable_order_hint

        fwd_idx = -1; fwd_hint = Int32::MAX
        bwd_idx = -1; bwd_hint = Int32::MIN
        7.times do |i|
          rh = @ref_slots[ref_frame_idx[i]].order_hint
          d = get_relative_dist(seq, rh, cur_oh)
          if d > 0
            if fwd_idx < 0 || get_relative_dist(seq, rh, fwd_hint) < 0
              fwd_idx = i; fwd_hint = rh
            end
          elsif d < 0
            if bwd_idx < 0 || get_relative_dist(seq, rh, bwd_hint) > 0
              bwd_idx = i; bwd_hint = rh
            end
          end
        end

        return true if fwd_idx >= 0 && bwd_idx >= 0
        return false if bwd_idx < 0

        # Check for a second backward ref
        second_bwd = -1
        7.times do |i|
          next if i == bwd_idx
          rh = @ref_slots[ref_frame_idx[i]].order_hint
          d = get_relative_dist(seq, rh, cur_oh)
          if d < 0 && get_relative_dist(seq, rh, bwd_hint) < 0
            second_bwd = i
            break
          end
        end
        second_bwd >= 0
      end

      private def read_global_motion_params(
        br : BitReader,
        frame_is_intra : Bool,
        allow_high_precision_mv : Bool,
        primary_ref_frame : Int32,
        ref_frame_idx : StaticArray(UInt8, 7),
      ) : {StaticArray(LibAV1::VAWarpedMotionParamsAV1, 7), StaticArray(StaticArray(Int32, 6), 7)}
        gm_params = self.class.default_gm_params
        wm_arr = StaticArray(LibAV1::VAWarpedMotionParamsAV1, 7).new do
          w = LibAV1::VAWarpedMotionParamsAV1.new
          w.wmtype = 0_u32
          w.wmmat = StaticArray[0_i32, 0_i32, 1_i32 << WARPEDMODEL_PREC_BITS, 0_i32, 0_i32, 1_i32 << WARPEDMODEL_PREC_BITS, 0_i32, 0_i32]
          w.invalid = 0_u8
          w
        end

        return {wm_arr, gm_params} if frame_is_intra

        prev_gm = if primary_ref_frame != PRIMARY_REF_NONE
                    @ref_slots[ref_frame_idx[primary_ref_frame]].gm_params
                  else
                    self.class.default_gm_params
                  end

        7.times do |ref|
          is_global = br.read_bool
          gm_type = 0
          if is_global
            is_rot_zoom = br.read_bool
            if is_rot_zoom
              gm_type = 2 # ROTZOOM
            else
              gm_type = br.read_bool ? 1 : 3 # TRANSLATION : AFFINE
            end
          end

          params = gm_params[ref]
          if gm_type >= 2
            params[2] = read_global_param(br, gm_type, 2, prev_gm[ref][2], allow_high_precision_mv)
            params[3] = read_global_param(br, gm_type, 3, prev_gm[ref][3], allow_high_precision_mv)
            if gm_type == 3
              params[4] = read_global_param(br, gm_type, 4, prev_gm[ref][4], allow_high_precision_mv)
              params[5] = read_global_param(br, gm_type, 5, prev_gm[ref][5], allow_high_precision_mv)
            else
              params[4] = -params[3]
              params[5] = params[2]
            end
          end
          if gm_type >= 1
            params[0] = read_global_param(br, gm_type, 0, prev_gm[ref][0], allow_high_precision_mv)
            params[1] = read_global_param(br, gm_type, 1, prev_gm[ref][1], allow_high_precision_mv)
          end
          gm_params[ref] = params

          w = wm_arr[ref]
          w.wmtype = gm_type.to_u32
          w.wmmat = StaticArray[params[0], params[1], params[2], params[3], params[4], params[5], 0_i32, 0_i32]
          w.invalid = 0_u8
          wm_arr[ref] = w
        end

        {wm_arr, gm_params}
      end

      private def read_global_param(br : BitReader, gm_type : Int32, idx : Int32, prev_val : Int32, hp_mv : Bool) : Int32
        abs_bits = GM_ABS_ALPHA_BITS
        prec_bits = GM_ALPHA_PREC_BITS
        if idx < 2
          if gm_type == 1 # TRANSLATION
            abs_bits = GM_ABS_TRANS_ONLY_BITS - (hp_mv ? 0 : 1)
            prec_bits = GM_TRANS_ONLY_PREC_BITS - (hp_mv ? 0 : 1)
          else
            abs_bits = GM_ABS_TRANS_BITS
            prec_bits = GM_TRANS_PREC_BITS
          end
        end
        prec_diff = WARPEDMODEL_PREC_BITS - prec_bits
        round = (idx % 3 == 2) ? (1 << WARPEDMODEL_PREC_BITS) : 0
        sub = (idx % 3 == 2) ? (1 << prec_bits) : 0
        mx = 1 << abs_bits
        r = (prev_val >> prec_diff) - sub
        val = decode_signed_subexp_with_ref(br, -mx, mx + 1, r)
        (val << prec_diff) + round
      end

      private def decode_signed_subexp_with_ref(br : BitReader, low : Int32, high : Int32, r : Int32) : Int32
        x = decode_unsigned_subexp_with_ref(br, high - low, r - low)
        x + low
      end

      private def decode_unsigned_subexp_with_ref(br : BitReader, mx : Int32, r : Int32) : Int32
        v = decode_subexp(br, mx)
        if (r << 1) <= mx
          inverse_recenter(r, v)
        else
          mx - 1 - inverse_recenter(mx - 1 - r, v)
        end
      end

      private def decode_subexp(br : BitReader, num_syms : Int32) : Int32
        i = 0; mk = 0; k = 3
        loop do
          b2 = i != 0 ? (k + i - 1) : k
          a = 1 << b2
          if num_syms <= mk + 3 * a
            return br.read_ns(num_syms - mk) + mk
          else
            if br.read_bool
              i += 1
              mk += a
            else
              return br.read_bits(b2) + mk
            end
          end
        end
      end

      private def inverse_recenter(r : Int32, v : Int32) : Int32
        if v > 2 * r
          v
        elsif v.even?
          r + (v >> 1)
        else
          r - ((v + 1) >> 1)
        end
      end

      private def read_film_grain_params(br : BitReader, seq : SequenceHeader, frame_type : Int32, show_frame : Bool, showable_frame : Bool) : LibAV1::VAFilmGrainStructAV1
        fg = LibAV1::VAFilmGrainStructAV1.new
        return fg unless seq.film_grain_params_present && (show_frame || showable_frame)

        apply_grain = br.read_bool
        return fg unless apply_grain

        grain_seed = br.read_bits(16).to_u16
        update_grain = (frame_type == FRAME_INTER) ? br.read_bool : true
        unless update_grain
          ref_idx = br.read_bits(3)
          fg = @ref_slots[ref_idx].film_grain
          fg.grain_seed = grain_seed
          return fg
        end

        fg.grain_seed = grain_seed
        num_y = br.read_bits(4)
        fg.num_y_points = num_y.to_u8
        pyv = StaticArray(UInt8, 14).new(0_u8)
        pys = StaticArray(UInt8, 14).new(0_u8)
        num_y.times do |i|
          v = br.read_bits(8).to_u8; s = br.read_bits(8).to_u8
          if i < 14
            pyv[i] = v; pys[i] = s
          end
        end
        fg.point_y_value = pyv
        fg.point_y_scaling = pys

        chroma_from_luma = seq.mono_chrome ? false : br.read_bool
        num_cb = 0; num_cr = 0
        pcbv = StaticArray(UInt8, 10).new(0_u8); pcbs = StaticArray(UInt8, 10).new(0_u8)
        pcrv = StaticArray(UInt8, 10).new(0_u8); pcrs = StaticArray(UInt8, 10).new(0_u8)
        unless seq.mono_chrome || chroma_from_luma
          num_cb = br.read_bits(4)
          num_cb.times do |i|
            v = br.read_bits(8).to_u8; s = br.read_bits(8).to_u8
            if i < 10
              pcbv[i] = v; pcbs[i] = s
            end
          end
          num_cr = br.read_bits(4)
          num_cr.times do |i|
            v = br.read_bits(8).to_u8; s = br.read_bits(8).to_u8
            if i < 10
              pcrv[i] = v; pcrs[i] = s
            end
          end
        end
        fg.num_cb_points = num_cb.to_u8
        fg.point_cb_value = pcbv; fg.point_cb_scaling = pcbs
        fg.num_cr_points = num_cr.to_u8
        fg.point_cr_value = pcrv; fg.point_cr_scaling = pcrs

        grain_scaling_minus_8 = br.read_bits(2)
        ar_coeff_lag = br.read_bits(2)
        num_pos_luma = 2 * ar_coeff_lag * (ar_coeff_lag + 1)
        num_pos_chroma = num_pos_luma + (num_y > 0 ? 1 : 0)

        ary = StaticArray(Int8, 24).new(0_i8)
        if num_y > 0
          num_pos_luma.times { |i| v = (br.read_bits(8) - 128).to_i8; ary[i] = v if i < 24 }
        end
        arcb = StaticArray(Int8, 25).new(0_i8)
        if chroma_from_luma || num_cb > 0
          num_pos_chroma.times { |i| v = (br.read_bits(8) - 128).to_i8; arcb[i] = v if i < 25 }
        end
        arcr = StaticArray(Int8, 25).new(0_i8)
        if chroma_from_luma || num_cr > 0
          num_pos_chroma.times { |i| v = (br.read_bits(8) - 128).to_i8; arcr[i] = v if i < 25 }
        end
        fg.ar_coeffs_y = ary; fg.ar_coeffs_cb = arcb; fg.ar_coeffs_cr = arcr

        ar_coeff_shift_minus_6 = br.read_bits(2)
        grain_scale_shift = br.read_bits(2)
        if num_cb > 0
          fg.cb_mult = br.read_bits(8).to_u8
          fg.cb_luma_mult = br.read_bits(8).to_u8
          fg.cb_offset = br.read_bits(9).to_u16
        end
        if num_cr > 0
          fg.cr_mult = br.read_bits(8).to_u8
          fg.cr_luma_mult = br.read_bits(8).to_u8
          fg.cr_offset = br.read_bits(9).to_u16
        end
        overlap_flag = br.read_bool
        clip_to_restricted = br.read_bool

        fgf = 1_u32
        fgf |= ((chroma_from_luma ? 1_u32 : 0_u32) << 1)
        fgf |= ((grain_scaling_minus_8 & 3).to_u32 << 2)
        fgf |= ((ar_coeff_lag & 3).to_u32 << 4)
        fgf |= ((ar_coeff_shift_minus_6 & 3).to_u32 << 6)
        fgf |= ((grain_scale_shift & 3).to_u32 << 8)
        fgf |= ((overlap_flag ? 1_u32 : 0_u32) << 10)
        fgf |= ((clip_to_restricted ? 1_u32 : 0_u32) << 11)
        fg.film_grain_info_fields = fgf
        fg
      end
    end
  end
{% end %}
