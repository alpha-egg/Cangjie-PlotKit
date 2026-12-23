package plotkit.core

/**
 * 文本度量与版式辅助: 在不引入任何字体文件的前提下, 估算文字宽度,
 * 用于图例折行与分类轴标签抽稀.
 *
 * 宽度以字号为单位: ASCII 半角按 0.55, 中日韩全角按 1.0 估算.
 */
public func textWidthEm(s: String): Float64 {
    var w = 0.0
    var i = 0
    let n = s.size
    while (i < n) {
        let v = Int64(s[i])
        if (v < 128) {
            w = w + 0.55
            i = i + 1
        } else if (v >= 240) {
            // 4 字节序列, 如 emoji: 按一个全角宽度计
            w = w + 1.0
            i = i + 4
        } else if (v >= 224) {
            // 3 字节序列: 中日韩文字
            w = w + 1.0
            i = i + 3
        } else if (v >= 192) {
            // 2 字节序列: 拉丁扩展等
            w = w + 0.6
            i = i + 2
        } else {
            // 孤立的续字节, 不占额外宽度
            i = i + 1
        }
    }
    return w
}

/** 估算文本像素宽度 */
public func textWidthPx(s: String, fontSize: Float64): Float64 {
    return textWidthEm(s) * fontSize
}

/** 一组标签里最宽的那个的像素宽度; 空数组返回 0 */
public func maxTextWidthPx(names: Array<String>, fontSize: Float64): Float64 {
    var m = 0.0
    for (nm in names) {
        let w = textWidthPx(nm, fontSize)
        if (w > m) {
            m = w
        }
    }
    return m
}

/**
 * 分类轴标签抽稀步长.
 *
 * bandPx 为每个分类占据的横向宽度, labelPx 为最宽标签的宽度.
 * 放得下时返回 1 (每格都画), 放不下时返回最小步长使相邻标签不重叠.
 */
public func labelStep(bandPx: Float64, labelPx: Float64): Int64 {
    if (bandPx <= 0.0) {
        return 1
    }
    let need = labelPx + 10.0
    if (need <= bandPx) {
        return 1
    }
    var step = 1
    while (bandPx * Float64(step) < need && step < 1000) {
        step = step + 1
    }
    return step
}

/** 图例排版结果: 行数、列数、外框宽高(单位与画布一致) */
public class LegendLayout {
    public let rows: Int64
    public let cols: Int64
    public let boxW: Float64
    public let boxH: Float64

    public init(rows: Int64, cols: Int64, boxW: Float64, boxH: Float64) {
        this.rows = rows
        this.cols = cols
        this.boxW = boxW
        this.boxH = boxH
    }
}

public let LEGEND_SWATCH: Float64 = 14.0
public let LEGEND_GAP: Float64 = 16.0
public let LEGEND_TEXT_GAP: Float64 = 20.0

/**
 * 图例布局: 每个条目 = 色块 14 + 文字, 条目间留 16 的间距.
 * 一行放不下就折到下一行, 保证外框宽度不超过 maxW.
 */
public func layoutLegend(names: Array<String>, maxW: Float64,
                         fontSize: Float64, lineH: Float64): LegendLayout {
    let n = names.size
    if (n == 0) {
        return LegendLayout(0, 0, 0.0, 0.0)
    }
    var rows = 1
    var cols = 1
    var curItems = 0
    var curW = 0.0
    var widest = 0.0
    for (nm in names) {
        let w = LEGEND_SWATCH + 6.0 + textWidthPx(nm, fontSize)
        var add = w
        if (curItems > 0) {
            add = w + LEGEND_GAP
        }
        if (curItems > 0 && curW + add > maxW) {
            rows = rows + 1
            curItems = 1
            curW = w
        } else {
            curItems = curItems + 1
            curW = curW + add
        }
        if (curItems > cols) {
            cols = curItems
        }
        if (curW > widest) {
            widest = curW
        }
    }
    let boxH = Float64(rows) * lineH + 14.0
    return LegendLayout(rows, cols, widest, boxH)
}

/** 全项目统一的字号层级 */
public let FS_TITLE: Float64 = 22.0
public let FS_AXIS: Float64 = 14.0
public let FS_TICK: Float64 = 12.5
public let FS_VALUE: Float64 = 11.5
public let FS_LEGEND: Float64 = 12.5

/**
 * 选图例落角: 0 右上, 1 左上, 2 右下, 3 左下.
 * pts 为绘图区内的数据点坐标 [x1,y1,...], 盒子与任一点相交即视为冲突.
 * 四个角都冲突时返回 -1, 调用方落回右上.
 */
public func chooseLegendCorner(x0: Float64, y0: Float64, w: Float64, h: Float64,
                               boxW: Float64, boxH: Float64, pts: Array<Float64>): Int64 {
    let margin = 10.0
    let lx = x0 + margin
    let rx = x0 + w - boxW - margin
    let ty = y0 + margin
    let byy = y0 + h - boxH - margin
    let cxs: Array<Float64> = [rx, lx, rx, lx]
    let cys: Array<Float64> = [ty, ty, byy, byy]
    var k = 0
    while (k < 4) {
        var free = true
        var i = 0
        while (i + 1 < pts.size) {
            let x = pts[i]
            let y = pts[i + 1]
            if (x >= cxs[k] - 4.0 && x <= cxs[k] + boxW + 4.0 &&
                y >= cys[k] - 4.0 && y <= cys[k] + boxH + 4.0) {
                free = false
                break
            }
            i = i + 2
        }
        if (free) {
            return k
        }
        k = k + 1
    }
    return -1
}
