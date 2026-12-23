package plotkit

import std.collection.*
import std.fs.*
import std.unittest.*
import std.unittest.testmacro.*
import plotkit.chart.*
import plotkit.core.*
import plotkit.data.*
import plotkit.svg.*

// ---------- 数值格式化 ----------

@Test
func testFmtNumDropsTrailingZeros(): Unit {
    @Expect(fmtNum(480.0, 2) == "480")
    @Expect(fmtNum(88.5, 2) == "88.5")
    @Expect(fmtNum(0.5, 2) == "0.5")
}

@Test
func testLabelScaleByMagnitude(): Unit {
    @Expect(label(1234.0) == "1234")
    @Expect(label(88.55) == "88.6" || label(88.55) == "88.5")
    @Expect(label(0.1234) == "0.12")
}

@Test
func testCoordRoundsToTwoDigits(): Unit {
    @Expect(coord(10.0 / 3.0) == "3.33")
}

@Test
func testJoinStrings(): Unit {
    @Expect(joinStrings(["a", "b", "c"], "-") == "a-b-c")
    @Expect(joinStrings(Array<String>(), ",") == "")
}

// ---------- 比例尺与刻度 ----------

@Test
func testLinearScaleMapsDomainToRange(): Unit {
    let s = LinearScale(0.0, 100.0, 200.0, 0.0)
    @Expect(abs(s.map(0.0) - 200.0) < 1e-9)
    @Expect(abs(s.map(100.0) - 0.0) < 1e-9)
    @Expect(abs(s.map(50.0) - 100.0) < 1e-9)
}

@Test
func testNiceTicksCoversData(): Unit {
    let t = niceTicks(0.0, 283.0, 5)
    @Expect(t.size >= 2)
    @Expect(t[0] == 0.0)
    @Expect(t[t.size - 1] >= 283.0)
    // 刻度等距
    let step = t[1] - t[0]
    var i = 1
    while (i + 1 < t.size) {
        @Expect(abs((t[i + 1] - t[i]) - step) < 1e-9)
        i = i + 1
    }
}

@Test
func testNiceTicksHandlesDegenerateRange(): Unit {
    let t = niceTicks(5.0, 5.0, 5)
    @Expect(t.size >= 2)
    @Expect(t[t.size - 1] > t[0])
}

// ---------- CSV ----------

@Test
func testParseCsvBasic(): Unit {
    let t = parseCsv("a,b\n1,2\n3,4\n")
    @Expect(t.ncols() == 2)
    @Expect(t.nrows() == 2)
    @Expect(t.strColumn("a")[1] == "3")
    @Expect(t.numColumn("b")[0] == 2.0)
}

@Test
func testParseCsvQuotedFieldWithComma(): Unit {
    let t = parseCsv("name,score\n\"Eve, Jr.\",95\n")
    @Expect(t.nrows() == 1)
    @Expect(t.strColumn("name")[0] == "Eve, Jr.")
}

@Test
func testParseCsvEscapedQuote(): Unit {
    let t = parseCsv("k\n\"say \"\"hi\"\"\"\n")
    @Expect(t.strColumn("k")[0] == "say \"hi\"")
}

@Test
func testParseCsvStripsBomAndBlankLines(): Unit {
    let t = parseCsv("\u{FEFF}x,y\n1,2\n\n\n3,4\n")
    @Expect(t.ncols() == 2)
    @Expect(t.nrows() == 2)
    @Expect(t.hasColumn("x"))
}

@Test
func testParseCsvHandlesCrlf(): Unit {
    let t = parseCsv("a,b\r\n1,2\r\n")
    @Expect(t.strColumn("b")[0] == "2")
}

// ---------- 聚合与透视 ----------

@Test
func testGroupAggKeepsFirstSeenOrder(): Unit {
    let g = groupAgg(["b", "a", "b", "a"], [1.0, 2.0, 3.0, 4.0], "mean")
    @Expect(g.len() == 2)
    @Expect(g.keys[0] == "b")
    @Expect(g.values[0] == 2.0)
    @Expect(g.keys[1] == "a")
    @Expect(g.values[1] == 3.0)
}

@Test
func testGroupAggAllAggregators(): Unit {
    let k = ["x", "x", "x"]
    let v = [1.0, 2.0, 6.0]
    @Expect(aggOf(v, "sum") == 9.0)
    @Expect(aggOf(v, "min") == 1.0)
    @Expect(aggOf(v, "max") == 6.0)
    @Expect(aggOf(v, "count") == 3.0)
    @Expect(aggOf(v, "mean") == 3.0)
    @Expect(groupAgg(k, v, "max").values[0] == 6.0)
}

@Test
func testPivotBuildsMatrixWithZerosForMissingCells(): Unit {
    let p = pivot(["m1", "m1", "m2"], ["a", "b", "a"], [1.0, 2.0, 3.0], "sum")
    @Expect(p.ncategories() == 2)
    @Expect(p.nseries() == 2)
    @Expect(p.names[0] == "a")
    @Expect(p.names[1] == "b")
    @Expect(p.row(0)[0] == 1.0)
    @Expect(p.row(0)[1] == 3.0)
    // b 在 m2 上没有数据, 补 0
    @Expect(p.row(1)[1] == 0.0)
}

// ---------- 线性拟合 ----------

@Test
func testLinearFitRecoversExactLine(): Unit {
    let fit = linearFit([1.0, 2.0, 3.0, 4.0], [3.0, 5.0, 7.0, 9.0])
    @Expect(abs(fit[0] - 2.0) < 1e-9)
    @Expect(abs(fit[1] - 1.0) < 1e-9)
    @Expect(abs(fit[2] - 1.0) < 1e-9)
}

@Test
func testLinearFitDegenerateInput(): Unit {
    let fit = linearFit([1.0], [7.0])
    @Expect(fit[0] == 0.0)
    @Expect(fit[1] == 7.0)
}

// ---------- SVG 构造 ----------

@Test
func testEscapeXmlPreservesMultibyteText(): Unit {
    @Expect(escapeXml("华东<A>&\"B\"") == "华东&lt;A&gt;&amp;&quot;B&quot;")
}

@Test
func testSvgDocRendersWellFormedDocument(): Unit {
    let d = SvgDoc(100.0, 50.0, "#ffffff")
    d.rect(0.0, 0.0, 10.0, 10.0, "#000000", "", 0.0)
    d.text(5.0, 5.0, "中文", "middle", 12.0, "#111111", 0.0)
    let s = d.render()
    @Expect(s[0..5] == "<svg ")
    @Expect(s[s.size - 6..s.size] == "</svg>")
    @Expect(s.indexOf("中文") != None)
}

// ---------- 图表端到端 ----------

@Test
func testBarChartEmitsOneRectPerBar(): Unit {
    let o = ChartOptions()
    o.showGrid = false
    o.title = ""
    let f = barChartGrouped(["a", "b"], [Series("", [1.0, 2.0])], o)
    let s = f.render()
    @Expect(s.indexOf("<polyline") == None)
    @Expect(countOf(s, "<rect") >= 3) // 背景 + 绘图区 + 2 根柱子
}

@Test
func testLineChartEmitsPolyline(): Unit {
    let o = ChartOptions()
    let f = lineChart(["a", "b", "c"], [1.0, 3.0, 2.0], o)
    @Expect(f.render().indexOf("<polyline") != None)
}

@Test
func testScatterChartNumericAxisDoesNotDrawCategoryLabels(): Unit {
    let o = ChartOptions()
    let f = scatterChart([1.0, 2.0, 3.0], [10.0, 20.0, 30.0], o)
    let s = f.render()
    // 数值轴上不应出现分类轴特有的居中标签渲染
    @Expect(s.indexOf("<circle") != None)
    @Expect(f.numericX)
}

@Test
func testScatterWithTrendAddsDashedLine(): Unit {
    let o = ChartOptions()
    o.showTrend = true
    let s = scatterChart([1.0, 2.0, 3.0, 4.0], [2.0, 4.0, 6.0, 8.0], o).render()
    @Expect(s.indexOf("stroke-dasharray") != None)
}

@Test
func testReadmeLibraryExampleWorksEndToEnd(): Unit {
    let t = readCsv("data/sales.csv")
    let g = groupAgg(t.strColumn("month"), t.numColumn("amount"), "sum")

    let opts = ChartOptions()
    opts.title = "月度销售额"
    opts.yLabel = "万元"
    opts.theme = darkTheme()
    opts.showValues = true

    let frame = barChart(g.keys, g.values, opts)
    let svg = frame.render()
    @Expect(svg.indexOf("月度销售额") != None)
    @Expect(svg.indexOf("<rect") != None)
}

// ---------- 流式聚合 ----------

@Test
func testStreamAggMatchesTablePath(): Unit {
    let t = readCsv("data/sales.csv")
    let xv = t.strColumn("month")
    let yv = t.numColumn("amount")
    let modes = ["sum", "mean", "count", "min", "max"]
    for (how in modes) {
        let a = groupAgg(xv, yv, how)
        let b = streamAgg("data/sales.csv", "month", "amount", how)
        @Expect(a.len() == b.len())
        var i = 0
        while (i < a.len()) {
            @Expect(a.keys[i] == b.keys[i])
            @Expect(abs(a.values[i] - b.values[i]) < 1e-9)
            i = i + 1
        }
    }
}

@Test
func testStreamAggReportsRowsAndBytes(): Unit {
    let p = writeTempCsv("stream_rows.csv", "k,v\na,1\nb,2\n\nc,3\n")
    let st = streamAggStat(p, "k", "v", "count")
    // 空行不计入
    @Expect(st.rows == 3)
    @Expect(st.bytes == 17)
    @Expect(st.grouped.len() == 3)
    removeQuietly(p)
}

@Test
func testStreamAggFollowsRfc4180Quoting(): Unit {
    // 引号内的逗号与换行都不能当作分隔符, 也要能处理 BOM 与 CRLF
    let text = "\u{FEFF}k,v,n\r\na,1,x\r\n\"b,1\",2,y\r\n\"multi\nline\",3,z\r\n"
    let p = writeTempCsv("stream_quotes.csv", text)
    let g = streamAgg(p, "k", "v", "sum")
    @Expect(g.len() == 3)
    @Expect(g.keys[0] == "a")
    @Expect(g.keys[1] == "b,1")
    @Expect(g.keys[2] == "multi\nline")
    @Expect(abs(g.values[0] - 1.0) < 1e-9)
    @Expect(abs(g.values[1] - 2.0) < 1e-9)
    @Expect(abs(g.values[2] - 3.0) < 1e-9)
    removeQuietly(p)
}

@Test
func testStreamAggRejectsUnknownColumn(): Unit {
    let p = writeTempCsv("stream_badcol.csv", "k,v\na,1\n")
    var threw = false
    try {
        streamAgg(p, "nope", "v", "sum")
    } catch (e: Exception) {
        threw = true
    }
    @Expect(threw)
    removeQuietly(p)
}

@Test
func testStreamAggSpansChunkBoundary(): Unit {
    // 64 KB 一块, 把块边界正好落在引号字段内部, 检验跨块状态是否保持
    let p = tempPath("stream_big.csv")
    removeQuietly(p)
    let f = File.create(p)
    f.write("k,v\n".toArray())            //  4
    f.write("\"".toArray())               //  5, 引号字段从 k 列开始
    let blk = Array<UInt8>(1024, repeat: b'x')
    var i = 0
    while (i < 60) {                      // 61440, 共 61445
        f.write(blk)
        i = i + 1
    }
    f.write(Array<UInt8>(4096, repeat: b'y'))   // 65541, 块边界 65536 落在引号内
    f.write("\",7\n".toArray())
    f.close()

    let st = streamAggStat(p, "k", "v", "sum")
    @Expect(st.rows == 1)
    @Expect(st.grouped.len() == 1)
    @Expect(st.grouped.keys[0].size == 65536)
    @Expect(abs(st.grouped.values[0] - 7.0) < 1e-9)
    removeQuietly(p)
}

@Test
func testStreamAggPreservesEscapedQuoteAcrossChunks(): Unit {
    // 表头和左引号占 5 字节，转义双引号分别在第一块末尾和第二块开头。
    let prefix = String.fromUtf8(Array<UInt8>(64 * 1024 - 6, repeat: b'x'))
    let text = "k,v\n\"${prefix}\"\"z\",7\n${prefix}z,3\n"
    let p = writeTempCsv("stream_split_quote.csv", text)
    let g = streamAgg(p, "k", "v", "sum")

    @Expect(g.len() == 2)
    @Expect(g.keys[0] == "${prefix}\"z")
    @Expect(g.values[0] == 7.0)
    @Expect(g.keys[1] == "${prefix}z")
    @Expect(g.values[1] == 3.0)
    removeQuietly(p)
}

@Test
func testStreamAggUsesSameColumnAsKeyAndValue(): Unit {
    let inputs = ["amount,note\n1,a\n2,b\n2,c\n", "amount\n1\n2\n2"]
    for (text in inputs) {
        let p = writeTempCsv("stream_same_column.csv", text)
        let g = streamAgg(p, "amount", "amount", "sum")

        @Expect(g.len() == 2)
        @Expect(g.keys[0] == "1")
        @Expect(g.values[0] == 1.0)
        @Expect(g.keys[1] == "2")
        @Expect(g.values[1] == 4.0)
        removeQuietly(p)
    }
}

@Test
func testStreamAggSkipsBlankLinesBeforeHeader(): Unit {
    let p = writeTempCsv("stream_blank_header.csv", "\n\r\nk,v\r\na,1\r\nb,2")
    let g = streamAgg(p, "k", "v", "sum")

    @Expect(g.len() == 2)
    @Expect(g.keys[0] == "a")
    @Expect(g.values[0] == 1.0)
    @Expect(g.keys[1] == "b")
    @Expect(g.values[1] == 2.0)
    removeQuietly(p)
}

// ---------- 文本度量与图例布局 ----------

@Test
func testTextWidthEmAscii(): Unit {
    @Expect(abs(textWidthEm("abc") - 1.65) < 1e-9)
}

@Test
func testTextWidthEmCjk(): Unit {
    @Expect(abs(textWidthEm("中文") - 2.0) < 1e-9)
}

@Test
func testTextWidthEmMixed(): Unit {
    @Expect(abs(textWidthEm("A中") - 1.55) < 1e-9)
}

@Test
func testTextWidthEmEmpty(): Unit {
    @Expect(textWidthEm("") == 0.0)
}

@Test
func testTextWidthPxScalesWithFontSize(): Unit {
    @Expect(abs(textWidthPx("ab", 10.0) - 11.0) < 1e-9)
    @Expect(abs(textWidthPx("ab", 20.0) - 22.0) < 1e-9)
}

@Test
func testMaxTextWidthPxPicksWidest(): Unit {
    @Expect(abs(maxTextWidthPx(["a", "中文"], 10.0) - 20.0) < 1e-9)
}

@Test
func testMaxTextWidthPxEmpty(): Unit {
    @Expect(maxTextWidthPx(Array<String>(), 13.0) == 0.0)
}

@Test
func testLabelStepKeepsAllWhenWide(): Unit {
    @Expect(labelStep(80.0, 20.0) == 1)
    @Expect(labelStep(40.0, 30.0) == 1)
}

@Test
func testLabelStepThinsWhenNarrow(): Unit {
    let st = labelStep(20.0, 60.0)
    @Expect(st == 4)
    @Expect(20.0 * Float64(st) >= 70.0)
}

@Test
func testLabelStepHandlesZeroBand(): Unit {
    @Expect(labelStep(0.0, 50.0) == 1)
}

@Test
func testLayoutLegendEmpty(): Unit {
    let l = layoutLegend(Array<String>(), 300.0, 13.0, 22.0)
    @Expect(l.rows == 0 && l.cols == 0)
    @Expect(l.boxW == 0.0 && l.boxH == 0.0)
}

@Test
func testLayoutLegendSingleItem(): Unit {
    let l = layoutLegend(["a"], 300.0, 13.0, 22.0)
    @Expect(l.rows == 1 && l.cols == 1)
    @Expect(abs(l.boxW - (14.0 + 6.0 + 0.55 * 13.0)) < 1e-9)
    @Expect(abs(l.boxH - 36.0) < 1e-9)
}

@Test
func testLayoutLegendFitsOneRow(): Unit {
    let l = layoutLegend(["a", "b"], 400.0, 13.0, 22.0)
    @Expect(l.rows == 1 && l.cols == 2)
}

@Test
func testLayoutLegendWrapsLongNames(): Unit {
    let names = ["第一组", "第二组", "第三组", "第四组", "第五组"]
    let l = layoutLegend(names, 200.0, 13.0, 22.0)
    @Expect(l.rows == 3)
    @Expect(l.cols == 2)
}

@Test
func testLayoutLegendRespectsMaxWidth(): Unit {
    let names = ["第一组", "第二组", "第三组", "第四组", "第五组"]
    let l = layoutLegend(names, 200.0, 13.0, 22.0)
    @Expect(l.boxW <= 200.0)
    @Expect(l.boxW > 0.0)
}

// ---------- 其它辅助函数 ----------

@Test
func testExtentReturnsMinMax(): Unit {
    let e = extent([3.0, 1.0, 2.0])
    @Expect(e.size == 2)
    @Expect(e[0] == 1.0 && e[1] == 3.0)
}

@Test
func testExtentEmptyFallback(): Unit {
    let e = extent(Array<Float64>())
    @Expect(e[0] == 0.0 && e[1] == 1.0)
}

@Test
func testSeriesColorWrapsAround(): Unit {
    let t = lightTheme()
    @Expect(t.seriesColor(t.paletteSize()) == t.seriesColor(0))
    @Expect(t.seriesColor(1) != t.seriesColor(0))
}

@Test
func testSeriesColorNegativeIndexWraps(): Unit {
    let t = lightTheme()
    @Expect(t.seriesColor(-1) == t.seriesColor(t.paletteSize() - 1))
}

@Test
func testThemePaletteSizes(): Unit {
    @Expect(lightTheme().paletteSize() == 10)
    @Expect(darkTheme().paletteSize() == 10)
}

@Test
func testDarkThemeAdjustedForContrast(): Unit {
    let d = darkTheme()
    @Expect(d.background == "#1e1e1e")
    @Expect(d.textColor == "#d4d4d4")
    @Expect(d.axisColor == "#8a8a8a")
}

@Test
func testEscapeXmlSpecialChars(): Unit {
    @Expect(escapeXml("a&b") == "a&amp;b")
    @Expect(escapeXml("<x>") == "&lt;x&gt;")
    @Expect(escapeXml("\"q\"") == "&quot;q&quot;")
    @Expect(escapeXml("it's") == "it&apos;s")
}

@Test
func testIsKnownAggRecognizesFive(): Unit {
    @Expect(isKnownAgg("mean"))
    @Expect(isKnownAgg("sum"))
    @Expect(isKnownAgg("count"))
    @Expect(isKnownAgg("min"))
    @Expect(isKnownAgg("max"))
    @Expect(!isKnownAgg("median"))
}

@Test
func testAggOfUnknownFallsBackToMean(): Unit {
    let v = [1.0, 2.0, 3.0]
    @Expect(abs(aggOf(v, "median") - 2.0) < 1e-9)
    @Expect(abs(aggOf(v, "max") - 3.0) < 1e-9)
    @Expect(abs(aggOf(v, "count") - 3.0) < 1e-9)
}

@Test
func testLinearScaleDegenerateDomain(): Unit {
    let s = LinearScale(5.0, 5.0, 0.0, 100.0)
    @Expect(s.map(5.0) == 0.0)
}

@Test
func testBarChartThinsCrowdedCategoryLabels(): Unit {
    let labels = ArrayList<String> ()
    let values = ArrayList<Float64>()
    var i = 0
    while (i < 30) {
        labels.add("k${i}")
        values.add(Float64(i))
        i = i + 1
    }
    let o = ChartOptions()
    let s = barChart(labels.toArray(), values.toArray(), o).render()
    // 30 个分类放不下全部标签, 应抽稀: 第 1 个不画, 第 2 个保留
    @Expect(s.indexOf(">k1<") == None)
    @Expect(s.indexOf(">k2<") != None)
    @Expect(countOf(s, ">k") < 30)
}

// ---------- 美化: 图例落角、配色与字号层级 ----------

@Test
func testChooseLegendCornerDefaultsToRightTop(): Unit {
    @Expect(chooseLegendCorner(0.0, 0.0, 400.0, 300.0, 80.0, 40.0, Array<Float64>()) == 0)
}

@Test
func testChooseLegendCornerMovesLeftWhenRightBlocked(): Unit {
    @Expect(chooseLegendCorner(0.0, 0.0, 400.0, 300.0, 80.0, 40.0, [380.0, 30.0]) == 1)
}

@Test
func testChooseLegendCornerFallsBackToBottom(): Unit {
    // 上排两个角都被挡, 落到右下
    @Expect(chooseLegendCorner(0.0, 0.0, 400.0, 300.0, 80.0, 40.0, [380.0, 30.0, 30.0, 30.0]) == 2)
}

@Test
func testChooseLegendCornerReturnsMinusOneWhenAllBlocked(): Unit {
    let pts = [380.0, 30.0, 30.0, 30.0, 380.0, 280.0, 30.0, 280.0]
    @Expect(chooseLegendCorner(0.0, 0.0, 400.0, 300.0, 80.0, 40.0, pts) == -1)
}

@Test
func testPaletteRecalibratedForBothThemes(): Unit {
    let l = lightTheme()
    @Expect(l.paletteSize() == 10)
    @Expect(l.seriesColor(0) == "#4c72b0")
    @Expect(darkTheme().seriesColor(0) == "#82b4e6")
}

@Test
func testFontHierarchyIsOrdered(): Unit {
    @Expect(FS_TITLE > FS_AXIS)
    @Expect(FS_AXIS > FS_TICK)
    @Expect(FS_TICK > FS_VALUE)
    @Expect(FS_LEGEND == FS_TICK)
}

@Test
func testLineChartDropsDotsWhenTooManyPoints(): Unit {
    let labels = ArrayList<String>()
    let vals = ArrayList<Float64>()
    var i = 0
    while (i < 60) {
        labels.add("m${i}")
        vals.add(Float64(i % 7))
        i = i + 1
    }
    let s = lineChart(labels.toArray(), vals.toArray(), ChartOptions()).render()
    @Expect(countOf(s, "<circle") == 0)
}

@Test
func testLineChartKeepsDotsWhenFewPoints(): Unit {
    let labels = ["a", "b", "c", "d", "e"]
    let vals = [1.0, 3.0, 2.0, 5.0, 4.0]
    let s = lineChart(labels, vals, ChartOptions()).render()
    @Expect(countOf(s, "<circle") == 5)
}

// ---------- 工具 ----------

func tempPath(name: String): String {
    try {
        Directory.create("tmp", recursive: true)
    } catch (e: Exception) {
        // 目录已存在
    }
    return "tmp/${name}"
}

func writeTempCsv(name: String, text: String): String {
    let p = tempPath(name)
    removeQuietly(p)
    let f = File.create(p)
    f.write(text.toArray())
    f.close()
    return p
}

func removeQuietly(path: String): Unit {
    try {
        remove(path)
    } catch (e: Exception) {
        // 文件不存在时忽略
    }
}

func countOf(s: String, sub: String): Int64 {
    var n = 0
    var from = 0
    while (from < s.size) {
        match (s.indexOf(sub, from)) {
            case Some(p) =>
                n = n + 1
                from = p + sub.size
            case None => break
        }
    }
    return n
}

func abs(x: Float64): Float64 {
    if (x < 0.0) {
        return -x
    }
    return x
}
