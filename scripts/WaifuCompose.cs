using System;
using System.Collections.Generic;
using System.Drawing;
using System.Drawing.Drawing2D;
using System.Drawing.Imaging;
using System.IO;
using System.Runtime.InteropServices;

// PS 5.1 compiles this as C# 5 / .NET 4.x. Keep the language surface old.
public static class WaifuCompose
{
    public static string Render(
        string srcPath,
        string dstPath,
        int canvasW,
        int canvasH,
        double charHeightFrac,
        double maxWidthFrac,
        double fadeStart,
        double fadeEnd,
        int marginRight,
        int marginBottom,
        int inkR,
        int inkG,
        int inkB)
    {
        if (srcPath == null || dstPath == null) return null;
        if (canvasW < 64 || canvasH < 64) return null;
        if (charHeightFrac < 0.2) charHeightFrac = 0.2;
        if (charHeightFrac > 0.95) charHeightFrac = 0.95;
        if (maxWidthFrac < 0.15) maxWidthFrac = 0.15;
        if (maxWidthFrac > 0.7) maxWidthFrac = 0.7;
        if (fadeEnd <= fadeStart) fadeEnd = fadeStart + 0.08;

        Bitmap src = null;
        Bitmap dst = null;
        try
        {
            src = LoadBgra(srcPath, 2400);
            if (src == null) return null;

            if (!HasCutoutAlpha(src))
            {
                KnockoutStudioVoid(src);
            }

            Rectangle trim = TrimOpaque(src, 12);
            if (trim.Width < 8 || trim.Height < 8)
            {
                src.Dispose();
                src = LoadBgra(srcPath, 2400);
                trim = new Rectangle(0, 0, src.Width, src.Height);
            }
            else
            {
                int pad = 3;
                int x0 = Math.Max(0, trim.X - pad);
                int y0 = Math.Max(0, trim.Y - pad);
                int x1 = Math.Min(src.Width, trim.Right + pad);
                int y1 = Math.Min(src.Height, trim.Bottom + pad);
                trim = Rectangle.FromLTRB(x0, y0, x1, y1);
            }

            int targetH = Math.Max(32, (int)(canvasH * charHeightFrac));
            double scale = (double)targetH / (double)trim.Height;
            int maxW = Math.Max(32, (int)(canvasW * maxWidthFrac));
            if (trim.Width * scale > maxW) scale = (double)maxW / (double)trim.Width;
            int tw = Math.Max(1, (int)Math.Round(trim.Width * scale));
            int th = Math.Max(1, (int)Math.Round(trim.Height * scale));
            int dx = canvasW - tw - Math.Max(0, marginRight);
            int dy = canvasH - th - Math.Max(0, marginBottom);
            if (dx < 0) dx = 0;
            if (dy < 0) dy = 0;

            dst = new Bitmap(canvasW, canvasH, PixelFormat.Format32bppArgb);
            dst.SetResolution(96, 96);
            using (Graphics g = Graphics.FromImage(dst))
            {
                g.Clear(Color.Transparent);
                g.CompositingMode = CompositingMode.SourceOver;
                g.CompositingQuality = CompositingQuality.HighQuality;
                g.InterpolationMode = InterpolationMode.HighQualityBicubic;
                g.SmoothingMode = SmoothingMode.HighQuality;
                g.PixelOffsetMode = PixelOffsetMode.HighQuality;
                g.DrawImage(src, new Rectangle(dx, dy, tw, th), trim, GraphicsUnit.Pixel);
            }
            src.Dispose();
            src = null;

            ApplyFadeWash(dst, fadeStart, fadeEnd, inkR, inkG, inkB);
            string pal = SamplePalette(dst, inkR, inkG, inkB);

            string dir = Path.GetDirectoryName(dstPath);
            if (!string.IsNullOrEmpty(dir) && !Directory.Exists(dir)) Directory.CreateDirectory(dir);
            dst.Save(dstPath, ImageFormat.Png);
            return pal;
        }
        catch
        {
            return null;
        }
        finally
        {
            if (src != null) src.Dispose();
            if (dst != null) dst.Dispose();
        }
    }

    static Bitmap LoadBgra(string path, int maxSide)
    {
        using (FileStream fs = new FileStream(path, FileMode.Open, FileAccess.Read, FileShare.ReadWrite))
        using (Image img = Image.FromStream(fs, true, false))
        {
            int w = img.Width;
            int h = img.Height;
            if (w < 1 || h < 1) return null;
            if (w > maxSide || h > maxSide)
            {
                double s = (double)maxSide / (double)Math.Max(w, h);
                w = Math.Max(1, (int)Math.Round(w * s));
                h = Math.Max(1, (int)Math.Round(h * s));
            }
            Bitmap bmp = new Bitmap(w, h, PixelFormat.Format32bppArgb);
            using (Graphics g = Graphics.FromImage(bmp))
            {
                g.Clear(Color.Transparent);
                g.InterpolationMode = InterpolationMode.HighQualityBicubic;
                g.DrawImage(img, 0, 0, w, h);
            }
            return bmp;
        }
    }

    static bool HasCutoutAlpha(Bitmap bmp)
    {
        int w = bmp.Width;
        int h = bmp.Height;
        int[] xs = new int[] { 1, w / 2, w - 2 };
        int[] ys = new int[] { 1, h / 2, h - 2 };
        int transparent = 0;
        int samples = 0;
        for (int i = 0; i < xs.Length; i++)
        {
            for (int j = 0; j < ys.Length; j++)
            {
                if (i == 1 && j == 1) continue;
                Color c = bmp.GetPixel(xs[i], ys[j]);
                samples++;
                if (c.A < 16) transparent++;
            }
        }
        return transparent >= 3;
    }

    static int Dist2(int r1, int g1, int b1, int r2, int g2, int b2)
    {
        int dr = r1 - r2;
        int dg = g1 - g2;
        int db = b1 - b2;
        return dr * dr + dg * dg + db * db;
    }

    static void KnockoutStudioVoid(Bitmap bmp)
    {
        int w = bmp.Width;
        int h = bmp.Height;
        BitmapData data = bmp.LockBits(
            new Rectangle(0, 0, w, h),
            ImageLockMode.ReadWrite,
            PixelFormat.Format32bppArgb);
        try
        {
            int stride = data.Stride;
            int len = stride * h;
            byte[] px = new byte[len];
            Marshal.Copy(data.Scan0, px, 0, len);

            // Key off the LEFT band. Characters sit on the right and often touch
            // the right/bottom edges, so corner-agreement tests falsely skip knockout.
            int band = Math.Max(10, w / 4);
            long rSum = 0, gSum = 0, bSum = 0;
            long rSq = 0, gSq = 0, bSq = 0;
            int n = 0;
            for (int y = 0; y < h; y += 3)
            {
                int row = y * stride;
                for (int x = 0; x < band; x += 3)
                {
                    int off = row + x * 4;
                    int bb = px[off];
                    int gg = px[off + 1];
                    int rr = px[off + 2];
                    rSum += rr; gSum += gg; bSum += bb;
                    rSq += rr * rr; gSq += gg * gg; bSq += bb * bb;
                    n++;
                }
            }
            if (n < 20) return;
            double rMean = rSum / (double)n;
            double gMean = gSum / (double)n;
            double bMean = bSum / (double)n;
            double rVar = rSq / (double)n - rMean * rMean;
            double gVar = gSq / (double)n - gMean * gMean;
            double bVar = bSq / (double)n - bMean * bMean;
            // Busy photographic backgrounds: leave pixels, rely on the left fade.
            if (rVar > 520 || gVar > 520 || bVar > 520) return;

            int keyR = (int)rMean;
            int keyG = (int)gMean;
            int keyB = (int)bMean;
            int tol = 44;
            int tol2 = tol * tol * 3 / 2;

            byte[] mask = new byte[w * h];
            Stack<int> stack = new Stack<int>(w * 8 + h * 8);
            for (int x = 0; x < w; x++)
            {
                stack.Push(x);
                stack.Push((h - 1) * w + x);
            }
            for (int y = 0; y < h; y++)
            {
                stack.Push(y * w);
                stack.Push(y * w + (w - 1));
            }

            int killed = 0;
            while (stack.Count > 0)
            {
                int i = stack.Pop();
                if (i < 0 || i >= w * h) continue;
                if (mask[i] != 0) continue;
                int x = i % w;
                int y = i / w;
                int off = y * stride + x * 4;
                int d = Dist2(px[off + 2], px[off + 1], px[off], keyR, keyG, keyB);
                if (d > tol2)
                {
                    mask[i] = 2;
                    continue;
                }
                mask[i] = 1;
                killed++;
                if (x > 0) stack.Push(i - 1);
                if (x + 1 < w) stack.Push(i + 1);
                if (y > 0) stack.Push(i - w);
                if (y + 1 < h) stack.Push(i + w);
            }

            int remain = w * h - killed;
            if (killed < w * h / 8 || remain < w * h / 40) return;

            for (int y = 0; y < h; y++)
            {
                int row = y * stride;
                for (int x = 0; x < w; x++)
                {
                    if (mask[y * w + x] == 1)
                    {
                        px[row + x * 4 + 3] = 0;
                    }
                }
            }

            FeatherAlpha(px, w, h, stride);
            Marshal.Copy(px, 0, data.Scan0, len);
        }
        finally
        {
            bmp.UnlockBits(data);
        }
    }

    static void FeatherAlpha(byte[] px, int w, int h, int stride)
    {
        byte[] a0 = new byte[w * h];
        for (int y = 0; y < h; y++)
        {
            int row = y * stride;
            for (int x = 0; x < w; x++) a0[y * w + x] = px[row + x * 4 + 3];
        }
        for (int y = 0; y < h; y++)
        {
            int row = y * stride;
            for (int x = 0; x < w; x++)
            {
                int a = a0[y * w + x];
                if (a == 0) continue;
                int dead = 0;
                int total = 0;
                for (int dy = -3; dy <= 3; dy++)
                {
                    int yy = y + dy;
                    if (yy < 0 || yy >= h) continue;
                    for (int dx = -3; dx <= 3; dx++)
                    {
                        int xx = x + dx;
                        if (xx < 0 || xx >= w) continue;
                        total++;
                        if (a0[yy * w + xx] < 8) dead++;
                    }
                }
                if (dead == 0) continue;
                int na = (int)(a * (1.0 - (dead / (double)total) * 0.92));
                if (na < 0) na = 0;
                if (na > 255) na = 255;
                px[row + x * 4 + 3] = (byte)na;

                // Despill: pull fringe RGB away from washed void toward the pixel itself, darken slightly.
                if (dead > 4)
                {
                    double t = dead / (double)total;
                    int off = row + x * 4;
                    px[off] = (byte)(px[off] * (1.0 - 0.25 * t));
                    px[off + 1] = (byte)(px[off + 1] * (1.0 - 0.25 * t));
                    px[off + 2] = (byte)(px[off + 2] * (1.0 - 0.25 * t));
                }
            }
        }
    }

    static Rectangle TrimOpaque(Bitmap bmp, int alphaMin)
    {
        int w = bmp.Width;
        int h = bmp.Height;
        BitmapData data = bmp.LockBits(
            new Rectangle(0, 0, w, h),
            ImageLockMode.ReadOnly,
            PixelFormat.Format32bppArgb);
        try
        {
            int stride = data.Stride;
            byte[] px = new byte[stride * h];
            Marshal.Copy(data.Scan0, px, 0, px.Length);
            int x0 = w, y0 = h, x1 = -1, y1 = -1;
            for (int y = 0; y < h; y++)
            {
                int row = y * stride;
                for (int x = 0; x < w; x++)
                {
                    if (px[row + x * 4 + 3] > alphaMin)
                    {
                        if (x < x0) x0 = x;
                        if (x > x1) x1 = x;
                        if (y < y0) y0 = y;
                        if (y > y1) y1 = y;
                    }
                }
            }
            if (x1 < 0) return new Rectangle(0, 0, 0, 0);
            return Rectangle.FromLTRB(x0, y0, x1 + 1, y1 + 1);
        }
        finally
        {
            bmp.UnlockBits(data);
        }
    }

    static double Smoothstep(double t)
    {
        if (t <= 0) return 0;
        if (t >= 1) return 1;
        return t * t * (3 - 2 * t);
    }

    static void ApplyFadeWash(Bitmap bmp, double fadeStart, double fadeEnd, int inkR, int inkG, int inkB)
    {
        int w = bmp.Width;
        int h = bmp.Height;
        BitmapData data = bmp.LockBits(
            new Rectangle(0, 0, w, h),
            ImageLockMode.ReadWrite,
            PixelFormat.Format32bppArgb);
        try
        {
            int stride = data.Stride;
            byte[] px = new byte[stride * h];
            Marshal.Copy(data.Scan0, px, 0, px.Length);
            for (int y = 0; y < h; y++)
            {
                int row = y * stride;
                for (int x = 0; x < w; x++)
                {
                    int off = row + x * 4;
                    int a = px[off + 3];
                    if (a == 0) continue;
                    double u = x / (double)w;
                    double fade = Smoothstep((u - fadeStart) / (fadeEnd - fadeStart));
                    // Keep a thin fully-clear text column on the left.
                    a = (int)Math.Round(a * fade);
                    if (a < 1)
                    {
                        px[off + 3] = 0;
                        continue;
                    }
                    if (a > 255) a = 255;
                    // Slight indigo wash so the figure sits in the same night as the terminal.
                    double wash = 0.10 * fade;
                    px[off] = (byte)(px[off] * (1.0 - wash) + inkB * wash);
                    px[off + 1] = (byte)(px[off + 1] * (1.0 - wash) + inkG * wash);
                    px[off + 2] = (byte)(px[off + 2] * (1.0 - wash) + inkR * wash);
                    px[off + 3] = (byte)a;
                }
            }
            Marshal.Copy(px, 0, data.Scan0, px.Length);
        }
        finally
        {
            bmp.UnlockBits(data);
        }
    }

    static string Hex(int r, int g, int b)
    {
        if (r < 0) r = 0; if (r > 255) r = 255;
        if (g < 0) g = 0; if (g > 255) g = 255;
        if (b < 0) b = 0; if (b > 255) b = 255;
        return string.Format("#{0:X2}{1:X2}{2:X2}", r, g, b);
    }

    static string SamplePalette(Bitmap bmp, int inkR, int inkG, int inkB)
    {
        int w = bmp.Width;
        int h = bmp.Height;
        BitmapData data = bmp.LockBits(
            new Rectangle(0, 0, w, h),
            ImageLockMode.ReadOnly,
            PixelFormat.Format32bppArgb);
        try
        {
            int stride = data.Stride;
            byte[] px = new byte[stride * h];
            Marshal.Copy(data.Scan0, px, 0, px.Length);

            long rSum = 0, gSum = 0, bSum = 0;
            int count = 0;
            int bestChroma = -1;
            int accR = 0, accG = 0, accB = 0;

            for (int y = 0; y < h; y += 2)
            {
                int row = y * stride;
                for (int x = w / 2; x < w; x += 2)
                {
                    int off = row + x * 4;
                    int a = px[off + 3];
                    if (a < 180) continue;
                    int b = px[off];
                    int g = px[off + 1];
                    int r = px[off + 2];
                    int max = r; if (g > max) max = g; if (b > max) max = b;
                    int min = r; if (g < min) min = g; if (b < min) min = b;
                    if (max < 40 || min > 245) continue;
                    rSum += r; gSum += g; bSum += b;
                    count++;
                    int chroma = max - min;
                    int luma = (r * 3 + g * 6 + b) / 10;
                    if (chroma > bestChroma && luma > 50 && luma < 230)
                    {
                        bestChroma = chroma;
                        accR = r; accG = g; accB = b;
                    }
                }
            }

            if (count < 8)
            {
                return "accent=#C45C6A;cursor=#C45C6A;selection=#2A3A54;dominant=#8FA4C4";
            }
            int dR = (int)(rSum / count);
            int dG = (int)(gSum / count);
            int dB = (int)(bSum / count);
            if (bestChroma < 18)
            {
                accR = dR; accG = dG; accB = dB;
            }
            // Selection: mix accent into ink, keep it readable.
            int sR = (int)(accR * 0.22 + inkR * 0.78);
            int sG = (int)(accG * 0.22 + inkG * 0.78);
            int sB = (int)(accB * 0.22 + inkB * 0.78);
            return "accent=" + Hex(accR, accG, accB)
                + ";cursor=" + Hex(accR, accG, accB)
                + ";selection=" + Hex(sR, sG, sB)
                + ";dominant=" + Hex(dR, dG, dB);
        }
        finally
        {
            bmp.UnlockBits(data);
        }
    }
}
