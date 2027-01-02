{% if flag?(:linux) %}
  module Kino::HW::VAAPI
    # AV1 VA-API encode structures matching <va/va_enc_av1.h>.
    lib LibEncAV1
      struct VAEncSequenceParameterBufferAV1
        seq_profile : UInt8
        seq_level_idx : UInt8
        seq_tier : UInt8
        hierarchical_flag : UInt8
        intra_period : UInt32
        ip_period : UInt32
        bits_per_second : UInt32
        seq_fields : UInt32
        order_hint_bits_minus_1 : UInt8
        _pad0 : StaticArray(UInt8, 3)
        va_reserved : StaticArray(UInt32, 16)
      end

      struct VAEncSegParamAV1
        seg_flags : UInt8
        segment_number : UInt8
        feature_data : StaticArray(StaticArray(Int16, 8), 8)
        feature_mask : StaticArray(UInt8, 8)
        _pad0 : UInt16
        va_reserved : StaticArray(UInt32, 4)
      end

      struct VAEncWarpedMotionParamsAV1
        wmtype : Int32
        wmmat : StaticArray(Int32, 8)
        invalid : UInt8
        _pad0 : StaticArray(UInt8, 3)
        va_reserved : StaticArray(UInt32, 4)
      end

      struct VAEncPictureParameterBufferAV1
        frame_width_minus_1 : UInt16
        frame_height_minus_1 : UInt16
        reconstructed_frame : UInt32
        coded_buf : UInt32
        reference_frames : StaticArray(UInt32, 8)
        ref_frame_idx : StaticArray(UInt8, 7)
        hierarchical_level_plus1 : UInt8
        primary_ref_frame : UInt8
        order_hint : UInt8
        refresh_frame_flags : UInt8
        reserved8bits1 : UInt8
        ref_frame_ctrl_l0 : UInt32
        ref_frame_ctrl_l1 : UInt32
        picture_flags : UInt32
        seg_id_block_size : UInt8
        num_tile_groups_minus1 : UInt8
        temporal_id : UInt8
        filter_level : StaticArray(UInt8, 2)
        filter_level_u : UInt8
        filter_level_v : UInt8
        loop_filter_flags : UInt8
        superres_scale_denominator : UInt8
        interpolation_filter : UInt8
        ref_deltas : StaticArray(Int8, 8)
        mode_deltas : StaticArray(Int8, 2)
        base_qindex : UInt8
        y_dc_delta_q : Int8
        u_dc_delta_q : Int8
        u_ac_delta_q : Int8
        v_dc_delta_q : Int8
        v_ac_delta_q : Int8
        min_base_qindex : UInt8
        max_base_qindex : UInt8
        qmatrix_flags : UInt16
        reserved16bits1 : UInt16
        mode_control_flags : UInt32
        segments : VAEncSegParamAV1
        tile_cols : UInt8
        tile_rows : UInt8
        reserved16bits2 : UInt16
        width_in_sbs_minus_1 : StaticArray(UInt16, 63)
        height_in_sbs_minus_1 : StaticArray(UInt16, 63)
        context_update_tile_id : UInt16
        cdef_damping_minus_3 : UInt8
        cdef_bits : UInt8
        cdef_y_strengths : StaticArray(UInt8, 8)
        cdef_uv_strengths : StaticArray(UInt8, 8)
        loop_restoration_flags : UInt16
        _pad0 : UInt16
        wm : StaticArray(VAEncWarpedMotionParamsAV1, 7)
        bit_offset_qindex : UInt32
        bit_offset_segmentation : UInt32
        bit_offset_loopfilter_params : UInt32
        bit_offset_cdef_params : UInt32
        size_in_bits_cdef_params : UInt32
        byte_offset_frame_hdr_obu_size : UInt32
        size_in_bits_frame_hdr_obu : UInt32
        tile_group_obu_hdr_info : UInt8
        number_skip_frames : UInt8
        reserved16bits3 : UInt16
        skip_frames_reduced_size : Int32
        va_reserved : StaticArray(UInt32, 16)
      end

      struct VAEncTileGroupBufferAV1
        tg_start : UInt8
        tg_end : UInt8
        _pad0 : UInt16
        va_reserved : StaticArray(UInt32, 4)
      end
    end

    # Raw MSB-first bit writer for AV1 OBUs (no emulation prevention bytes).
    class OBUBitWriter
      @bits = [] of Int32

      def bit_count : Int32
        @bits.size
      end

      def write_bits(val : Int32, n : Int32) : Nil
        (n - 1).downto(0) { |i| @bits << ((val >> i) & 1) }
      end

      def write_bool(v : Bool) : Nil
        @bits << (v ? 1 : 0)
      end

      # Wraps accumulated payload bits with AV1 trailing_bits(), OBU header, and fixed-size LEB128 size field.
      # Returns `{obu_bytes, bit_length_up_to_trailing_one_bit}`.
      def finish_obu_with_bit_len(obu_type : Int32, obu_size_bytes : Int32) : {Bytes, Int32}
        @bits << 1 # trailing_one_bit
        used_bits = (1 + obu_size_bytes) * 8 + @bits.size
        while (@bits.size & 7) != 0
          @bits << 0
        end
        payload_len = @bits.size // 8
        out = Bytes.new(1 + obu_size_bytes + payload_len)
        out[0] = ((obu_type << 3) | 0x02).to_u8 # obu_has_size_field = 1
        obu_size_bytes.times do |i|
          b = ((payload_len >> (i * 7)) & 0x7F).to_u8
          b |= 0x80_u8 if i < obu_size_bytes - 1
          out[1 + i] = b
        end
        payload_len.times do |i|
          b = 0_u8
          8.times { |j| b = (b << 1) | @bits[i * 8 + j].to_u8 }
          out[1 + obu_size_bytes + i] = b
        end
        {out, used_bits}
      end

      def finish_obu(obu_type : Int32, obu_size_bytes : Int32) : Bytes
        finish_obu_with_bit_len(obu_type, obu_size_bytes)[0]
      end
    end

    # AV1 Profile 0 (Main 8-bit & 10-bit 4:2:0) low-delay IPPP VA-API encode parameter builder.
    class AV1EncoderState
      getter width : Int32
      getter height : Int32
      getter fps : Int32
      getter bitrate : Int32
      getter bit_depth : Int32
      getter gop_size : Int32
      getter seq_header_obu : Bytes
      getter av1c_config : Bytes

      @level_idx : Int32
      @sb_cols : Int32
      @sb_rows : Int32
      @obu_size_bytes : Int32
      @tx_mode : Int32
      @use_cqp : Bool
      @frame_index : Int32 = 0
      @ref_surface : UInt32 = VA_INVALID_ID
      @ref_slot : Int32 = 0
      @curr_slot : Int32 = 0

      def initialize(
        @width : Int32,
        @height : Int32,
        @fps : Int32,
        @bitrate : Int32,
        *,
        obu_size_bytes_minus1 : Int32 = 3,
        tx_mode_support : Int32 = 4,
        @use_cqp : Bool = false,
        @bit_depth : Int32 = 8,
      )
        @gop_size = Math.max(1, @fps)
        @obu_size_bytes = obu_size_bytes_minus1 + 1
        @tx_mode = (tx_mode_support & 0x04) != 0 ? 2 : 1 # TX_MODE_SELECT : TX_MODE_LARGEST
        @sb_cols = (@width + 63) // 64
        @sb_rows = (@height + 63) // 64
        @level_idx = compute_level_idx(@width * @height)
        @seq_header_obu = build_seq_header_obu
        @av1c_config = build_av1c(@seq_header_obu)
      end

      def next_frame_params(recon_surfaces : Array(UInt32), coded_buf : UInt32)
        is_kf = (@frame_index % @gop_size) == 0
        if is_kf
          @ref_surface = VA_INVALID_ID
          @curr_slot = 0
          @ref_slot = 0
        else
          @curr_slot = 1 - @ref_slot
        end

        order_hint = (@frame_index % @gop_size) & 0xFF
        recon_surf = recon_surfaces[@curr_slot]
        base_qindex = 60

        seq = build_seq_param
        fh_obu, fh_bit_len, q_off, lf_off, cdef_off, cdef_bits = build_frame_header_obu(is_kf, order_hint, base_qindex)
        pic = build_pic_param(
          recon_surf, coded_buf, is_kf, order_hint, base_qindex,
          fh_bit_len, q_off, lf_off, cdef_off, cdef_bits,
        )
        tg = LibEncAV1::VAEncTileGroupBufferAV1.new
        tg.tg_start = 0_u8
        tg.tg_end = 0_u8

        @ref_surface = recon_surf
        @ref_slot = @curr_slot
        @frame_index += 1

        {is_kf, seq, pic, tg, fh_obu, fh_bit_len.to_u32}
      end

      private def compute_level_idx(pixels : Int32) : Int32
        if pixels <= 147_456
          0 # 2.0
        elsif pixels <= 278_784
          1 # 2.1
        elsif pixels <= 665_856
          4 # 3.0
        elsif pixels <= 1_065_024
          5 # 3.1
        elsif pixels <= 2_359_296
          8 # 4.0
        else
          12 # 5.0
        end
      end

      private def bit_length(v : Int32) : Int32
        return 1 if v <= 1
        n = 0
        x = v
        while x > 0
          n += 1
          x >>= 1
        end
        n
      end

      private def build_seq_param : LibEncAV1::VAEncSequenceParameterBufferAV1
        s = LibEncAV1::VAEncSequenceParameterBufferAV1.new
        s.seq_profile = 0_u8 # Main
        s.seq_level_idx = @level_idx.to_u8
        s.seq_tier = 0_u8
        s.hierarchical_flag = 0_u8
        s.intra_period = @gop_size.to_u32
        s.ip_period = 1_u32
        s.bits_per_second = @use_cqp ? 0_u32 : @bitrate.to_u32

        sf = 0_u32
        sf |= (1_u32 << 8)                      # enable_order_hint = 1
        sf |= (1_u32 << 12)                     # enable_cdef = 1
        sf |= (2_u32 << 14) if @bit_depth == 10 # bit_depth_minus8 = 2 (10-bit)
        sf |= (1_u32 << 17)                     # subsampling_x = 1
        sf |= (1_u32 << 18)                     # subsampling_y = 1
        s.seq_fields = sf
        s.order_hint_bits_minus_1 = 7_u8
        s
      end

      private def build_seq_header_obu : Bytes
        bw = OBUBitWriter.new
        bw.write_bits(0, 3)          # seq_profile = 0 (Main)
        bw.write_bits(0, 1)          # still_picture
        bw.write_bits(0, 1)          # reduced_still_picture_header
        bw.write_bits(0, 1)          # timing_info_present_flag
        bw.write_bits(0, 1)          # initial_display_delay_present_flag
        bw.write_bits(0, 5)          # operating_points_cnt_minus_1
        bw.write_bits(0, 12)         # operating_point_idc[0]
        bw.write_bits(@level_idx, 5) # seq_level_idx[0]
        if @level_idx > 7
          bw.write_bits(0, 1) # seq_tier[0]
        end

        w_bits = bit_length(@width - 1)
        h_bits = bit_length(@height - 1)
        bw.write_bits(w_bits - 1, 4)
        bw.write_bits(h_bits - 1, 4)
        bw.write_bits(@width - 1, w_bits)
        bw.write_bits(@height - 1, h_bits)

        bw.write_bits(0, 1) # frame_id_numbers_present_flag
        bw.write_bits(0, 1) # use_128x128_superblock = 0 (64x64)
        bw.write_bits(0, 1) # enable_filter_intra
        bw.write_bits(0, 1) # enable_intra_edge_filter
        bw.write_bits(0, 1) # enable_interintra_compound
        bw.write_bits(0, 1) # enable_masked_compound
        bw.write_bits(0, 1) # enable_warped_motion
        bw.write_bits(0, 1) # enable_dual_filter
        bw.write_bits(1, 1) # enable_order_hint = 1
        bw.write_bits(0, 1) # enable_jnt_comp
        bw.write_bits(0, 1) # enable_ref_frame_mvs
        bw.write_bits(0, 1) # seq_choose_screen_content_tools
        bw.write_bits(0, 1) # seq_force_screen_content_tools = 0
        bw.write_bits(7, 3) # order_hint_bits_minus_1 = 7
        bw.write_bits(0, 1) # enable_superres
        bw.write_bits(1, 1) # enable_cdef = 1
        bw.write_bits(0, 1) # enable_restoration

        # color_config()
        bw.write_bits(@bit_depth == 10 ? 1 : 0, 1) # high_bitdepth (1=10-bit, 0=8-bit)
        bw.write_bits(0, 1)                        # mono_chrome = 0
        bw.write_bits(0, 1)                        # color_description_present_flag = 0
        bw.write_bits(0, 1)                        # color_range = 0 (limited)
        bw.write_bits(0, 2)                        # chroma_sample_position = 0 (CSP_UNKNOWN)
        bw.write_bits(0, 1)                        # separate_uv_delta_q = 0

        bw.write_bits(0, 1)               # film_grain_params_present = 0
        bw.finish_obu(1, @obu_size_bytes) # OBU_SEQUENCE_HEADER = 1
      end

      private def build_frame_header_obu(is_kf : Bool, order_hint : Int32, base_qindex : Int32)
        hdr_bits = (1 + @obu_size_bytes) * 8
        bw = OBUBitWriter.new

        bw.write_bits(0, 1)             # show_existing_frame = 0
        bw.write_bits(is_kf ? 0 : 1, 2) # frame_type: 0=KEY, 1=INTER
        bw.write_bits(1, 1)             # show_frame = 1

        unless is_kf
          bw.write_bits(0, 1) # error_resilient_mode = 0
        end

        bw.write_bits(0, 1)                 # disable_cdf_update = 0
        bw.write_bits(0, 1)                 # frame_size_override_flag = 0 (always coded except SWITCH_FRAME)
        bw.write_bits(order_hint & 0xFF, 8) # order_hint

        unless is_kf
          bw.write_bits(@ref_slot, 3)       # primary_ref_frame
          bw.write_bits(1 << @curr_slot, 8) # refresh_frame_flags
        end

        if is_kf
          # frame_size() (frame_size_override_flag == 0 -> 0 bits)
          # render_size()
          bw.write_bits(0, 1) # render_and_frame_size_different = 0
        else
          bw.write_bits(0, 1)                     # frame_refs_short_signaling = 0
          7.times { bw.write_bits(@ref_slot, 3) } # ref_frame_idx[0..6]
          # frame_size() (0 bits) + render_size()
          bw.write_bits(0, 1) # render_and_frame_size_different = 0
          bw.write_bits(0, 1) # allow_high_precision_mv = 0
          # read_interpolation_filter()
          bw.write_bits(0, 1) # is_filter_switchable = 0
          bw.write_bits(0, 2) # interpolation_filter = 0 (EIGHTTAP)
          bw.write_bits(0, 1) # is_motion_mode_switchable = 0
        end

        bw.write_bits(0, 1) # disable_frame_end_update_cdf = 0

        # tile_info() — 1x1 tile
        bw.write_bits(1, 1)                 # uniform_tile_spacing_flag = 1
        bw.write_bits(0, 1) if @sb_cols > 1 # increment_tile_cols_log2 = 0
        bw.write_bits(0, 1) if @sb_rows > 1 # increment_tile_rows_log2 = 0

        # quantization_params()
        bit_offset_qindex = hdr_bits + bw.bit_count
        bw.write_bits(base_qindex, 8) # base_q_idx
        bw.write_bits(0, 1)           # DeltaQYDc coded = 0
        bw.write_bits(0, 1)           # DeltaQUDc coded = 0
        bw.write_bits(0, 1)           # DeltaQUAc coded = 0
        bw.write_bits(0, 1)           # using_qmatrix = 0

        # segmentation_params()
        bw.write_bits(0, 1) # segmentation_enabled = 0

        # delta_q_params()
        bw.write_bits(0, 1) # delta_q_present = 0

        # loop_filter_params()
        bit_offset_lf = hdr_bits + bw.bit_count
        bw.write_bits(0, 6) # loop_filter_level[0]
        bw.write_bits(0, 6) # loop_filter_level[1]
        bw.write_bits(0, 3) # loop_filter_sharpness
        bw.write_bits(0, 1) # loop_filter_delta_enabled = 0

        # cdef_params() (enable_cdef == 1)
        bit_offset_cdef = hdr_bits + bw.bit_count
        bw.write_bits(0, 2) # cdef_damping_minus_3
        bw.write_bits(0, 2) # cdef_bits = 0 (1 entry)
        bw.write_bits(0, 4) # cdef_y_pri_strength[0]
        bw.write_bits(0, 2) # cdef_y_sec_strength[0]
        bw.write_bits(0, 4) # cdef_uv_pri_strength[0]
        bw.write_bits(0, 2) # cdef_uv_sec_strength[0]
        size_in_bits_cdef = (hdr_bits + bw.bit_count) - bit_offset_cdef

        # read_tx_mode()
        bw.write_bool(@tx_mode == 2) # tx_mode_select

        # frame_reference_mode()
        unless is_kf
          bw.write_bits(0, 1) # reference_select = 0 (single ref)
        end

        bw.write_bits(0, 1) # reduced_tx_set = 0

        # global_motion_params()
        unless is_kf
          7.times { bw.write_bits(0, 1) } # is_global = 0
        end

        obu, bit_len = bw.finish_obu_with_bit_len(3, @obu_size_bytes) # OBU_FRAME_HEADER = 3
        {obu, bit_len, bit_offset_qindex, bit_offset_lf, bit_offset_cdef, size_in_bits_cdef}
      end

      private def build_pic_param(
        recon_surf : UInt32,
        coded_buf : UInt32,
        is_kf : Bool,
        order_hint : Int32,
        base_qindex : Int32,
        fh_bit_len : Int32,
        bit_offset_qindex : Int32,
        bit_offset_lf : Int32,
        bit_offset_cdef : Int32,
        size_in_bits_cdef : Int32,
      ) : LibEncAV1::VAEncPictureParameterBufferAV1
        p = LibEncAV1::VAEncPictureParameterBufferAV1.new
        p.frame_width_minus_1 = (@width - 1).to_u16
        p.frame_height_minus_1 = (@height - 1).to_u16
        p.reconstructed_frame = recon_surf
        p.coded_buf = coded_buf

        refs = StaticArray(UInt32, 8).new(VA_INVALID_ID)
        ref_idxs = StaticArray(UInt8, 7).new(0_u8)
        if !is_kf && @ref_surface != VA_INVALID_ID
          refs[@ref_slot] = @ref_surface
          7.times { |i| ref_idxs[i] = @ref_slot.to_u8 }
          p.ref_frame_ctrl_l0 = 1_u32 # search_idx0 = AV1_REF_FRAME_LAST (1)
        end
        p.reference_frames = refs
        p.ref_frame_idx = ref_idxs
        p.primary_ref_frame = is_kf ? 7_u8 : @ref_slot.to_u8 # 7 = PRIMARY_REF_NONE
        p.order_hint = (order_hint & 0xFF).to_u8
        p.refresh_frame_flags = is_kf ? 0xFF_u8 : (1_u8 << @curr_slot)

        pf = 0_u32
        pf |= (is_kf ? 0_u32 : 1_u32) # frame_type: 0=KEY, 1=INTER
        pf |= (1_u32 << 2) if is_kf   # error_resilient_mode = 1 on keyframe
        p.picture_flags = pf

        p.ref_deltas = StaticArray[1_i8, 0_i8, 0_i8, 0_i8, -1_i8, 0_i8, -1_i8, -1_i8]
        p.base_qindex = base_qindex.to_u8
        unless @use_cqp
          p.min_base_qindex = 12_u8
          p.max_base_qindex = 220_u8
        end

        mcf = 0_u32
        mcf |= (@tx_mode.to_u32 << 7) # tx_mode (bits 7..8)
        p.mode_control_flags = mcf

        p.tile_cols = 1_u8
        p.tile_rows = 1_u8
        w_sbs = StaticArray(UInt16, 63).new(0_u16)
        h_sbs = StaticArray(UInt16, 63).new(0_u16)
        w_sbs[0] = (@sb_cols - 1).to_u16
        h_sbs[0] = (@sb_rows - 1).to_u16
        p.width_in_sbs_minus_1 = w_sbs
        p.height_in_sbs_minus_1 = h_sbs

        unless @use_cqp
          p.bit_offset_qindex = bit_offset_qindex.to_u32
          p.bit_offset_loopfilter_params = bit_offset_lf.to_u32
          p.bit_offset_cdef_params = bit_offset_cdef.to_u32
          p.size_in_bits_cdef_params = size_in_bits_cdef.to_u32
          p.size_in_bits_frame_hdr_obu = fh_bit_len.to_u32
          p.byte_offset_frame_hdr_obu_size = ((is_kf ? @seq_header_obu.size : 0) + 1).to_u32
        end

        p.tile_group_obu_hdr_info = 0x02_u8 # obu_has_size_field = 1
        p
      end

      private def build_av1c(seq_obu : Bytes) : Bytes
        out = Bytes.new(4 + seq_obu.size)
        out[0] = 0x81_u8                              # marker=1, version=1
        out[1] = (@level_idx & 0x1F).to_u8            # seq_profile=0, seq_level_idx_0
        out[2] = @bit_depth == 10 ? 0x4C_u8 : 0x0C_u8 # tier=0, high_bitdepth, twelve_bit=0, monochrome=0, subsampling_x=1, subsampling_y=1, csp=0
        out[3] = 0x00_u8
        out[4, seq_obu.size].copy_from(seq_obu)
        out
      end
    end
  end
{% end %}
