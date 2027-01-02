{% if flag?(:linux) %}
  module Kino::HW::VAAPI
    # HEVC VA-API encode structures matching <va/va_enc_hevc.h>.
    lib LibEncHEVC
      struct VAEncSequenceParameterBufferHEVC
        general_profile_idc : UInt8
        general_level_idc : UInt8
        general_tier_flag : UInt8
        _pad0 : UInt8
        intra_period : UInt32
        intra_idr_period : UInt32
        ip_period : UInt32
        bits_per_second : UInt32
        pic_width_in_luma_samples : UInt16
        pic_height_in_luma_samples : UInt16
        seq_fields : UInt32
        log2_min_luma_coding_block_size_minus3 : UInt8
        log2_diff_max_min_luma_coding_block_size : UInt8
        log2_min_transform_block_size_minus2 : UInt8
        log2_diff_max_min_transform_block_size : UInt8
        max_transform_hierarchy_depth_inter : UInt8
        max_transform_hierarchy_depth_intra : UInt8
        _pad1 : UInt16
        pcm_sample_bit_depth_luma_minus1 : UInt32
        pcm_sample_bit_depth_chroma_minus1 : UInt32
        log2_min_pcm_luma_coding_block_size_minus3 : UInt32
        log2_max_pcm_luma_coding_block_size_minus3 : UInt32
        vui_parameters_present_flag : UInt8
        _pad2 : StaticArray(UInt8, 3)
        vui_fields : UInt32
        aspect_ratio_idc : UInt8
        _pad3 : StaticArray(UInt8, 3)
        sar_width : UInt32
        sar_height : UInt32
        vui_num_units_in_tick : UInt32
        vui_time_scale : UInt32
        min_spatial_segmentation_idc : UInt16
        max_bytes_per_pic_denom : UInt8
        max_bits_per_min_cu_denom : UInt8
        scc_fields : UInt32
        va_reserved : StaticArray(UInt32, 7)
      end

      struct VAEncPictureParameterBufferHEVC
        decoded_curr_pic : LibHEVC::VAPictureHEVC
        reference_frames : StaticArray(LibHEVC::VAPictureHEVC, 15)
        coded_buf : UInt32
        collocated_ref_pic_index : UInt8
        last_picture : UInt8
        pic_init_qp : UInt8
        diff_cu_qp_delta_depth : UInt8
        pps_cb_qp_offset : Int8
        pps_cr_qp_offset : Int8
        num_tile_columns_minus1 : UInt8
        num_tile_rows_minus1 : UInt8
        column_width_minus1 : StaticArray(UInt8, 19)
        row_height_minus1 : StaticArray(UInt8, 21)
        log2_parallel_merge_level_minus2 : UInt8
        ctu_max_bitsize_allowed : UInt8
        num_ref_idx_l0_default_active_minus1 : UInt8
        num_ref_idx_l1_default_active_minus1 : UInt8
        slice_pic_parameter_set_id : UInt8
        nal_unit_type : UInt8
        _pad0 : UInt16
        pic_fields : UInt32
        hierarchical_level_plus1 : UInt8
        va_byte_reserved : UInt8
        scc_fields : UInt16
        va_reserved : StaticArray(UInt32, 15)
      end

      struct VAEncSliceParameterBufferHEVC
        slice_segment_address : UInt32
        num_ctu_in_slice : UInt32
        slice_type : UInt8
        slice_pic_parameter_set_id : UInt8
        num_ref_idx_l0_active_minus1 : UInt8
        num_ref_idx_l1_active_minus1 : UInt8
        ref_pic_list0 : StaticArray(LibHEVC::VAPictureHEVC, 15)
        ref_pic_list1 : StaticArray(LibHEVC::VAPictureHEVC, 15)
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
        max_num_merge_cand : UInt8
        slice_qp_delta : Int8
        slice_cb_qp_offset : Int8
        slice_cr_qp_offset : Int8
        slice_beta_offset_div2 : Int8
        slice_tc_offset_div2 : Int8
        slice_fields : UInt32
        pred_weight_table_bit_offset : UInt32
        pred_weight_table_bit_length : UInt32
        va_reserved : StaticArray(UInt32, 6)
      end
    end

    # HEVC Main (8-bit) and Main 10 (10-bit) 4:2:0 low-delay IPPP VA-API encode parameter builder.
    class HEVCEncoderState
      getter width : Int32
      getter height : Int32
      getter aligned_width : Int32
      getter aligned_height : Int32
      getter fps : Int32
      getter bitrate : Int32
      getter bit_depth : Int32
      getter gop_size : Int32
      getter vps_nal : Bytes
      getter sps_nal : Bytes
      getter pps_nal : Bytes
      getter vps_sps_pps_annex_b : Bytes
      getter hvcc_config : Bytes

      @amp_enabled : Bool
      @strong_intra_smoothing : Bool
      @level_idc : Int32
      @ctu_w : Int32
      @ctu_h : Int32
      @frame_index : Int32 = 0
      @ref_surface : UInt32 = VA_INVALID_ID
      @ref_poc : Int32 = 0
      @recon_slot : Int32 = 0

      def initialize(@width : Int32, @height : Int32, @fps : Int32, @bitrate : Int32, *, @amp_enabled : Bool = true, @strong_intra_smoothing : Bool = false, @bit_depth : Int32 = 8)
        # Align to 16 (multiple of min CU size 8 and chroma 2) and >= 128 for hardware HEVC LP min size.
        @aligned_width = Math.max(128, (@width + 15) & ~15)
        @aligned_height = Math.max(128, (@height + 15) & ~15)
        @ctu_w = (@aligned_width + 63) // 64
        @ctu_h = (@aligned_height + 63) // 64
        @gop_size = Math.max(1, @fps)
        @level_idc = compute_level_idc(@aligned_width * @aligned_height, @fps)

        @vps_nal = build_vps_nal
        @sps_nal = build_sps_nal
        @pps_nal = build_pps_nal

        io = IO::Memory.new
        io.write(Bytes[0_u8, 0_u8, 0_u8, 1_u8]); io.write(@vps_nal)
        io.write(Bytes[0_u8, 0_u8, 0_u8, 1_u8]); io.write(@sps_nal)
        io.write(Bytes[0_u8, 0_u8, 0_u8, 1_u8]); io.write(@pps_nal)
        @vps_sps_pps_annex_b = io.to_slice

        @hvcc_config = build_hvcc(@vps_nal, @sps_nal, @pps_nal)
      end

      def next_frame_params(recon_surfaces : Array(UInt32), coded_buf : UInt32)
        is_idr = (@frame_index % @gop_size) == 0
        if is_idr
          @ref_surface = VA_INVALID_ID
        end

        poc = @frame_index % @gop_size
        recon_surf = recon_surfaces[@recon_slot]

        seq = build_seq_param
        pic = build_pic_param(recon_surf, coded_buf, is_idr, poc)
        slice = build_slice_param(is_idr)
        slice_hdr = build_slice_header_annex_b(is_idr, poc)

        @ref_surface = recon_surf
        @ref_poc = poc
        @recon_slot = (@recon_slot + 1) % recon_surfaces.size
        @frame_index += 1

        {is_idr, seq, pic, slice, slice_hdr}
      end

      private def compute_level_idc(luma_samples : Int32, fps : Int32) : Int32
        if luma_samples <= 122_880
          60 # Level 2.0
        elsif luma_samples <= 552_960
          90 # Level 3.0
        elsif luma_samples <= 2_228_224
          120 # Level 4.0
        else
          153 # Level 5.1
        end
      end

      private def build_seq_param : LibEncHEVC::VAEncSequenceParameterBufferHEVC
        is_10bit = @bit_depth == 10
        bd_minus8 = is_10bit ? 2_u32 : 0_u32
        s = LibEncHEVC::VAEncSequenceParameterBufferHEVC.new
        s.general_profile_idc = is_10bit ? 2_u8 : 1_u8 # Main 10 (2) : Main (1)
        s.general_level_idc = @level_idc.to_u8
        s.general_tier_flag = 0_u8
        s.intra_period = @gop_size.to_u32
        s.intra_idr_period = @gop_size.to_u32
        s.ip_period = 1_u32
        s.bits_per_second = @bitrate.to_u32
        s.pic_width_in_luma_samples = @aligned_width.to_u16
        s.pic_height_in_luma_samples = @aligned_height.to_u16

        sf = 0_u32
        sf |= 1_u32          # chroma_format_idc = 1 (4:2:0)
        sf |= bd_minus8 << 3 # bit_depth_luma_minus8
        sf |= bd_minus8 << 6 # bit_depth_chroma_minus8
        sf |= (1_u32 << 10) if @strong_intra_smoothing
        sf |= (1_u32 << 11) if @amp_enabled
        sf |= (1_u32 << 16) # low_delay_seq
        s.seq_fields = sf

        s.log2_min_luma_coding_block_size_minus3 = 0_u8   # 8x8 min CB
        s.log2_diff_max_min_luma_coding_block_size = 3_u8 # 64x64 max CTU
        s.log2_min_transform_block_size_minus2 = 0_u8     # 4x4 min TB
        s.log2_diff_max_min_transform_block_size = 3_u8   # 32x32 max TB
        s.max_transform_hierarchy_depth_inter = 2_u8
        s.max_transform_hierarchy_depth_intra = 2_u8
        s.vui_parameters_present_flag = 0_u8
        s
      end

      private def build_pic_param(recon_surf : UInt32, coded_buf : UInt32, is_idr : Bool, poc : Int32) : LibEncHEVC::VAEncPictureParameterBufferHEVC
        p = LibEncHEVC::VAEncPictureParameterBufferHEVC.new
        curr = LibHEVC::VAPictureHEVC.new
        curr.picture_id = recon_surf
        curr.pic_order_cnt = poc
        curr.flags = 0_u32
        p.decoded_curr_pic = curr

        refs = StaticArray(LibHEVC::VAPictureHEVC, 15).new(HEVCContext.invalid_va_pic)
        if !is_idr && @ref_surface != VA_INVALID_ID
          r0 = LibHEVC::VAPictureHEVC.new
          r0.picture_id = @ref_surface
          r0.pic_order_cnt = @ref_poc
          r0.flags = 0x00000010_u32 # VA_PICTURE_HEVC_RPS_ST_CURR_BEFORE
          refs[0] = r0
        end
        p.reference_frames = refs
        p.coded_buf = coded_buf
        p.collocated_ref_pic_index = 0xFF_u8
        p.last_picture = 0_u8
        p.pic_init_qp = 22_u8
        p.diff_cu_qp_delta_depth = 3_u8
        p.num_ref_idx_l0_default_active_minus1 = 0_u8
        p.num_ref_idx_l1_default_active_minus1 = 0_u8
        p.slice_pic_parameter_set_id = 0_u8
        p.nal_unit_type = is_idr ? 19_u8 : 1_u8 # IDR_W_RADL : TRAIL_R

        pf = 0_u32
        pf |= (is_idr ? 1_u32 : 0_u32)        # idr_pic_flag
        pf |= ((is_idr ? 1_u32 : 2_u32) << 1) # coding_type: 1=I, 2=P
        pf |= (1_u32 << 4)                    # reference_pic_flag = 1
        pf |= (1_u32 << 9)                    # cu_qp_delta_enabled_flag = 1
        pf |= (1_u32 << 16)                   # pps_loop_filter_across_slices_enabled_flag = 1
        p.pic_fields = pf
        p
      end

      private def build_slice_param(is_idr : Bool) : LibEncHEVC::VAEncSliceParameterBufferHEVC
        sl = LibEncHEVC::VAEncSliceParameterBufferHEVC.new
        sl.slice_segment_address = 0_u32
        sl.num_ctu_in_slice = (@ctu_w * @ctu_h).to_u32
        sl.slice_type = is_idr ? 2_u8 : 1_u8 # HEVC: 2=I, 1=P
        sl.slice_pic_parameter_set_id = 0_u8
        sl.num_ref_idx_l0_active_minus1 = 0_u8
        sl.num_ref_idx_l1_active_minus1 = 0_u8

        l0 = StaticArray(LibHEVC::VAPictureHEVC, 15).new(HEVCContext.invalid_va_pic)
        l1 = StaticArray(LibHEVC::VAPictureHEVC, 15).new(HEVCContext.invalid_va_pic)
        if !is_idr && @ref_surface != VA_INVALID_ID
          r0 = LibHEVC::VAPictureHEVC.new
          r0.picture_id = @ref_surface
          r0.pic_order_cnt = @ref_poc
          r0.flags = 0x00000010_u32 # VA_PICTURE_HEVC_RPS_ST_CURR_BEFORE
          l0[0] = r0
        end
        sl.ref_pic_list0 = l0
        sl.ref_pic_list1 = l1
        sl.max_num_merge_cand = 5_u8
        sl.slice_qp_delta = 0_i8

        sf = 0_u32
        sf |= 1_u32         # last_slice_of_pic_flag
        sf |= (1_u32 << 12) # slice_loop_filter_across_slices_enabled_flag
        sl.slice_fields = sf
        sl
      end

      private def write_ptl(bw : NALBitWriter) : Nil
        is_10bit = @bit_depth == 10
        bw.write_bits(0, 2)                                 # general_profile_space
        bw.write_bits(0, 1)                                 # general_tier_flag
        bw.write_bits(is_10bit ? 2 : 1, 5)                  # general_profile_idc: Main 10 (2) : Main (1)
        bw.write_bits(is_10bit ? (1 << 29) : (1 << 30), 32) # general_profile_compatibility_flag
        bw.write_bits(1, 1)                                 # general_progressive_source_flag
        bw.write_bits(0, 1)                                 # general_interlaced_source_flag
        bw.write_bits(1, 1)                                 # general_non_packed_constraint_flag
        bw.write_bits(1, 1)                                 # general_frame_only_constraint_flag
        bw.write_bits(0, 32)
        bw.write_bits(0, 12) # 44 reserved constraint bits
        bw.write_bits(@level_idc, 8)
      end

      private def build_vps_nal : Bytes
        bw = NALBitWriter.new
        bw.write_bits(0, 4)       # vps_video_parameter_set_id
        bw.write_bits(1, 1)       # vps_base_layer_internal_flag
        bw.write_bits(1, 1)       # vps_base_layer_available_flag
        bw.write_bits(0, 6)       # vps_max_layers_minus1
        bw.write_bits(0, 3)       # vps_max_sub_layers_minus1
        bw.write_bits(1, 1)       # vps_temporal_id_nesting_flag
        bw.write_bits(0xFFFF, 16) # vps_reserved_0xffff_16bits
        write_ptl(bw)
        bw.write_bits(0, 1) # vps_sub_layer_ordering_info_present_flag
        bw.write_ue(1)      # vps_max_dec_pic_buffering_minus1[0]
        bw.write_ue(0)      # vps_max_num_reorder_pics[0]
        bw.write_ue(0)      # vps_max_latency_increase_plus1[0]
        bw.write_bits(0, 6) # vps_max_layer_id
        bw.write_ue(0)      # vps_num_layer_sets_minus1
        bw.write_bits(0, 1) # vps_timing_info_present_flag
        bw.write_bits(0, 1) # vps_extension_flag
        bw.finish_nal(Bytes[(32_u8 << 1), 1_u8])
      end

      private def build_sps_nal : Bytes
        bw = NALBitWriter.new
        bw.write_bits(0, 4) # sps_video_parameter_set_id
        bw.write_bits(0, 3) # sps_max_sub_layers_minus1
        bw.write_bits(1, 1) # sps_temporal_id_nesting_flag
        write_ptl(bw)
        bw.write_ue(0) # sps_seq_parameter_set_id
        bw.write_ue(1) # chroma_format_idc = 4:2:0
        bw.write_ue(@aligned_width)
        bw.write_ue(@aligned_height)

        cr = (@aligned_width - @width) // 2
        cb = (@aligned_height - @height) // 2
        if cr > 0 || cb > 0
          bw.write_bits(1, 1)
          bw.write_ue(0); bw.write_ue(cr)
          bw.write_ue(0); bw.write_ue(cb)
        else
          bw.write_bits(0, 1)
        end

        bd_minus8 = @bit_depth == 10 ? 2 : 0
        bw.write_ue(bd_minus8)      # bit_depth_luma_minus8
        bw.write_ue(bd_minus8)      # bit_depth_chroma_minus8
        bw.write_ue(4)              # log2_max_pic_order_cnt_lsb_minus4 (8 bits)
        bw.write_bits(0, 1)         # sps_sub_layer_ordering_info_present_flag
        bw.write_ue(1)              # sps_max_dec_pic_buffering_minus1[0]
        bw.write_ue(0)              # sps_max_num_reorder_pics[0]
        bw.write_ue(0)              # sps_max_latency_increase_plus1[0]
        bw.write_ue(0)              # log2_min_luma_coding_block_size_minus3 (8)
        bw.write_ue(3)              # log2_diff_max_min_luma_coding_block_size (64)
        bw.write_ue(0)              # log2_min_luma_transform_block_size_minus2 (4)
        bw.write_ue(3)              # log2_diff_max_min_luma_transform_block_size (32)
        bw.write_ue(2)              # max_transform_hierarchy_depth_inter
        bw.write_ue(2)              # max_transform_hierarchy_depth_intra
        bw.write_bits(0, 1)         # scaling_list_enabled_flag
        bw.write_bool(@amp_enabled) # amp_enabled_flag
        bw.write_bits(0, 1)         # sample_adaptive_offset_enabled_flag
        bw.write_bits(0, 1)         # pcm_enabled_flag
        bw.write_ue(1)              # num_short_term_ref_pic_sets = 1
        # st_rps[0]: 1 negative ref (-1, used=1), 0 positive refs
        bw.write_ue(1)                         # num_negative_pics
        bw.write_ue(0)                         # num_positive_pics
        bw.write_ue(0)                         # delta_poc_s0_minus1[0] = 0 -> delta = -1
        bw.write_bits(1, 1)                    # used_by_curr_pic_s0_flag[0] = 1
        bw.write_bits(0, 1)                    # long_term_ref_pics_present_flag
        bw.write_bits(0, 1)                    # sps_temporal_mvp_enabled_flag
        bw.write_bool(@strong_intra_smoothing) # strong_intra_smoothing_enabled_flag
        bw.write_bits(0, 1)                    # vui_parameters_present_flag
        bw.write_bits(0, 1)                    # sps_extension_present_flag
        bw.finish_nal(Bytes[(33_u8 << 1), 1_u8])
      end

      private def build_pps_nal : Bytes
        bw = NALBitWriter.new
        bw.write_ue(0)      # pps_pic_parameter_set_id
        bw.write_ue(0)      # pps_seq_parameter_set_id
        bw.write_bits(0, 1) # dependent_slice_segments_enabled_flag
        bw.write_bits(0, 1) # output_flag_present_flag
        bw.write_bits(0, 3) # num_extra_slice_header_bits
        bw.write_bits(0, 1) # sign_data_hiding_enabled_flag
        bw.write_bits(0, 1) # cabac_init_present_flag
        bw.write_ue(0)      # num_ref_idx_l0_default_active_minus1
        bw.write_ue(0)      # num_ref_idx_l1_default_active_minus1
        bw.write_se(-4)     # init_qp_minus26 (22 - 26 = -4)
        bw.write_bits(0, 1) # constrained_intra_pred_flag
        bw.write_bits(0, 1) # transform_skip_enabled_flag
        bw.write_bits(1, 1) # cu_qp_delta_enabled_flag
        bw.write_ue(3)      # diff_cu_qp_delta_depth
        bw.write_se(0)      # pps_cb_qp_offset
        bw.write_se(0)      # pps_cr_qp_offset
        bw.write_bits(0, 1) # pps_slice_chroma_qp_offsets_present_flag
        bw.write_bits(0, 1) # weighted_pred_flag
        bw.write_bits(0, 1) # weighted_bipred_flag
        bw.write_bits(0, 1) # transquant_bypass_enabled_flag
        bw.write_bits(0, 1) # tiles_enabled_flag
        bw.write_bits(0, 1) # entropy_coding_sync_enabled_flag
        bw.write_bits(1, 1) # pps_loop_filter_across_slices_enabled_flag
        bw.write_bits(0, 1) # deblocking_filter_control_present_flag
        bw.write_bits(0, 1) # pps_scaling_list_data_present_flag
        bw.write_bits(0, 1) # lists_modification_present_flag
        bw.write_ue(0)      # log2_parallel_merge_level_minus2
        bw.write_bits(0, 1) # slice_segment_header_extension_present_flag
        bw.write_bits(0, 1) # pps_extension_present_flag
        bw.finish_nal(Bytes[(34_u8 << 1), 1_u8])
      end

      private def build_slice_header_annex_b(is_idr : Bool, poc : Int32) : Bytes
        nal_type = is_idr ? 19_u8 : 1_u8 # IDR_W_RADL : TRAIL_R
        bw = NALBitWriter.new
        bw.write_bits(1, 1) # first_slice_segment_in_pic_flag
        if is_idr
          bw.write_bits(0, 1) # no_output_of_prior_pics_flag
        end
        bw.write_ue(0)              # slice_pic_parameter_set_id
        bw.write_ue(is_idr ? 2 : 1) # slice_type: 2=I, 1=P
        unless is_idr
          bw.write_bits(poc & 0xFF, 8) # slice_pic_order_cnt_lsb (8 bits)
          bw.write_bits(1, 1)          # short_term_ref_pic_set_sps_flag (uses st_rps[0])
          bw.write_bits(0, 1)          # num_ref_idx_active_override_flag
          bw.write_ue(0)               # five_minus_max_num_merge_cand (5 - 0 = 5)
        end
        bw.write_se(0)      # slice_qp_delta
        bw.write_bits(1, 1) # slice_loop_filter_across_slices_enabled_flag
        nal = bw.finish_nal(Bytes[(nal_type << 1), 1_u8])
        out = Bytes.new(4 + nal.size)
        out[3] = 1_u8
        out[4, nal.size].copy_from(nal)
        out
      end

      private def build_hvcc(vps : Bytes, sps : Bytes, pps : Bytes) : Bytes
        is_10bit = @bit_depth == 10
        bd_byte = is_10bit ? 0xFA_u8 : 0xF8_u8
        io = IO::Memory.new
        be = IO::ByteFormat::BigEndian
        io.write_byte(1_u8)                                              # configurationVersion
        io.write_byte(is_10bit ? 2_u8 : 1_u8)                            # general_profile_idc: Main 10 (2) : Main (1)
        io.write_bytes(is_10bit ? 0x2000_0000_u32 : 0x4000_0000_u32, be) # general_profile_compatibility_flags
        io.write(Bytes[0xB0_u8, 0_u8, 0_u8, 0_u8, 0_u8, 0_u8])           # constraint_indicator_flags
        io.write_byte(@level_idc.to_u8)
        io.write_bytes(0xF000_u16, be) # min_spatial_segmentation_idc
        io.write_byte(0xFC_u8)         # parallelismType
        io.write_byte(0xFD_u8)         # chromaFormat = 1 (4:2:0)
        io.write_byte(bd_byte)         # bitDepthLumaMinus8
        io.write_byte(bd_byte)         # bitDepthChromaMinus8
        io.write_bytes(0_u16, be)      # avgFrameRate
        io.write_byte(0x0F_u8)         # lengthSizeMinusOne = 3 (4-byte NAL length)
        io.write_byte(3_u8)            # numOfArrays = 3 (VPS, SPS, PPS)
        [{32_u8, vps}, {33_u8, sps}, {34_u8, pps}].each do |nt, nal|
          io.write_byte(0x80_u8 | nt)
          io.write_bytes(1_u16, be)
          io.write_bytes(nal.size.to_u16, be)
          io.write(nal)
        end
        io.to_slice
      end
    end
  end
{% end %}
