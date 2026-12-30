// Sparse three-level Lucas-Kanade tracks on static scene, with round-trip rejection.
#include <cstdio>
#include <vector>
#include <cmath>
#include <algorithm>
using namespace std;
const int W = 864, H = 486;
struct P {
    float x, y;
    P operator+(P b) const { return {x + b.x, y + b.y}; }
    P operator-(P b) const { return {x - b.x, y - b.y}; }
    P operator*(float s) const { return {x * s, y * s}; }
    float n2() const { return x * x + y * y; }
};
struct Image {
    int w, h;
    vector<float> d;
    float at(int x, int y) const { return d[y * w + x]; }
    void init(int width, int height) {
        w = width;
        h = height;
        d.resize(w * h);
    }
    bool on(P p, int r) const { return p.x > r && p.x < w - r - 1 && p.y > r && p.y < h - r - 1; }
    float sample(P p) const {
        int x = (int)p.x, y = (int)p.y;
        float u = p.x - x, v = p.y - y;
        const float *a = &d[y * w + x];
        return (a[0] * (1 - u) + a[1] * u) * (1 - v) + (a[w] * (1 - u) + a[w + 1] * u) * v;
    }
};
const int L = 3;
struct Pyramid {
    Image im[L];
    void set(const unsigned char *rgb) {
        im[0].init(W, H);
        for (int i = 0; i < W * H; i++)
            im[0].d[i] = (rgb[3 * i] + rgb[3 * i + 1] * 2 + rgb[3 * i + 2]) * .25f;
        for (int l = 1; l < L; l++) {
            auto &a = im[l - 1], &b = im[l];
            b.init(a.w / 2, a.h / 2);
            for (int y = 1; y < b.h; y++)
                for (int x = 1; x < b.w; x++) {
                    float v = 0;
                    for (int j = -1; j <= 1; j++) {
                        int k = (2 * y + j) * a.w + 2 * x;
                        v += (a.d[k - 1] + 2 * a.d[k] + a.d[k + 1]) * (j == 0 ? 2 : 1);
                    }
                    b.d[y * b.w + x] = v / 16;
                }
        }
    }
};
bool flow(const Pyramid &from, const Pyramid &to, P p, P &q, int top) {
    const int R = 5;
    for (int l = top; l >= 0; l--) {
        float f = 1.f / (1 << l);
        auto &a = from.im[l], &b = to.im[l];
        P s = p * f, t = q * f;
        if (!a.on(s, R + 2) || !b.on(t, R + 2)) {
            if (l == 0)
                return false;
            continue;
        }
        float gx[121], gy[121], z[121], xx = 0, xy = 0, yy = 0;
        int k = 0;
        for (int y = -R; y <= R; y++)
            for (int x = -R; x <= R; x++, k++) {
                P c = s + P{float(x), float(y)};
                z[k] = a.sample(c);
                float u = gx[k] = (a.sample(c + P{1, 0}) - a.sample(c - P{1, 0})) * 0.5f;
                float v = gy[k] = (a.sample(c + P{0, 1}) - a.sample(c - P{0, 1})) * 0.5f;
                xx += u * u;
                xy += u * v;
                yy += v * v;
            }
        float det = xx * yy - xy * xy;
        if (det < 200 * (xx + yy) + 1) {
            if (!l)
                return false;
            continue;
        }
        for (int i = 0; i < 9; i++) {
            if (!b.on(t, R + 1))
                return false;
            float ex = 0, ey = 0, err = 0;
            k = 0;
            for (int y = -R; y <= R; y++)
                for (int x = -R; x <= R; x++, k++) {
                    float v = z[k] - b.sample(t + P{float(x), float(y)});
                    ex += v * gx[k];
                    ey += v * gy[k];
                    err += abs(v);
                }
            P step = {(ex * yy - ey * xy) / det, (ey * xx - ex * xy) / det};
            if (step.n2() > 36)
                return false;
            t = t + step;
            if (i == 8 || step.n2() < .0025f) {
                if (l == 0 && err > 121 * 16)
                    return false;
                break;
            }
        }
        q = t * (1 / f);
    }
    return true;
}
struct Track {
    P p, v;
    int id;
};
int main() {
    vector<unsigned char> rgb(3 * W * H);
    Pyramid a, b;
    vector<Track> tracks;
    int id = 0;
    for (int t = 0; fread(rgb.data(), 1, rgb.size(), stdin) == rgb.size(); t++) {
        b.set(rgb.data());
        vector<Track> next;
        const int S = 22, cols = (W + S - 1) / S;
        bool occupied[cols * H] = {};
        auto add = [&](P p, P v, int idx) {
            if (!b.im[0].on(p, 5) || p.y > 326 || (p.y > 256 && abs(p.x - 432) < 155))
                return;
            // Count yellow or turquoise neighbours. These are colour candidates only.
            int hits = 0;
            for (int y = -4; y <= 4; y += 2)
                for (int x = -4; x <= 4; x += 2) {
                    int j = (int(p.y) + y) * W + int(p.x) + x;
                    int r = rgb[3 * j], g = rgb[3 * j + 1], blue = rgb[3 * j + 2];
                    if ((g - blue > 52 && r - blue > 45 && g > 110) ||
                        (g - r > 29 && blue - r > 20 && g > 96))
                        hits++;
                }
            printf("%d %d %.2f %.2f %d\n", t, idx, p.x, p.y, hits);
            occupied[int(p.y) / S * cols + int(p.x) / S] = true;
            next.push_back({p, v, idx});
        };
        for (auto &r : tracks) {
            P q = r.p + r.v;
            if (!flow(a, b, r.p, q, L - 1))
                continue;
            P back = r.p;
            if (!flow(b, a, q, back, 0) || (back - r.p).n2() > .55)
                continue;
            add(q, q - r.p, r.id);
        }
        if (t % 3 == 0) {
            auto &im = b.im[0];
            for (int y0 = 0; y0 < 310; y0 += S)
                for (int x0 = 0; x0 < W; x0 += S) {
                    if (occupied[y0 / S * cols + x0 / S])
                        continue;
                    float best = 2400;
                    P p = {};
                    for (int y = max(y0, 10); y < y0 + S; y += 3)
                        for (int x = max(10, x0); x < min(W - 10, x0 + S); x += 3) {
                            float xx = 0, xy = 0, yy = 0;
                            for (int j = -2; j <= 2; j++)
                                for (int i = -2; i <= 2; i++) {
                                    int u = x + i, v = y + j;
                                    float dx = im.at(u + 1, v) - im.at(u - 1, v),
                                          dy = im.at(u, v + 1) - im.at(u, v - 1);
                                    xx += dx * dx;
                                    xy += dx * dy;
                                    yy += dy * dy;
                                }
                            float s = (xx * yy - xy * xy) / (xx + yy + 1);
                            if (s > best) {
                                best = s;
                                p = {float(x), float(y)};
                            }
                        }
                    if (p.x)
                        add(p, P{0, 0}, ++id);
                }
        }
        tracks.swap(next);
        swap(a, b);
    }
}
