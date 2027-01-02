require "spec"
require "../src/kino-hw"

private def make_gradient_rgba(width : Int32, height : Int32, shift : Int32) : Bytes
  rgba = Bytes.new(width * height * 4)
  height.times do |row|
    width.times do |col|
      off = (row * width + col) * 4
      rgba[off] = ((col * 255 // Math.max(1, width - 1) + shift) & 0xFF).to_u8
      rgba[off + 1] = ((row * 255 // Math.max(1, height - 1)) & 0xFF).to_u8
      rgba[off + 2] = (((col + row) * 128 // Math.max(1, width + height) + shift) & 0xFF).to_u8
      rgba[off + 3] = 255_u8
    end
  end
  rgba
end

private def rgb_psnr(a : Bytes, b : Bytes, width : Int32, height : Int32) : Float64
  mse = 0.0
  pixels = width * height
  pixels.times do |idx|
    base = idx * 4
    3.times do |channel|
      diff = a[base + channel].to_f64 - b[base + channel].to_f64
      mse += diff * diff
    end
  end
  mse /= (pixels * 3).to_f64
  return 99.0 if mse < 1e-6
  10.0 * Math.log10((255.0 * 255.0) / mse)
end

describe Kino::HW do
  it "converts Frame cleanly between RGBA8, NV12, and I420" do
    width = 32
    height = 24
    rgba = make_gradient_rgba(width, height, 0)
    frame = Kino::Video::Frame.from_rgba(rgba, width, height)

    y_nv12 = Bytes.new(width * height)
    uv_nv12 = Bytes.new(width * (height // 2))
    frame.to_nv12(y_nv12, uv_nv12)

    nv12_frame = Kino::Video::Frame.new(
      width, height, Kino::Video::PixelFormat::NV12,
      [y_nv12, uv_nv12], [width, width],
      color_space: Kino::Video::ColorSpace::BT601,
      color_range: Kino::Video::ColorRange::Limited,
    )

    y_i420 = Bytes.new(width * height)
    u_i420 = Bytes.new((width // 2) * (height // 2))
    v_i420 = Bytes.new((width // 2) * (height // 2))
    nv12_frame.to_i420(y_i420, u_i420, v_i420)

    i420_frame = Kino::Video::Frame.new(
      width, height, Kino::Video::PixelFormat::I420,
      [y_i420, u_i420, v_i420], [width, width // 2, width // 2],
      color_space: Kino::Video::ColorSpace::BT601,
      color_range: Kino::Video::ColorRange::Limited,
    )

    nv12_rgba = nv12_frame.to_rgba
    i420_rgba = i420_frame.to_rgba
    nv12_rgba.should eq(i420_rgba)
    rgb_psnr(rgba, nv12_rgba, width, height).should be > 35.0
  end

  it "round-trips hardware H.264 encode and decode over IO streams when hardware acceleration is available" do
    next unless Kino::HW.available? && Kino::HW.encode_supported?("avc1") && Kino::HW.decode_supported?("avc1")

    width = 128
    height = 96
    src_frames = Array(Bytes).new(6) { |idx| make_gradient_rgba(width, height, idx * 12) }

    annex_b_io = IO::Memory.new
    enc = Kino::HW::AnnexBStreamEncoder.new(annex_b_io, width, height, fps: 30, bitrate: 1_500_000)
    begin
      src_frames.each_with_index do |rgba, idx|
        enc.write_frame(Kino::Video::Frame.from_rgba(rgba, width, height, index: idx))
      end
    ensure
      enc.close
    end

    annex_b_io.size.should be > 64
    annex_b_io.rewind

    decoded = [] of Kino::Video::Frame
    dec = Kino::HW::AnnexBStreamDecoder.new(annex_b_io, fps: 30.0)
    begin
      while frame = dec.read_frame
        decoded << frame
      end
    ensure
      dec.close
    end

    decoded.size.should eq(src_frames.size)
    decoded.each_with_index do |dec_frame, idx|
      dec_frame.width.should eq(width)
      dec_frame.height.should eq(height)
      dec_frame.pixel_format.should eq(Kino::Video::PixelFormat::NV12)
      psnr = rgb_psnr(src_frames[idx], dec_frame.to_rgba, width, height)
      psnr.should be > 28.0
    end
  end

  it "hardware-decodes real ffmpeg H.264 Annex-B streams when hardware acceleration is available" do
    next unless Kino::HW.available? && Kino::HW.decode_supported?("avc1")
    ffmpeg = Process.find_executable("ffmpeg")
    next unless ffmpeg

    h264_tmp = File.tempfile("kino-hw-src", ".h264")
    begin
      status = Process.run(
        ffmpeg,
        [
          "-y", "-v", "error",
          "-f", "lavfi", "-i", "testsrc2=size=160x120:rate=30:duration=0.3",
          "-c:v", "libx264", "-profile:v", "baseline", "-pix_fmt", "yuv420p",
          "-f", "h264", h264_tmp.path,
        ],
        output: Process::Redirect::Close,
        error: Process::Redirect::Close,
      )
      next unless status.success?

      frames = [] of Kino::Video::Frame
      File.open(h264_tmp.path, "rb") do |io|
        dec = Kino::HW::AnnexBStreamDecoder.new(io, fps: 30.0)
        begin
          while frame = dec.read_frame
            frames << frame
          end
        ensure
          dec.close
        end
      end

      frames.size.should be >= 8
      frames.first.width.should eq(160)
      frames.first.height.should eq(120)
      frames.first.pixel_format.should eq(Kino::Video::PixelFormat::NV12)
      rgba = frames.first.to_rgba
      rgba.size.should eq(160 * 120 * 4)
      rgba.any? { |byte| byte != 0_u8 && byte != 255_u8 }.should be_true
    ensure
      h264_tmp.delete
    end
  end

  it "honestly reports decode_supported? and encode_supported? per platform backend" do
    Kino::HW.decode_supported?("vp09").should eq(Kino::HW.decode_supported?("vp9"))
    Kino::HW.decode_supported?("av01").should eq(Kino::HW.decode_supported?("av1"))
    Kino::HW.decode_supported?("unknown_codec").should be_false
    Kino::HW.encode_supported?("unknown_codec").should be_false

    {% if flag?(:darwin) %}
      Kino::HW.available?.should be_true
      Kino::HW.backend_name.should eq("VideoToolbox")
      Kino::HW.decode_supported?("avc1").should be_true
      Kino::HW.decode_supported?("avc3").should be_true
      Kino::HW.decode_supported?("hvc1").should be_true
      Kino::HW.decode_supported?("hev1").should be_true
      %w[apch apcn apcs apco ap4h ap4x].each do |fourcc|
        Kino::HW.decode_supported?(fourcc).should be_true
      end
      Kino::HW.encode_supported?("avc1").should be_true
      Kino::HW.encode_supported?("hvc1").should be_true
      Kino::HW.encode_supported?("vp09").should be_false
    {% elsif flag?(:win32) %}
      # Media Foundation dynamically probes installed MFTs via MFTEnumEx;
      # ProRes is never supported and codec aliases must agree.
      Kino::HW.decode_supported?("apch").should be_false
      Kino::HW.decode_supported?("avc1").should eq(Kino::HW.decode_supported?("avc3"))
      Kino::HW.decode_supported?("hvc1").should eq(Kino::HW.decode_supported?("hev1"))
      Kino::HW.encode_supported?("vp09").should be_false
    {% elsif flag?(:linux) %}
      probe = Kino::HW::VAAPI.probe
      Kino::HW.decode_supported?("apch").should be_false
      Kino::HW.decode_supported?("avc1").should eq(Kino::HW.decode_supported?("avc3"))
      Kino::HW.decode_supported?("hvc1").should eq(Kino::HW.decode_supported?("hev1"))
      Kino::HW.decode_supported?("vp09").should eq(Kino::HW.decode_supported?("vp9"))
      Kino::HW.decode_supported?("av01").should eq(Kino::HW.decode_supported?("av1"))
      expected_avc = probe.available? && probe.decode_profiles.has_key?("avc1")
      expected_hevc = probe.available? && (probe.decode_profile_sets["hvc1"]?.try(&.includes?(Kino::HW::VAAPI::VA_PROFILE_HEVC_MAIN)) || false)
      expected_vp9 = probe.available? && (probe.decode_profile_sets["vp09"]?.try(&.includes?(Kino::HW::VAAPI::VA_PROFILE_VP9_PROFILE0)) || false)
      expected_av1 = probe.available? && (probe.decode_profile_sets["av01"]?.try(&.includes?(Kino::HW::VAAPI::VA_PROFILE_AV1_PROFILE0)) || false)
      Kino::HW.decode_supported?("avc1").should eq(expected_avc)
      Kino::HW.decode_supported?("hvc1").should eq(expected_hevc)
      Kino::HW.decode_supported?("vp09").should eq(expected_vp9)
      Kino::HW.decode_supported?("av01").should eq(expected_av1)
      Kino::HW.encode_supported?("apch").should be_false
      Kino::HW.encode_supported?("avc1").should eq(Kino::HW.encode_supported?("avc3"))
      Kino::HW.encode_supported?("hvc1").should eq(Kino::HW.encode_supported?("hev1"))
      Kino::HW.encode_supported?("vp09").should eq(Kino::HW.encode_supported?("vp9"))
      Kino::HW.encode_supported?("av01").should eq(Kino::HW.encode_supported?("av1"))
      %w[avc1 hvc1 vp09 av01].each do |codec|
        expected_enc = probe.available? && probe.encode_profiles.has_key?(codec)
        Kino::HW.encode_supported?(codec).should eq(expected_enc)
      end
    {% else %}
      # Fallback backend does not implement hardware decode/encode, so it must
      # honestly report false.
      %w[avc1 avc3 hvc1 hev1 vp09 vp9 av01 av1 apch].each do |codec|
        Kino::HW.decode_supported?(codec).should be_false
        Kino::HW.encode_supported?(codec).should be_false
      end
    {% end %}
  end

  it "alpha-blends RGBA overlays onto frames with clipping via Frame#composite_rgba" do
    width = 8
    height = 6
    base_rgba = Bytes.new(width * height * 4)
    (width * height).times do |i|
      base_rgba[i * 4] = 20_u8
      base_rgba[i * 4 + 1] = 40_u8
      base_rgba[i * 4 + 2] = 60_u8
      base_rgba[i * 4 + 3] = 255_u8
    end
    base = Kino::Video::Frame.from_rgba(base_rgba, width, height, pts: 1.25, duration: 0.04, index: 7, keyframe: true)

    # 4x4 overlay: top-left opaque red, top-right 50% green, bottom-left transparent, bottom-right opaque blue
    ov_w = 4
    ov_h = 4
    overlay = Bytes.new(ov_w * ov_h * 4, 0_u8)
    # (0,0) opaque red
    overlay[0] = 200_u8; overlay[1] = 0_u8; overlay[2] = 0_u8; overlay[3] = 255_u8
    # (1,0) ~50% green (alpha=128)
    overlay[4] = 0_u8; overlay[5] = 200_u8; overlay[6] = 0_u8; overlay[7] = 128_u8
    # (2,0) fully transparent (alpha=0)
    overlay[8] = 255_u8; overlay[9] = 255_u8; overlay[10] = 255_u8; overlay[11] = 0_u8

    comp = base.composite_rgba(overlay, 2, 1, ov_w, ov_h)
    comp.pixel_format.should eq(Kino::Video::PixelFormat::RGBA8)
    comp.width.should eq(width)
    comp.height.should eq(height)
    comp.pts.should eq(1.25)
    comp.duration.should eq(0.04)
    comp.index.should eq(7)
    comp.keyframe?.should be_true

    out = comp.to_rgba
    # Unchanged background pixel at (0,0)
    out[0].should eq(20_u8)
    out[1].should eq(40_u8)
    out[2].should eq(60_u8)
    out[3].should eq(255_u8)

    # Opaque red at (2,1)
    p_red = (1 * width + 2) * 4
    out[p_red].should eq(200_u8)
    out[p_red + 1].should eq(0_u8)
    out[p_red + 2].should eq(0_u8)
    out[p_red + 3].should eq(255_u8)

    # ~50% green at (3,1)
    p_half = (1 * width + 3) * 4
    out[p_half].should eq(((0 * 128 + 20 * 127 + 127) // 255).to_u8)
    out[p_half + 1].should eq(((200 * 128 + 40 * 127 + 127) // 255).to_u8)
    out[p_half + 2].should eq(((0 * 128 + 60 * 127 + 127) // 255).to_u8)
    out[p_half + 3].should eq(255_u8)

    # Transparent pixel at (4,1) remains untouched background
    p_trans = (1 * width + 4) * 4
    out[p_trans].should eq(20_u8)
    out[p_trans + 1].should eq(40_u8)
    out[p_trans + 2].should eq(60_u8)

    # Original frame buffer was not mutated
    base.planes[0][p_red].should eq(20_u8)

    # Clipping at negative and overflowing coordinates does not raise
    clipped = base.composite_rgba(overlay, -1, -1, ov_w, ov_h)
    clipped_out = clipped.to_rgba
    # Overlay pixel (1,1) is transparent, (1,0) was clipped by y=-1, so (0,0) stays background
    clipped_out[0].should eq(20_u8)

    offscreen = base.composite_rgba(overlay, 100, 100, ov_w, ov_h)
    offscreen.to_rgba.should eq(base_rgba)
  end

  it "hardware-decodes ffmpeg VP9 samples when supported" do
    next unless Kino::HW.available? && Kino::HW.decode_supported?("vp09")
    ffmpeg = Process.find_executable("ffmpeg")
    next unless ffmpeg

    mp4_tmp = File.tempfile("kino-hw-vp9", ".mp4")
    begin
      status = Process.run(
        ffmpeg,
        [
          "-y", "-v", "error",
          "-f", "lavfi", "-i", "testsrc2=size=160x120:rate=30:duration=0.2",
          "-c:v", "libvpx-vp9", "-pix_fmt", "yuv420p",
          mp4_tmp.path,
        ],
        output: Process::Redirect::Close,
        error: Process::Redirect::Close,
      )
      next unless status.success?

      mp4_bytes = File.read(mp4_tmp.path).to_slice
      vpcc = extract_mp4_box(mp4_bytes, "vpcC") || raise "missing vpcC box"
      samples = extract_mp4_samples(mp4_bytes)
      samples.size.should be >= 4

      frames = [] of Kino::Video::Frame
      dec = Kino::HW::VideoDecoder.new("vp09", vpcc, width: 160, height: 120)
      begin
        samples.each_with_index do |sample, idx|
          if frame = dec.decode_sample(sample, pts: idx / 30.0, duration: 1.0 / 30.0, index: idx, keyframe: idx == 0)
            frames << frame
          end
        end
      ensure
        dec.close
      end

      frames.size.should be >= 4
      frames.first.width.should eq(160)
      frames.first.height.should eq(120)
      frames.first.pixel_format.should eq(Kino::Video::PixelFormat::NV12)
      rgba = frames.first.to_rgba
      rgba.any? { |byte| byte != 0_u8 && byte != 255_u8 }.should be_true
    ensure
      mp4_tmp.delete
    end
  end

  it "hardware-decodes ffmpeg AV1 samples when supported" do
    next unless Kino::HW.available? && Kino::HW.decode_supported?("av01")
    ffmpeg = Process.find_executable("ffmpeg")
    next unless ffmpeg

    mp4_tmp = File.tempfile("kino-hw-av1", ".mp4")
    begin
      status = Process.run(
        ffmpeg,
        [
          "-y", "-v", "error",
          "-f", "lavfi", "-i", "testsrc2=size=160x120:rate=30:duration=0.2",
          "-c:v", "libsvtav1", "-pix_fmt", "yuv420p",
          mp4_tmp.path,
        ],
        output: Process::Redirect::Close,
        error: Process::Redirect::Close,
      )
      next unless status.success?

      mp4_bytes = File.read(mp4_tmp.path).to_slice
      av1c = extract_mp4_box(mp4_bytes, "av1C") || raise "missing av1C box"
      samples = extract_mp4_samples(mp4_bytes)
      samples.size.should be >= 4

      frames = [] of Kino::Video::Frame
      dec = Kino::HW::VideoDecoder.new("av01", av1c, width: 160, height: 120)
      begin
        samples.each_with_index do |sample, idx|
          if frame = dec.decode_sample(sample, pts: idx / 30.0, duration: 1.0 / 30.0, index: idx, keyframe: idx == 0)
            frames << frame
          end
        end
      ensure
        dec.close
      end

      frames.size.should be >= 4
      frames.first.width.should eq(160)
      frames.first.height.should eq(120)
      frames.first.pixel_format.should eq(Kino::Video::PixelFormat::NV12)
      rgba = frames.first.to_rgba
      rgba.any? { |byte| byte != 0_u8 && byte != 255_u8 }.should be_true
    ensure
      mp4_tmp.delete
    end
  end

  it "hardware-decodes ffmpeg ProRes samples via VideoToolbox when supported" do
    next unless Kino::HW.available? && Kino::HW.decode_supported?("apch")
    ffmpeg = Process.find_executable("ffmpeg")
    next unless ffmpeg

    [
      {"apco", "0", "yuv422p10le"},
      {"apch", "3", "yuv422p10le"},
      {"ap4h", "4", "yuva444p10le"},
    ].each do |fourcc, profile_num, pix_fmt|
      mov_tmp = File.tempfile("kino-hw-prores-#{fourcc}", ".mov")
      begin
        status = Process.run(
          ffmpeg,
          [
            "-y", "-v", "error",
            "-f", "lavfi", "-i", "testsrc2=size=160x120:rate=30:duration=0.15",
            "-c:v", "prores_ks", "-profile:v", profile_num, "-pix_fmt", pix_fmt,
            mov_tmp.path,
          ],
          output: Process::Redirect::Close,
          error: Process::Redirect::Close,
        )
        next unless status.success?

        mov_bytes = File.read(mov_tmp.path).to_slice
        samples = extract_mp4_samples(mov_bytes)
        samples.size.should be >= 3

        frames = [] of Kino::Video::Frame
        dec = Kino::HW::VideoDecoder.new(fourcc, width: 160, height: 120)
        begin
          samples.each_with_index do |sample, idx|
            if frame = dec.decode_sample(sample, pts: idx / 30.0, duration: 1.0 / 30.0, index: idx, keyframe: true)
              frames << frame
            end
          end
        ensure
          dec.close
        end

        frames.size.should eq(samples.size)
        frames.first.width.should eq(160)
        frames.first.height.should eq(120)
        frames.first.pixel_format.should eq(Kino::Video::PixelFormat::NV12)
        rgba = frames.first.to_rgba
        rgba.any? { |byte| byte != 0_u8 && byte != 255_u8 }.should be_true
      ensure
        mov_tmp.delete
      end
    end
  end

  it "hardware-decodes ffmpeg VP9 streams matching yuv420p reference frames" do
    next unless Kino::HW.available? && Kino::HW.decode_supported?("vp09")
    ffmpeg = Process.find_executable("ffmpeg")
    next unless ffmpeg

    [
      ["-c:v", "libvpx-vp9", "-b:v", "400k", "-auto-alt-ref", "1", "-lag-in-frames", "10"],
      ["-c:v", "libvpx-vp9", "-aq-mode", "2", "-crf", "28", "-b:v", "0"],
    ].each do |enc_args|
      ivf_tmp = File.tempfile("kino-hw-vp9-ref", ".ivf")
      yuv_tmp = File.tempfile("kino-hw-vp9-ref", ".yuv")
      begin
        enc_ok = Process.run(
          ffmpeg,
          ["-y", "-v", "error", "-f", "lavfi", "-i", "testsrc2=size=320x240:rate=25:duration=1"] +
          enc_args + ["-pix_fmt", "yuv420p", ivf_tmp.path],
          output: Process::Redirect::Close,
          error: Process::Redirect::Close,
        ).success?
        next unless enc_ok

        dec_ok = Process.run(
          ffmpeg,
          ["-y", "-v", "error", "-i", ivf_tmp.path, "-f", "rawvideo", "-pix_fmt", "yuv420p", yuv_tmp.path],
          output: Process::Redirect::Close,
          error: Process::Redirect::Close,
        ).success?
        next unless dec_ok

        w, h, packets = extract_ivf_packets(File.read(ivf_tmp.path).to_slice)
        ref_yuv = File.read(yuv_tmp.path).to_slice
        y_sz = w * h
        uv_sz = ((w + 1) // 2) * ((h + 1) // 2)
        frame_sz = y_sz + uv_sz * 2
        ref_count = ref_yuv.size // frame_sz
        ref_count.should be >= 20

        frames = [] of Kino::Video::Frame
        dec = Kino::HW::VideoDecoder.new("vp09", width: w, height: h)
        begin
          packets.each_with_index do |pkt, idx|
            if frame = dec.decode_sample(pkt, pts: idx / 25.0, duration: 1.0 / 25.0, index: idx)
              frames << frame
            end
          end
        ensure
          dec.close
        end

        frames.size.should eq(ref_count)
        y_out = Bytes.new(y_sz)
        u_out = Bytes.new(uv_sz)
        v_out = Bytes.new(uv_sz)
        frames.each_with_index do |frame, i|
          frame.width.should eq(w)
          frame.height.should eq(h)
          frame.pixel_format.should eq(Kino::Video::PixelFormat::NV12)
          frame.to_i420(y_out, u_out, v_out)
          base = i * frame_sz
          plane_psnr(y_out, ref_yuv[base, y_sz]).should be > 45.0
          plane_psnr(u_out, ref_yuv[base + y_sz, uv_sz]).should be > 45.0
          plane_psnr(v_out, ref_yuv[base + y_sz + uv_sz, uv_sz]).should be > 45.0
        end
      ensure
        ivf_tmp.delete
        yuv_tmp.delete
      end
    end
  end

  {% if flag?(:linux) %}
    it "hardware-decodes ffmpeg H.264 Baseline, Main, and High streams matching yuv420p reference frames" do
      next unless Kino::HW.available? && Kino::HW.decode_supported?("avc1")
      ffmpeg = Process.find_executable("ffmpeg")
      next unless ffmpeg

      [
        ["-c:v", "libx264", "-profile:v", "baseline", "-bf", "0"],
        ["-c:v", "libx264", "-profile:v", "main", "-bf", "3"],
        ["-c:v", "libx264", "-profile:v", "high", "-bf", "3", "-refs", "4"],
      ].each do |enc_args|
        h264_tmp = File.tempfile("kino-hw-h264-ref", ".h264")
        yuv_tmp = File.tempfile("kino-hw-h264-ref", ".yuv")
        begin
          enc_ok = Process.run(
            ffmpeg,
            ["-y", "-v", "error", "-f", "lavfi", "-i", "testsrc2=size=320x240:rate=25:duration=1"] +
            enc_args + ["-pix_fmt", "yuv420p", "-f", "h264", h264_tmp.path],
            output: Process::Redirect::Close,
            error: Process::Redirect::Close,
          ).success?
          next unless enc_ok

          dec_ok = Process.run(
            ffmpeg,
            ["-y", "-v", "error", "-i", h264_tmp.path, "-f", "rawvideo", "-pix_fmt", "yuv420p", yuv_tmp.path],
            output: Process::Redirect::Close,
            error: Process::Redirect::Close,
          ).success?
          next unless dec_ok

          nals = Kino::HW::AnnexB.split_nals(File.read(h264_tmp.path).to_slice)
          sps = nals.find { |n| !n.empty? && (n[0] & 0x1F_u8) == 7_u8 }.not_nil!
          pps = nals.find { |n| !n.empty? && (n[0] & 0x1F_u8) == 8_u8 }.not_nil!
          avcc = Kino::HW::AnnexB.build_avcc(sps, pps)

          poc_ctx = Kino::HW::VAAPI::H264Context.new
          poc_ctx.load_avcc(avcc)

          dec = Kino::HW::VideoDecoder.new("avc1", avcc)
          frames = [] of Kino::Video::Frame
          gop = [] of {Int32, Kino::Video::Frame}
          begin
            idx = 0
            nals.each do |nal|
              next if nal.empty?
              t = nal[0] & 0x1F_u8
              next unless t == 1_u8 || t == 5_u8
              if t == 5_u8 && !gop.empty?
                frames.concat(gop.sort_by(&.[0]).map(&.[1]))
                gop.clear
              end
              prep = poc_ctx.prepare_picture([nal], idx.to_u32)
              poc_ctx.commit_picture(prep, idx.to_u32)
              au = Kino::HW::AnnexB.pack_avcc([nal])
              if f = dec.decode_sample(au, index: idx, keyframe: t == 5_u8)
                gop << {prep.top_poc, f}
              end
              idx += 1
            end
            frames.concat(gop.sort_by(&.[0]).map(&.[1]))
          ensure
            dec.close
          end

          ref_yuv = File.read(yuv_tmp.path).to_slice
          y_sz = 320 * 240
          uv_sz = 160 * 120
          frame_sz = y_sz + uv_sz * 2
          frames.size.should eq(ref_yuv.size // frame_sz)
          y_out = Bytes.new(y_sz)
          u_out = Bytes.new(uv_sz)
          v_out = Bytes.new(uv_sz)
          frames.each_with_index do |frame, i|
            frame.pixel_format.should eq(Kino::Video::PixelFormat::NV12)
            frame.to_i420(y_out, u_out, v_out)
            base = i * frame_sz
            plane_psnr(y_out, ref_yuv[base, y_sz]).should be > 45.0
            plane_psnr(u_out, ref_yuv[base + y_sz, uv_sz]).should be > 45.0
            plane_psnr(v_out, ref_yuv[base + y_sz + uv_sz, uv_sz]).should be > 45.0
          end
        ensure
          h264_tmp.delete
          yuv_tmp.delete
        end
      end
    end

    it "hardware-decodes ffmpeg HEVC Main streams matching yuv420p reference frames" do
      next unless Kino::HW.available? && Kino::HW.decode_supported?("hvc1")
      ffmpeg = Process.find_executable("ffmpeg")
      next unless ffmpeg

      hevc_tmp = File.tempfile("kino-hw-hevc-ref", ".h265")
      yuv_tmp = File.tempfile("kino-hw-hevc-ref", ".yuv")
      begin
        enc_ok = Process.run(
          ffmpeg,
          [
            "-y", "-v", "error", "-f", "lavfi", "-i", "testsrc2=size=320x240:rate=25:duration=1",
            "-c:v", "libx265", "-x265-params", "log-level=error", "-pix_fmt", "yuv420p", "-f", "hevc", hevc_tmp.path,
          ],
          output: Process::Redirect::Close,
          error: Process::Redirect::Close,
        ).success?
        next unless enc_ok

        dec_ok = Process.run(
          ffmpeg,
          ["-y", "-v", "error", "-i", hevc_tmp.path, "-f", "rawvideo", "-pix_fmt", "yuv420p", yuv_tmp.path],
          output: Process::Redirect::Close,
          error: Process::Redirect::Close,
        ).success?
        next unless dec_ok

        nals = Kino::HW::AnnexB.split_nals(File.read(hevc_tmp.path).to_slice)
        sps = nals.find { |n| n.size >= 2 && ((n[0] >> 1) & 0x3F_u8) == 33_u8 }.not_nil!
        pps = nals.find { |n| n.size >= 2 && ((n[0] >> 1) & 0x3F_u8) == 34_u8 }.not_nil!

        poc_ctx = Kino::HW::VAAPI::HEVCContext.new
        poc_ctx.parse_sps(sps)
        poc_ctx.parse_pps(pps)

        dec = Kino::HW::VideoDecoder.new("hvc1")
        dec.decode_sample(Kino::HW::AnnexB.pack_avcc([sps, pps]))
        frames = [] of Kino::Video::Frame
        gop = [] of {Int32, Kino::Video::Frame}
        begin
          idx = 0
          nals.each do |nal|
            next if nal.size < 2
            nt = ((nal[0] >> 1) & 0x3F_u8).to_i32
            next unless nt <= 21
            if (nt == 19 || nt == 20) && !gop.empty?
              frames.concat(gop.sort_by(&.[0]).map(&.[1]))
              gop.clear
            end
            prep = poc_ctx.prepare_picture([nal], idx.to_u32)
            poc_ctx.commit_picture(prep, idx.to_u32)
            if f = dec.decode_sample(Kino::HW::AnnexB.pack_avcc([nal]), index: idx, keyframe: nt == 19 || nt == 20)
              gop << {prep.poc, f}
            end
            idx += 1
          end
          frames.concat(gop.sort_by(&.[0]).map(&.[1]))
        ensure
          dec.close
        end

        ref_yuv = File.read(yuv_tmp.path).to_slice
        y_sz = 320 * 240
        uv_sz = 160 * 120
        frame_sz = y_sz + uv_sz * 2
        frames.size.should eq(ref_yuv.size // frame_sz)
        y_out = Bytes.new(y_sz)
        u_out = Bytes.new(uv_sz)
        v_out = Bytes.new(uv_sz)
        frames.each_with_index do |frame, i|
          frame.pixel_format.should eq(Kino::Video::PixelFormat::NV12)
          frame.to_i420(y_out, u_out, v_out)
          base = i * frame_sz
          plane_psnr(y_out, ref_yuv[base, y_sz]).should be > 45.0
          plane_psnr(u_out, ref_yuv[base + y_sz, uv_sz]).should be > 45.0
          plane_psnr(v_out, ref_yuv[base + y_sz + uv_sz, uv_sz]).should be > 45.0
        end
      ensure
        hevc_tmp.delete
        yuv_tmp.delete
      end
    end

    it "hardware-decodes ffmpeg AV1 streams matching yuv420p reference frames" do
      next unless Kino::HW.available? && Kino::HW.decode_supported?("av01")
      ffmpeg = Process.find_executable("ffmpeg")
      next unless ffmpeg

      ivf_tmp = File.tempfile("kino-hw-av1-ref", ".ivf")
      yuv_tmp = File.tempfile("kino-hw-av1-ref", ".yuv")
      begin
        enc_ok = Process.run(
          ffmpeg,
          [
            "-y", "-v", "error", "-f", "lavfi", "-i", "testsrc2=size=320x240:rate=25:duration=1",
            "-c:v", "libsvtav1", "-preset", "8", "-pix_fmt", "yuv420p", ivf_tmp.path,
          ],
          output: Process::Redirect::Close,
          error: Process::Redirect::Close,
        ).success?
        next unless enc_ok

        dec_ok = Process.run(
          ffmpeg,
          ["-y", "-v", "error", "-i", ivf_tmp.path, "-f", "rawvideo", "-pix_fmt", "yuv420p", yuv_tmp.path],
          output: Process::Redirect::Close,
          error: Process::Redirect::Close,
        ).success?
        next unless dec_ok

        w, h, packets = extract_ivf_packets(File.read(ivf_tmp.path).to_slice)
        ref_yuv = File.read(yuv_tmp.path).to_slice
        y_sz = w * h
        uv_sz = ((w + 1) // 2) * ((h + 1) // 2)
        frame_sz = y_sz + uv_sz * 2

        frames = [] of Kino::Video::Frame
        dec = Kino::HW::VideoDecoder.new("av01", width: w, height: h)
        begin
          packets.each_with_index do |pkt, idx|
            if frame = dec.decode_sample(pkt, pts: idx / 25.0, duration: 1.0 / 25.0, index: idx)
              frames << frame
            end
          end
        ensure
          dec.close
        end

        frames.size.should eq(ref_yuv.size // frame_sz)
        y_out = Bytes.new(y_sz)
        u_out = Bytes.new(uv_sz)
        v_out = Bytes.new(uv_sz)
        frames.each_with_index do |frame, i|
          frame.pixel_format.should eq(Kino::Video::PixelFormat::NV12)
          frame.to_i420(y_out, u_out, v_out)
          base = i * frame_sz
          plane_psnr(y_out, ref_yuv[base, y_sz]).should be > 45.0
          plane_psnr(u_out, ref_yuv[base + y_sz, uv_sz]).should be > 45.0
          plane_psnr(v_out, ref_yuv[base + y_sz + uv_sz, uv_sz]).should be > 45.0
        end
      ensure
        ivf_tmp.delete
        yuv_tmp.delete
      end
    end

    it "matches libva 2.22 C ABI struct sizes and builds H.264 VA-API parameter buffers" do
      sizeof(Kino::HW::VAAPI::VAImageFormat).should eq(48)
      sizeof(Kino::HW::VAAPI::VAImage).should eq(120)
      sizeof(Kino::HW::VAAPI::LibVP9::VADecPictureParameterBufferVP9).should eq(92)
      sizeof(Kino::HW::VAAPI::LibVP9::VASegmentParameterVP9).should eq(36)
      sizeof(Kino::HW::VAAPI::LibVP9::VASliceParameterBufferVP9).should eq(316)
      sizeof(Kino::HW::VAAPI::LibH264::VAPictureH264).should eq(36)
      sizeof(Kino::HW::VAAPI::LibH264::VAPictureParameterBufferH264).should eq(672)
      sizeof(Kino::HW::VAAPI::LibH264::VAIQMatrixBufferH264).should eq(240)
      sizeof(Kino::HW::VAAPI::LibH264::VASliceParameterBufferH264).should eq(3128)
      sizeof(Kino::HW::VAAPI::LibHEVC::VAPictureHEVC).should eq(28)
      sizeof(Kino::HW::VAAPI::LibHEVC::VAPictureParameterBufferHEVC).should eq(604)
      sizeof(Kino::HW::VAAPI::LibHEVC::VAIQMatrixBufferHEVC).should eq(1016)
      sizeof(Kino::HW::VAAPI::LibHEVC::VASliceParameterBufferHEVC).should eq(264)
      sizeof(Kino::HW::VAAPI::LibAV1::VASegmentationStructAV1).should eq(156)
      sizeof(Kino::HW::VAAPI::LibAV1::VAFilmGrainStructAV1).should eq(176)
      sizeof(Kino::HW::VAAPI::LibAV1::VAWarpedMotionParamsAV1).should eq(56)
      sizeof(Kino::HW::VAAPI::LibAV1::VADecPictureParameterBufferAV1).should eq(1160)
      sizeof(Kino::HW::VAAPI::LibAV1::VASliceParameterBufferAV1).should eq(40)
      sizeof(Kino::HW::VAAPI::LibEnc::VACodedBufferSegment).should eq(48)
      sizeof(Kino::HW::VAAPI::LibEnc::VAEncPackedHeaderParameterBuffer).should eq(28)
      sizeof(Kino::HW::VAAPI::LibEnc::VAEncMiscParameterRateControl).should eq(60)
      sizeof(Kino::HW::VAAPI::LibEnc::VAEncMiscParameterFrameRate).should eq(24)
      sizeof(Kino::HW::VAAPI::LibEnc::VAEncMiscParameterHRD).should eq(24)
      sizeof(Kino::HW::VAAPI::LibEnc::VAEncSequenceParameterBufferH264).should eq(1132)
      sizeof(Kino::HW::VAAPI::LibEnc::VAEncPictureParameterBufferH264).should eq(648)
      sizeof(Kino::HW::VAAPI::LibEnc::VAEncSliceParameterBufferH264).should eq(3140)
      sizeof(Kino::HW::VAAPI::LibEncHEVC::VAEncSequenceParameterBufferHEVC).should eq(116)
      sizeof(Kino::HW::VAAPI::LibEncHEVC::VAEncPictureParameterBufferHEVC).should eq(576)
      sizeof(Kino::HW::VAAPI::LibEncHEVC::VAEncSliceParameterBufferHEVC).should eq(1076)
      sizeof(Kino::HW::VAAPI::LibEncVP9::VAEncSequenceParameterBufferVP9).should eq(44)
      sizeof(Kino::HW::VAAPI::LibEncVP9::VAEncPictureParameterBufferVP9).should eq(132)
      sizeof(Kino::HW::VAAPI::LibEncAV1::VAEncSequenceParameterBufferAV1).should eq(88)
      sizeof(Kino::HW::VAAPI::LibEncAV1::VAEncPictureParameterBufferAV1).should eq(1032)
      sizeof(Kino::HW::VAAPI::LibEncAV1::VAEncTileGroupBufferAV1).should eq(20)

      # Synthesize a High-profile 320x240 SPS (profile_idc=100, POC type 0, max_ref=4)
      # and CABAC+8x8dct PPS, plus IDR, P, and B slices to verify DPB + RefPicList0/1.
      sps_nal = build_test_h264_sps(profile_idc: 100, level_idc: 31, width_mbs: 20, height_mbs: 15, max_ref: 4)
      pps_nal = build_test_h264_pps(cabac: true, transform_8x8: true, weighted_bipred_idc: 2)
      avcc = Kino::HW::AnnexB.build_avcc(sps_nal, pps_nal)

      ctx = Kino::HW::VAAPI::H264Context.new
      ctx.load_avcc(avcc)
      sps = ctx.active_sps.not_nil!
      sps.profile_idc.should eq(100)
      sps.display_width.should eq(320)
      sps.display_height.should eq(240)

      pps = ctx.pps_map[0]
      pps.entropy_coding_mode_flag.should be_true
      pps.transform_8x8_mode_flag.should be_true

      pool = (10_u32..29_u32).to_a

      # Frame 0: IDR (frame_num=0, poc_lsb=0)
      idr_nal = build_test_h264_slice(nal_ref_idc: 3, nal_type: 5, slice_type: 2, frame_num: 0, poc_lsb: 0, cabac: true)
      s0 = ctx.pick_free_surface(pool)
      prep0 = ctx.prepare_picture([idr_nal], s0)
      prep0.pic_param.curr_pic.picture_id.should eq(s0)
      prep0.pic_param.curr_pic.top_field_order_cnt.should eq(0)
      prep0.pic_param.picture_width_in_mbs_minus1.should eq(19_u16)
      prep0.pic_param.picture_height_in_mbs_minus1.should eq(14_u16)
      (prep0.pic_param.pic_fields & 1_u32).should eq(1_u32)        # entropy_coding_mode_flag
      ((prep0.pic_param.pic_fields >> 4) & 1_u32).should eq(1_u32) # transform_8x8_mode_flag
      prep0.slice_params[0].slice_type.should eq(2_u8)
      ctx.commit_picture(prep0, s0)
      ctx.dpb.size.should eq(1)

      # Frame 1: P ref (frame_num=1, poc_lsb=4)
      p_nal = build_test_h264_slice(nal_ref_idc: 2, nal_type: 1, slice_type: 0, frame_num: 1, poc_lsb: 4, cabac: true)
      s1 = ctx.pick_free_surface(pool)
      s1.should_not eq(s0)
      prep1 = ctx.prepare_picture([p_nal], s1)
      prep1.pic_param.curr_pic.top_field_order_cnt.should eq(4)
      prep1.slice_params[0].ref_pic_list0[0].picture_id.should eq(s0)
      ctx.commit_picture(prep1, s1)
      ctx.dpb.size.should eq(2)

      # Frame 2: B non-ref (frame_num=2, poc_lsb=2 -> L0 should have POC 0 (s0), L1 should have POC 4 (s1))
      b_nal = build_test_h264_slice(nal_ref_idc: 0, nal_type: 1, slice_type: 1, frame_num: 2, poc_lsb: 2, cabac: true)
      s2 = ctx.pick_free_surface(pool)
      prep2 = ctx.prepare_picture([b_nal], s2)
      prep2.pic_param.curr_pic.top_field_order_cnt.should eq(2)
      prep2.slice_params[0].slice_type.should eq(1_u8)
      prep2.slice_params[0].ref_pic_list0[0].picture_id.should eq(s0)
      prep2.slice_params[0].ref_pic_list1[0].picture_id.should eq(s1)
      ctx.commit_picture(prep2, s2)
      ctx.dpb.size.should eq(2) # non-ref B does not enter DPB
    end

    it "round-trips hardware HEVC, VP9, and AV1 encode and decode (including multi-GOP and odd-16 sizes)" do
      ffmpeg = Process.find_executable("ffmpeg")

      %w[avc1 hvc1 vp09 av01].each do |codec|
        next unless Kino::HW.available? && Kino::HW.encode_supported?(codec) && Kino::HW.decode_supported?(codec)

        [{128, 96}, {322, 242}].each do |width, height|
          # 10 frames at fps=5 exercises two full GOPs (IDR/keyframe at frame 0 and frame 5).
          src_frames = Array(Bytes).new(10) { |idx| make_gradient_rgba(width, height, idx * 12) }

          samples = [] of Kino::HW::VideoEncoder::EncodedSample
          cfg = Bytes.empty
          enc = Kino::HW::VideoEncoder.new(width, height, fps: 5, bitrate: 1_500_000, codec: codec)
          begin
            src_frames.each_with_index do |rgba, idx|
              samples.concat(enc.encode_frame(Kino::Video::Frame.from_rgba(rgba, width, height, index: idx)))
            end
            cfg = case codec
                  when "avc1" then enc.avcc_config
                  when "hvc1" then enc.hvcc_config
                  when "av01" then enc.av1c_config
                  else             Bytes.empty
                  end
          ensure
            enc.close
          end

          samples.size.should eq(src_frames.size)
          samples[0].keyframe.should be_true
          samples[5].keyframe.should be_true

          decoded = [] of Kino::Video::Frame
          dec = Kino::HW::VideoDecoder.new(codec, cfg, width: width, height: height)
          begin
            samples.each_with_index do |sample, idx|
              if frame = dec.decode_sample(sample.data, index: idx, keyframe: sample.keyframe)
                decoded << frame
              end
            end
          ensure
            dec.close
          end

          decoded.size.should eq(src_frames.size)
          decoded.each_with_index do |frame, idx|
            frame.width.should eq(width)
            frame.height.should eq(height)
            frame.pixel_format.should eq(Kino::Video::PixelFormat::NV12)
            rgb_psnr(src_frames[idx], frame.to_rgba, width, height).should be > 28.0
          end

          # Also verify bitstream conformance with ffmpeg when installed.
          if ffmpeg
            ext = case codec
                  when "avc1" then ".h264"
                  when "hvc1" then ".h265"
                  else             ".ivf"
                  end
            tmp = File.tempfile("kino-hw-enc-#{codec}", ext)
            begin
              write_encoded_test_stream(tmp.path, codec, cfg, width, height, 5, samples)
              err_io = IO::Memory.new
              st = Process.run(ffmpeg, ["-v", "error", "-i", tmp.path, "-f", "null", "-"], output: Process::Redirect::Close, error: err_io)
              st.success?.should be_true
              err_io.to_s.strip.should eq("")
            ensure
              tmp.delete
            end
          end
        end
      end
    end

    it "hardware-decodes 10-bit HEVC Main 10, VP9 Profile 2, and AV1 Profile 0 streams with PSNR > 45 dB" do
      next unless Kino::HW.available?
      ffmpeg = Process.find_executable("ffmpeg")
      next unless ffmpeg
      probe = Kino::HW::VAAPI.probe

      # 1. HEVC Main 10 (libx265 -pix_fmt yuv420p10le)
      if probe.decode_profile_sets["hvc1"]?.try(&.includes?(Kino::HW::VAAPI::VA_PROFILE_HEVC_MAIN10))
        hevc_tmp = File.tempfile("kino-hw-hevc10-ref", ".h265")
        yuv_tmp = File.tempfile("kino-hw-hevc10-ref", ".yuv")
        begin
          enc_ok = Process.run(
            ffmpeg,
            [
              "-y", "-v", "error", "-f", "lavfi", "-i", "testsrc2=size=320x240:rate=25:duration=0.6",
              "-c:v", "libx265", "-pix_fmt", "yuv420p10le", "-x265-params", "bframes=0:log-level=error",
              hevc_tmp.path,
            ],
            output: Process::Redirect::Close,
            error: Process::Redirect::Close,
          ).success?
          enc_ok.should be_true

          dec_ok = Process.run(
            ffmpeg,
            ["-y", "-v", "error", "-i", hevc_tmp.path, "-f", "rawvideo", "-pix_fmt", "yuv420p", yuv_tmp.path],
            output: Process::Redirect::Close,
            error: Process::Redirect::Close,
          ).success?
          dec_ok.should be_true

          nals = Kino::HW::AnnexB.split_nals(File.read(hevc_tmp.path).to_slice)
          param_nals = [] of Bytes
          au_list = [] of Array(Bytes)
          cur_au = [] of Bytes
          nals.each do |nal|
            next if nal.size < 2
            nt = ((nal[0] >> 1) & 0x3F_u8).to_i32
            if nt == 32 || nt == 33 || nt == 34
              param_nals << nal
            elsif nt <= 21
              unless cur_au.empty?
                au_list << cur_au
                cur_au = [] of Bytes
              end
              cur_au << nal
            end
          end
          au_list << cur_au unless cur_au.empty?

          frames = [] of Kino::Video::Frame
          dec = Kino::HW::VideoDecoder.new("hvc1", width: 320, height: 240)
          begin
            au_list.each_with_index do |au, idx|
              pkt = idx == 0 ? Kino::HW::AnnexB.pack_avcc(param_nals + au) : Kino::HW::AnnexB.pack_avcc(au)
              if frame = dec.decode_sample(pkt, pts: idx / 25.0, duration: 1.0 / 25.0, index: idx)
                frames << frame
              end
            end
          ensure
            dec.close
          end

          ref_yuv = File.read(yuv_tmp.path).to_slice
          y_sz = 320 * 240
          uv_sz = 160 * 120
          frame_sz = y_sz + uv_sz * 2
          frames.size.should eq(ref_yuv.size // frame_sz)
          y_out = Bytes.new(y_sz)
          u_out = Bytes.new(uv_sz)
          v_out = Bytes.new(uv_sz)
          frames.each_with_index do |frame, i|
            frame.pixel_format.should eq(Kino::Video::PixelFormat::NV12)
            frame.to_i420(y_out, u_out, v_out)
            base = i * frame_sz
            plane_psnr(y_out, ref_yuv[base, y_sz]).should be > 45.0
            plane_psnr(u_out, ref_yuv[base + y_sz, uv_sz]).should be > 45.0
            plane_psnr(v_out, ref_yuv[base + y_sz + uv_sz, uv_sz]).should be > 45.0
          end
        ensure
          hevc_tmp.delete
          yuv_tmp.delete
        end
      end

      # 2. VP9 Profile 2 (libvpx-vp9 -profile:v 2 -pix_fmt yuv420p10le)
      if probe.decode_profile_sets["vp09"]?.try(&.includes?(Kino::HW::VAAPI::VA_PROFILE_VP9_PROFILE2))
        ivf_tmp = File.tempfile("kino-hw-vp9-10-ref", ".ivf")
        yuv_tmp = File.tempfile("kino-hw-vp9-10-ref", ".yuv")
        begin
          enc_ok = Process.run(
            ffmpeg,
            [
              "-y", "-v", "error", "-f", "lavfi", "-i", "testsrc2=size=320x240:rate=25:duration=0.6",
              "-c:v", "libvpx-vp9", "-profile:v", "2", "-pix_fmt", "yuv420p10le",
              "-b:v", "500k", "-deadline", "realtime", "-cpu-used", "8",
              ivf_tmp.path,
            ],
            output: Process::Redirect::Close,
            error: Process::Redirect::Close,
          ).success?
          enc_ok.should be_true

          dec_ok = Process.run(
            ffmpeg,
            ["-y", "-v", "error", "-i", ivf_tmp.path, "-f", "rawvideo", "-pix_fmt", "yuv420p", yuv_tmp.path],
            output: Process::Redirect::Close,
            error: Process::Redirect::Close,
          ).success?
          dec_ok.should be_true

          w, h, packets = extract_ivf_packets(File.read(ivf_tmp.path).to_slice)
          ref_yuv = File.read(yuv_tmp.path).to_slice
          y_sz = w * h
          uv_sz = ((w + 1) // 2) * ((h + 1) // 2)
          frame_sz = y_sz + uv_sz * 2

          frames = [] of Kino::Video::Frame
          dec = Kino::HW::VideoDecoder.new("vp09", width: w, height: h)
          begin
            packets.each_with_index do |pkt, idx|
              if frame = dec.decode_sample(pkt, pts: idx / 25.0, duration: 1.0 / 25.0, index: idx)
                frames << frame
              end
            end
          ensure
            dec.close
          end

          frames.size.should eq(ref_yuv.size // frame_sz)
          y_out = Bytes.new(y_sz)
          u_out = Bytes.new(uv_sz)
          v_out = Bytes.new(uv_sz)
          frames.each_with_index do |frame, i|
            frame.pixel_format.should eq(Kino::Video::PixelFormat::NV12)
            frame.to_i420(y_out, u_out, v_out)
            base = i * frame_sz
            plane_psnr(y_out, ref_yuv[base, y_sz]).should be > 45.0
            plane_psnr(u_out, ref_yuv[base + y_sz, uv_sz]).should be > 45.0
            plane_psnr(v_out, ref_yuv[base + y_sz + uv_sz, uv_sz]).should be > 45.0
          end
        ensure
          ivf_tmp.delete
          yuv_tmp.delete
        end
      end

      # 3. AV1 Profile 0 10-bit (libsvtav1 -pix_fmt yuv420p10le)
      if probe.decode_profile_sets["av01"]?.try(&.includes?(Kino::HW::VAAPI::VA_PROFILE_AV1_PROFILE0))
        ivf_tmp = File.tempfile("kino-hw-av1-10-ref", ".ivf")
        yuv_tmp = File.tempfile("kino-hw-av1-10-ref", ".yuv")
        begin
          enc_ok = Process.run(
            ffmpeg,
            [
              "-y", "-v", "error", "-f", "lavfi", "-i", "testsrc2=size=320x240:rate=25:duration=0.6",
              "-c:v", "libsvtav1", "-preset", "8", "-pix_fmt", "yuv420p10le",
              ivf_tmp.path,
            ],
            output: Process::Redirect::Close,
            error: Process::Redirect::Close,
          ).success?
          enc_ok.should be_true

          dec_ok = Process.run(
            ffmpeg,
            ["-y", "-v", "error", "-i", ivf_tmp.path, "-f", "rawvideo", "-pix_fmt", "yuv420p", yuv_tmp.path],
            output: Process::Redirect::Close,
            error: Process::Redirect::Close,
          ).success?
          dec_ok.should be_true

          w, h, packets = extract_ivf_packets(File.read(ivf_tmp.path).to_slice)
          ref_yuv = File.read(yuv_tmp.path).to_slice
          y_sz = w * h
          uv_sz = ((w + 1) // 2) * ((h + 1) // 2)
          frame_sz = y_sz + uv_sz * 2

          frames = [] of Kino::Video::Frame
          dec = Kino::HW::VideoDecoder.new("av01", width: w, height: h)
          begin
            packets.each_with_index do |pkt, idx|
              if frame = dec.decode_sample(pkt, pts: idx / 25.0, duration: 1.0 / 25.0, index: idx)
                frames << frame
              end
            end
          ensure
            dec.close
          end

          frames.size.should eq(ref_yuv.size // frame_sz)
          y_out = Bytes.new(y_sz)
          u_out = Bytes.new(uv_sz)
          v_out = Bytes.new(uv_sz)
          frames.each_with_index do |frame, i|
            frame.pixel_format.should eq(Kino::Video::PixelFormat::NV12)
            frame.to_i420(y_out, u_out, v_out)
            base = i * frame_sz
            plane_psnr(y_out, ref_yuv[base, y_sz]).should be > 45.0
            plane_psnr(u_out, ref_yuv[base + y_sz, uv_sz]).should be > 45.0
            plane_psnr(v_out, ref_yuv[base + y_sz + uv_sz, uv_sz]).should be > 45.0
          end
        ensure
          ivf_tmp.delete
          yuv_tmp.delete
        end
      end
    end

    it "round-trips 10-bit hardware HEVC Main 10, VP9 Profile 2, and AV1 Profile 0 encode and decode" do
      next unless Kino::HW.available?
      ffmpeg = Process.find_executable("ffmpeg")
      ffprobe = Process.find_executable("ffprobe")
      probe = Kino::HW::VAAPI.probe

      [
        {"hvc1", Kino::HW::VAAPI::VA_PROFILE_HEVC_MAIN10, "Main 10", ".h265"},
        {"vp09", Kino::HW::VAAPI::VA_PROFILE_VP9_PROFILE2, "Profile 2", ".ivf"},
        {"av01", Kino::HW::VAAPI::VA_PROFILE_AV1_PROFILE0, "Main", ".ivf"},
      ].each do |codec, va_profile, expected_profile, ext|
        next unless probe.encode_profile_map.has_key?(va_profile) && Kino::HW.decode_supported?(codec)

        width = 320
        height = 240
        src_frames = Array(Bytes).new(10) { |idx| make_gradient_rgba(width, height, idx * 12) }

        samples = [] of Kino::HW::VideoEncoder::EncodedSample
        cfg = Bytes.empty
        enc = Kino::HW::VideoEncoder.new(width, height, fps: 5, bitrate: 1_500_000, codec: codec, bit_depth: 10)
        enc.bit_depth.should eq(10)
        begin
          src_frames.each_with_index do |rgba, idx|
            samples.concat(enc.encode_frame(Kino::Video::Frame.from_rgba(rgba, width, height, index: idx)))
          end
          cfg = case codec
                when "hvc1" then enc.hvcc_config
                when "av01" then enc.av1c_config
                else             Bytes.empty
                end
        ensure
          enc.close
        end

        samples.size.should eq(src_frames.size)
        samples[0].keyframe.should be_true
        samples[5].keyframe.should be_true

        decoded = [] of Kino::Video::Frame
        dec = Kino::HW::VideoDecoder.new(codec, cfg, width: width, height: height)
        begin
          samples.each_with_index do |sample, idx|
            if frame = dec.decode_sample(sample.data, index: idx, keyframe: sample.keyframe)
              decoded << frame
            end
          end
        ensure
          dec.close
        end

        decoded.size.should eq(src_frames.size)
        decoded.each_with_index do |frame, idx|
          frame.width.should eq(width)
          frame.height.should eq(height)
          frame.pixel_format.should eq(Kino::Video::PixelFormat::NV12)
          rgb_psnr(src_frames[idx], frame.to_rgba, width, height).should be > 28.0
        end

        if ffmpeg && ffprobe
          tmp = File.tempfile("kino-hw-enc10-#{codec}", ext)
          yuv_tmp = File.tempfile("kino-hw-enc10-#{codec}", ".yuv")
          begin
            write_encoded_test_stream(tmp.path, codec, cfg, width, height, 5, samples)

            probe_out = IO::Memory.new
            pst = Process.run(
              ffprobe,
              ["-v", "error", "-select_streams", "v:0", "-show_entries", "stream=profile,pix_fmt", "-of", "csv=p=0", tmp.path],
              output: probe_out,
              error: Process::Redirect::Close,
            )
            pst.success?.should be_true
            probe_line = probe_out.to_s.strip
            probe_line.should contain(expected_profile)
            probe_line.should contain("yuv420p10le")

            err_io = IO::Memory.new
            st = Process.run(
              ffmpeg,
              ["-y", "-v", "error", "-i", tmp.path, "-f", "rawvideo", "-pix_fmt", "yuv420p", yuv_tmp.path],
              output: Process::Redirect::Close,
              error: err_io,
            )
            st.success?.should be_true
            err_io.to_s.strip.should eq("")

            ref_yuv = File.read(yuv_tmp.path).to_slice
            y_sz = width * height
            uv_sz = (width // 2) * (height // 2)
            frame_sz = y_sz + uv_sz * 2
            y_out = Bytes.new(y_sz)
            u_out = Bytes.new(uv_sz)
            v_out = Bytes.new(uv_sz)
            decoded.each_with_index do |frame, i|
              frame.to_i420(y_out, u_out, v_out)
              base = i * frame_sz
              plane_psnr(y_out, ref_yuv[base, y_sz]).should be > 45.0
              plane_psnr(u_out, ref_yuv[base + y_sz, uv_sz]).should be > 45.0
              plane_psnr(v_out, ref_yuv[base + y_sz + uv_sz, uv_sz]).should be > 45.0
            end
          ensure
            tmp.delete
            yuv_tmp.delete
          end
        end
      end
    end
  {% end %}

  it "supports block-scoped .open auto-close on AnnexBStreamDecoder, AnnexBStreamEncoder, VideoEncoder, and VideoDecoder" do
    # AnnexBStreamDecoder.open works on every platform even with empty input
    captured_annex_dec : Kino::HW::AnnexBStreamDecoder? = nil
    ret = Kino::HW::AnnexBStreamDecoder.open(IO::Memory.new) do |dec|
      captured_annex_dec = dec
      dec.closed?.should be_false
      :annex_dec_ok
    end
    ret.should eq(:annex_dec_ok)
    captured_annex_dec.not_nil!.closed?.should be_true

    # Manual close inside block is idempotent
    Kino::HW::AnnexBStreamDecoder.open(IO::Memory.new) do |dec|
      dec.close
      dec.closed?.should be_true
    end

    # Closes on exception
    err_annex_dec : Kino::HW::AnnexBStreamDecoder? = nil
    expect_raises(Exception, "boom") do
      Kino::HW::AnnexBStreamDecoder.open(IO::Memory.new) do |dec|
        err_annex_dec = dec
        raise "boom"
      end
    end
    err_annex_dec.not_nil!.closed?.should be_true

    if Kino::HW.available? && Kino::HW.encode_supported?("avc1") && Kino::HW.decode_supported?("avc1")
      width = 64
      height = 64
      frame = Kino::Video::Frame.from_rgba(make_gradient_rgba(width, height, 0), width, height)

      # AnnexBStreamEncoder.open normal + exception
      annex_io = IO::Memory.new
      captured_annex_enc : Kino::HW::AnnexBStreamEncoder? = nil
      enc_ret = Kino::HW::AnnexBStreamEncoder.open(annex_io, width, height, fps: 30) do |enc|
        captured_annex_enc = enc
        enc.closed?.should be_false
        enc.write_frame(frame)
        :annex_enc_ok
      end
      enc_ret.should eq(:annex_enc_ok)
      captured_annex_enc.not_nil!.closed?.should be_true

      err_annex_enc : Kino::HW::AnnexBStreamEncoder? = nil
      expect_raises(Exception, "boom") do
        Kino::HW::AnnexBStreamEncoder.open(IO::Memory.new, width, height) do |enc|
          err_annex_enc = enc
          raise "boom"
        end
      end
      err_annex_enc.not_nil!.closed?.should be_true

      # VideoEncoder.open normal + exception
      captured_venc : Kino::HW::VideoEncoder? = nil
      avcc = Bytes.empty
      venc_ret = Kino::HW::VideoEncoder.open(width, height, fps: 30, codec: "avc1") do |enc|
        captured_venc = enc
        enc.closed?.should be_false
        enc.encode_frame(frame)
        avcc = enc.avcc_config
        :venc_ok
      end
      venc_ret.should eq(:venc_ok)
      captured_venc.not_nil!.closed?.should be_true
      avcc.empty?.should be_false

      err_venc : Kino::HW::VideoEncoder? = nil
      expect_raises(Exception, "boom") do
        Kino::HW::VideoEncoder.open(width, height, codec: "avc1") do |enc|
          err_venc = enc
          raise "boom"
        end
      end
      err_venc.not_nil!.closed?.should be_true

      # VideoDecoder.open normal + manual close idempotency + exception
      captured_vdec : Kino::HW::VideoDecoder? = nil
      vdec_ret = Kino::HW::VideoDecoder.open("avc1", avcc) do |dec|
        captured_vdec = dec
        dec.closed?.should be_false
        :vdec_ok
      end
      vdec_ret.should eq(:vdec_ok)
      captured_vdec.not_nil!.closed?.should be_true

      Kino::HW::VideoDecoder.open("avc1", avcc) do |dec|
        dec.close
        dec.closed?.should be_true
      end

      err_vdec : Kino::HW::VideoDecoder? = nil
      expect_raises(Exception, "boom") do
        Kino::HW::VideoDecoder.open("avc1", avcc) do |dec|
          err_vdec = dec
          raise "boom"
        end
      end
      err_vdec.not_nil!.closed?.should be_true
    end
  end
end

private def write_encoded_test_stream(
  path : String,
  codec : String,
  cfg : Bytes,
  width : Int32,
  height : Int32,
  fps : Int32,
  samples : Array(Kino::HW::VideoEncoder::EncodedSample),
) : Nil
  be = IO::ByteFormat::BigEndian
  le = IO::ByteFormat::LittleEndian
  File.open(path, "wb") do |io|
    case codec
    when "avc1"
      pos = 5
      num_sps = (cfg[pos] & 0x1F_u8).to_i32; pos += 1
      num_sps.times do
        len = be.decode(UInt16, cfg[pos, 2]).to_i32; pos += 2
        io.write(Bytes[0, 0, 0, 1]); io.write(cfg[pos, len]); pos += len
      end
      num_pps = cfg[pos].to_i32; pos += 1
      num_pps.times do
        len = be.decode(UInt16, cfg[pos, 2]).to_i32; pos += 2
        io.write(Bytes[0, 0, 0, 1]); io.write(cfg[pos, len]); pos += len
      end
      samples.each { |s| Kino::HW::AnnexB.avcc_to_annex_b(s.data, io) }
    when "hvc1"
      pos = 22
      num_arrays = cfg[pos].to_i32; pos += 1
      num_arrays.times do
        pos += 1
        cnt = be.decode(UInt16, cfg[pos, 2]).to_i32; pos += 2
        cnt.times do
          len = be.decode(UInt16, cfg[pos, 2]).to_i32; pos += 2
          io.write(Bytes[0, 0, 0, 1]); io.write(cfg[pos, len]); pos += len
        end
      end
      samples.each { |s| Kino::HW::AnnexB.avcc_to_annex_b(s.data, io) }
    else
      fourcc = codec == "vp09" ? "VP90" : "AV01"
      io.write("DKIF".to_slice)
      io.write_bytes(0_u16, le)
      io.write_bytes(32_u16, le)
      io.write(fourcc.to_slice)
      io.write_bytes(width.to_u16, le)
      io.write_bytes(height.to_u16, le)
      io.write_bytes(fps.to_u32, le)
      io.write_bytes(1_u32, le)
      io.write_bytes(samples.size.to_u32, le)
      io.write_bytes(0_u32, le)
      samples.each_with_index do |s, idx|
        io.write_bytes(s.data.size.to_u32, le)
        io.write_bytes(idx.to_u64, le)
        io.write(s.data)
      end
    end
  end
end

private def plane_psnr(a : Bytes, b : Bytes) : Float64
  mse = 0.0
  a.size.times do |i|
    d = a[i].to_f64 - b[i].to_f64
    mse += d * d
  end
  mse /= a.size.to_f64
  return 99.0 if mse < 1e-6
  10.0 * Math.log10((255.0 * 255.0) / mse)
end

private def extract_ivf_packets(data : Bytes) : {Int32, Int32, Array(Bytes)}
  le = IO::ByteFormat::LittleEndian
  w = le.decode(UInt16, data[12, 2]).to_i32
  h = le.decode(UInt16, data[14, 2]).to_i32
  pos = 32
  packets = [] of Bytes
  while pos + 12 <= data.size
    sz = le.decode(UInt32, data[pos, 4]).to_i32
    pos += 12
    break if pos + sz > data.size
    packets << data[pos, sz]
    pos += sz
  end
  {w, h, packets}
end

private class TestBitWriter
  @bits = [] of Int32

  def write_bits(val : Int32, n : Int32) : Nil
    (n - 1).downto(0) { |i| @bits << ((val >> i) & 1) }
  end

  def write_ue(val : Int32) : Nil
    code = val + 1
    bits = 0
    tmp = code
    while tmp > 0
      bits += 1
      tmp >>= 1
    end
    (bits - 1).times { @bits << 0 }
    write_bits(code, bits)
  end

  def write_se(val : Int32) : Nil
    code = val <= 0 ? (-2 * val) : (2 * val - 1)
    write_ue(code)
  end

  def finish_nal(header_byte : UInt8) : Bytes
    @bits << 1 # rbsp_stop_one_bit
    while (@bits.size & 7) != 0
      @bits << 0
    end
    io = IO::Memory.new
    io.write_byte(header_byte)
    zeros = 0
    (@bits.size // 8).times do |i|
      b = 0_u8
      8.times { |j| b = (b << 1) | @bits[i * 8 + j].to_u8 }
      if zeros == 2 && b <= 3_u8
        io.write_byte(0x03_u8)
        zeros = 0
      end
      io.write_byte(b)
      zeros = b == 0_u8 ? zeros + 1 : 0
    end
    io.to_slice
  end
end

private def build_test_h264_sps(*, profile_idc : Int32, level_idc : Int32, width_mbs : Int32, height_mbs : Int32, max_ref : Int32) : Bytes
  bw = TestBitWriter.new
  bw.write_bits(profile_idc, 8)
  bw.write_bits(0, 8) # constraints
  bw.write_bits(level_idc, 8)
  bw.write_ue(0) # sps_id
  if profile_idc == 100
    bw.write_ue(1)      # chroma_format_idc = 4:2:0
    bw.write_ue(0)      # bit_depth_luma_minus8
    bw.write_ue(0)      # bit_depth_chroma_minus8
    bw.write_bits(0, 1) # qpprime_y_zero_transform_bypass_flag
    bw.write_bits(0, 1) # seq_scaling_matrix_present_flag
  end
  bw.write_ue(0) # log2_max_frame_num_minus4 (4 bits)
  bw.write_ue(0) # pic_order_cnt_type = 0
  bw.write_ue(0) # log2_max_pic_order_cnt_lsb_minus4 (4 bits)
  bw.write_ue(max_ref)
  bw.write_bits(0, 1) # gaps_in_frame_num_value_allowed_flag
  bw.write_ue(width_mbs - 1)
  bw.write_ue(height_mbs - 1)
  bw.write_bits(1, 1) # frame_mbs_only_flag
  bw.write_bits(1, 1) # direct_8x8_inference_flag
  bw.write_bits(0, 1) # frame_cropping_flag
  bw.write_bits(0, 1) # vui_parameters_present_flag
  bw.finish_nal(0x67_u8)
end

private def build_test_h264_pps(*, cabac : Bool, transform_8x8 : Bool, weighted_bipred_idc : Int32) : Bytes
  bw = TestBitWriter.new
  bw.write_ue(0) # pps_id
  bw.write_ue(0) # sps_id
  bw.write_bits(cabac ? 1 : 0, 1)
  bw.write_bits(0, 1) # pic_order_present_flag
  bw.write_ue(0)      # num_slice_groups_minus1
  bw.write_ue(0)      # num_ref_idx_l0_default_active_minus1
  bw.write_ue(0)      # num_ref_idx_l1_default_active_minus1
  bw.write_bits(0, 1) # weighted_pred_flag
  bw.write_bits(weighted_bipred_idc, 2)
  bw.write_se(0)      # pic_init_qp_minus26
  bw.write_se(0)      # pic_init_qs_minus26
  bw.write_se(0)      # chroma_qp_index_offset
  bw.write_bits(1, 1) # deblocking_filter_control_present_flag
  bw.write_bits(0, 1) # constrained_intra_pred_flag
  bw.write_bits(0, 1) # redundant_pic_cnt_present_flag
  if transform_8x8
    bw.write_bits(1, 1) # transform_8x8_mode_flag
    bw.write_bits(0, 1) # pic_scaling_matrix_present_flag
    bw.write_se(0)      # second_chroma_qp_index_offset
  end
  bw.finish_nal(0x68_u8)
end

private def build_test_h264_slice(*, nal_ref_idc : Int32, nal_type : Int32, slice_type : Int32, frame_num : Int32, poc_lsb : Int32, cabac : Bool) : Bytes
  bw = TestBitWriter.new
  bw.write_ue(0)          # first_mb_in_slice
  bw.write_ue(slice_type) # slice_type
  bw.write_ue(0)          # pps_id
  bw.write_bits(frame_num, 4)
  bw.write_ue(0) if nal_type == 5 # idr_pic_id
  bw.write_bits(poc_lsb, 4)
  bw.write_bits(1, 1) if slice_type == 1 # direct_spatial_mv_pred_flag
  if slice_type == 0 || slice_type == 1
    bw.write_bits(0, 1)                    # num_ref_idx_active_override_flag
    bw.write_bits(0, 1)                    # ref_pic_list_mod_l0
    bw.write_bits(0, 1) if slice_type == 1 # ref_pic_list_mod_l1
  end
  if nal_ref_idc != 0
    if nal_type == 5
      bw.write_bits(0, 1) # no_output_of_prior_pics
      bw.write_bits(0, 1) # long_term_reference_flag
    else
      bw.write_bits(0, 1) # adaptive_ref_pic_marking_mode_flag
    end
  end
  bw.write_ue(0) if cabac && slice_type != 2 # cabac_init_idc
  bw.write_se(0)                             # slice_qp_delta
  bw.write_ue(0)                             # disable_deblocking_filter_idc
  bw.write_se(0)                             # alpha
  bw.write_se(0)                             # beta
  bw.finish_nal(((nal_ref_idc << 5) | nal_type).to_u8)
end

private def mp4_child_offset(btype : String) : Int32?
  case btype
  when "moov", "trak", "mdia", "minf", "stbl" then 8
  when "stsd"                                 then 16
  when "vp09", "av01"                         then 8 + 78
  end
end

private def extract_mp4_box(data : Bytes, target : String, start_pos : Int32 = 0, end_pos : Int32 = data.size) : Bytes?
  be = IO::ByteFormat::BigEndian
  pos = start_pos
  while pos + 8 <= end_pos
    size = be.decode(UInt32, data[pos, 4]).to_i32
    size = end_pos - pos if size == 0
    break if size < 8 || pos + size > end_pos
    btype = String.new(data[pos + 4, 4])
    return data[pos + 8, size - 8] if btype == target

    if child_off = mp4_child_offset(btype)
      found = extract_mp4_box(data, target, pos + child_off, pos + size)
      return found if found
    end
    pos += size
  end
  nil
end

private def extract_mp4_samples(data : Bytes) : Array(Bytes)
  be = IO::ByteFormat::BigEndian
  stsz = extract_mp4_box(data, "stsz")
  stco = extract_mp4_box(data, "stco")
  return [] of Bytes unless stsz && stco && stsz.size >= 12 && stco.size >= 8

  sample_size = be.decode(UInt32, stsz[4, 4]).to_i32
  sample_count = be.decode(UInt32, stsz[8, 4]).to_i32
  chunk_offset = be.decode(UInt32, stco[8, 4]).to_i32

  samples = [] of Bytes
  offset = chunk_offset
  sample_count.times do |i|
    sz = sample_size > 0 ? sample_size : be.decode(UInt32, stsz[12 + i * 4, 4]).to_i32
    break if offset + sz > data.size
    samples << data[offset, sz]
    offset += sz
  end
  samples
end
