package plotkit.chart

import plotkit.core.*
import plotkit.svg.*

/**
 * 绘图区框架: 负责留边距布局、坐标轴、网格、标题, 并对外暴露坐标映射.
 *
 * 支持两种 x 轴:
 *   - 分类轴 (numericX = false): 由 [drawXLabels] 按等宽分档绘制标签, 用于柱状图/折线图;
 *   - 数值轴 (numericX = true):  按 nice ticks 绘制刻度, 用于散点图.
 */
public class PlotFrame {
    public let doc: SvgDoc
    public let opts: ChartOptions
    public let x0: Float64
    public let y0: Float64
    public let w: Float64
    public let h: Float64
    public let yScale: LinearScale
    public let ticks: Array<Float64>
    public let numericX: Bool
    /** 数值 x 轴的比例尺; 分类轴时为 None */
    public let xScale: Option<LinearScale>
    public let xTickValues: Array<Float64>

    public init(opts: ChartOptions,
                xDataMin: Float64, xDataMax: Float64,
                yDataMin: Float64, yDataMax: Float64,
                numericX: Bool) {
        let th = opts.theme
        let padL = 72.0
        let padR = 32.0
        let padT = if (opts.title.size > 0) { 58.0 } else { 32.0 }
        let padB = if (opts.xLabel.size > 0) { 78.0 } else { 56.0 }

        let px = padL
        let py = padT
        let pw = opts.width - padL - padR
        let ph = opts.height - padT - padB

        // y 轴: 以美观刻度的端点作为实际值域
        var ylo = yDataMin
        var yhi = yDataMax
        if (yhi > ylo) {
            let span = yhi - ylo
            yhi = yhi + span * 0.05
            if (!(opts.fromZero && ylo > 0.0)) {
                ylo = ylo - span * 0.05
            }
        }
        if (opts.fromZero && ylo > 0.0) {
            ylo = 0.0
        }
        let ytk = niceTicks(ylo, yhi, opts.yTicks)

        // x 轴: 数值模式下同样先取美观刻度
        var xtk = Array<Float64>()
        var xs: Option<LinearScale> = None
        if (numericX) {
            let t = niceTicks(xDataMin, xDataMax, opts.xTicks)
            xtk = t
            xs = Some(LinearScale(t[0], t[t.size - 1], px, px + pw))
        }

        this.opts = opts
        this.x0 = px
        this.y0 = py
        this.w = pw
        this.h = ph
        this.ticks = ytk
        this.numericX = numericX
        this.xScale = xs
        this.xTickValues = xtk
        // SVG 的 y 轴向下增长, 因此值域上界映射到绘图区顶部
        this.yScale = LinearScale(ytk[0], ytk[ytk.size - 1], py + ph, py)

        let doc = SvgDoc(opts.width, opts.height, th.background)
        this.doc = doc

        // 绘图区背景
        doc.rect(px, py, pw, ph, th.plotBackground, "", 0.0)

        // 水平网格线与 y 轴刻度标签
        for (t in ytk) {
            let yy = this.yScale.map(t)
            if (opts.showGrid) {
                doc.dashedLine(px, yy, px + pw, yy, th.gridColor, 1.0, "3 3")
            }
            doc.line(px - 4.0, yy, px, yy, th.axisColor, 1.0)
            doc.text(px - 12.0, yy + 4.0, label(t), "end", FS_TICK, th.textColor, 0.0)
        }

        // 数值 x 轴的竖直网格线与刻度标签
        if (numericX) {
            match (xs) {
                case Some(sc) =>
                    for (t in xtk) {
                        let xx = sc.map(t)
                        if (opts.showGrid) {
                            doc.dashedLine(xx, py, xx, py + ph, th.gridColor, 1.0, "3 3")
                        }
                        doc.line(xx, py + ph, xx, py + ph + 5.0, th.axisColor, 1.0)
                        doc.text(xx, py + ph + 22.0, label(t), "middle", FS_TICK, th.textColor, 0.0)
                    }
                case None => ()
            }
        }

        // 坐标轴: 只留一条浅色基线, 不再画 L 形轴线
        doc.line(px, py + ph, px + pw, py + ph, th.axisColor, 1.0)

        // 标题
        if (opts.title.size > 0) {
            doc.textW(opts.width / 2.0, 36.0, opts.title, "middle", FS_TITLE, th.titleColor, 0.0, "700")
        }
        // y 轴标题 (竖排)
        if (opts.yLabel.size > 0) {
            doc.text(20.0, py + ph / 2.0, opts.yLabel, "middle", FS_AXIS, th.textColor, -90.0)
        }
        // x 轴标题
        if (opts.xLabel.size > 0) {
            doc.text(px + pw / 2.0, opts.height - 18.0, opts.xLabel, "middle", FS_AXIS, th.textColor, 0.0)
        }
    }

    /** 每个分类占据的横向宽度 */
    public func bandWidth(n: Int64): Float64 {
        if (n <= 0) {
            return this.w
        }
        return this.w / Float64(n)
    }

    /** 第 i 个分类的中心 x 坐标 */
    public func bandCenter(i: Int64, n: Int64): Float64 {
        return this.x0 + this.bandWidth(n) * (Float64(i) + 0.5)
    }

    /** 数值 x 轴映射; 分类轴时返回 x0 */
    public func mapX(v: Float64): Float64 {
        match (this.xScale) {
            case Some(sc) => return sc.map(v)
            case None => return this.x0
        }
    }

    /** 绘制 x 轴分类标签 (仅分类轴); 分类过密时按步长抽稀, 避免标签重叠 */
    public func drawXLabels(labels: Array<String>): Unit {
        if (this.numericX) {
            return
        }
        let n = labels.size
        if (n == 0) {
            return
        }
        let bw = this.bandWidth(n)
        let maxW = maxTextWidthPx(labels, FS_TICK)
        let step = labelStep(bw, maxW)
        var i = 0
        while (i < n) {
            if (i % step == 0) {
                this.doc.text(this.bandCenter(i, n), this.y0 + this.h + 22.0,
                              labels[i], "middle", FS_TICK, this.opts.theme.textColor, 0.0)
            }
            i = i + 1
        }
    }

    /** 绘制图例 (右上角); 条目多或文字长时自动折行 */
    public func drawLegend(names: Array<String>): Unit {
        this.drawLegendSmart(names, Array<Float64>())
    }

    /** 在绘图区内选一个不遮挡数据点的角落绘制图例, 四个角依次尝试 */
    public func drawLegendSmart(names: Array<String>, pts: Array<Float64>): Unit {
        if (names.size == 0) {
            return
        }
        let fs = FS_LEGEND
        let lh = 22.0
        let pad = 10.0
        let maxW = this.w * 0.6
        let lay = layoutLegend(names, maxW, fs, lh)
        let boxW = lay.boxW + pad * 2.0
        let boxH = lay.boxH
        let margin = 10.0
        let corner = chooseLegendCorner(this.x0, this.y0, this.w, this.h, boxW, boxH, pts)
        var bx = this.x0 + this.w - boxW - margin
        var by = this.y0 + margin
        if (corner == 1) {
            bx = this.x0 + margin
        } else if (corner == 2) {
            by = this.y0 + this.h - boxH - margin
        } else if (corner == 3) {
            bx = this.x0 + margin
            by = this.y0 + this.h - boxH - margin
        }
        this.drawLegendBox(names, bx, by, fs, lh, pad, maxW)
    }

    private func drawLegendBox(names: Array<String>, bx: Float64, by: Float64,
                               fs: Float64, lh: Float64, pad: Float64, maxW: Float64): Unit {
        let th = this.opts.theme
        var row = 0
        var rowW = 0.0
        var rowItems = 0
        var i = 0
        while (i < names.size) {
            let w = LEGEND_SWATCH + 6.0 + textWidthPx(names[i], fs)
            let add = if (rowItems > 0) { w + LEGEND_GAP } else { w }
            var x = pad
            if (rowItems > 0 && rowW + add > maxW) {
                row = row + 1
                rowItems = 1
                rowW = w
            } else {
                rowW = rowW + add
                rowItems = rowItems + 1
                x = pad + rowW - w
            }
            let y = by + 10.0 + Float64(row) * lh
            this.doc.rect(bx + x, y, LEGEND_SWATCH, LEGEND_SWATCH, th.seriesColor(i), "", 0.0)
            this.doc.text(bx + x + LEGEND_TEXT_GAP, y + LEGEND_SWATCH - 1.0,
                          names[i], "start", fs, th.textColor, 0.0)
            i = i + 1
        }
    }

    public func save(path: String): Unit {
        this.doc.save(path)
    }

    public func render(): String {
        return this.doc.render()
    }
}
