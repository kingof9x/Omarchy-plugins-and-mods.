import QtQuick

// 2026-12-11, Claude Code session, asked by kingof9x: a Philips PM5544-style
// test card as a second test pattern, rebuilt from the reference image
// (pierrehenrypauly.com, "9. PHILIPS.png", 3840x2160) so it scales to any mode.
// Why: kingof9x is a VJ and checks projector and screen outputs with it.
//
// Everything is measured in grid cells (u). The picture is 13.5 cells high:
// 13 rows of grid plus a quarter cell of border at the top and bottom. The
// width takes the largest odd number of columns that fits, so the centre
// stays in the middle of a cell, as on the original. The big circle has a
// radius of 6 cells. The black box at the top shows the display's active mode.
//
// It draws at the display's own pixel size (pixelWidth x pixelHeight), then
// scales down to the window's logical size, so the finest grating is one real
// pixel wide on any scale setting.
Item {
  id: card

  property int pixelWidth: 1920
  property int pixelHeight: 1080
  property string label: ""

  onLabelChanged: canvas.requestPaint()
  onPixelWidthChanged: canvas.requestPaint()
  onPixelHeightChanged: canvas.requestPaint()

  Canvas {
    id: canvas
    width: Math.max(1, card.pixelWidth)
    height: Math.max(1, card.pixelHeight)
    transformOrigin: Item.TopLeft
    scale: card.width > 0 ? card.width / width : 1
    renderStrategy: Canvas.Cooperative

    onPaint: {
      var ctx = getContext("2d")
      var W = width, H = height
      ctx.reset()

      // Cell size: 13.5 cells high, but at least 15 cells across on a
      // portrait or narrow display.
      var u = Math.min(H / 13.5, W / 15)
      var rows = Math.max(1, 2 * Math.floor((H / u - 0.4 - 1) / 2) + 1)
      var cols = Math.max(1, 2 * Math.floor((W / u - 0.9 - 1) / 2) + 1)
      var cx = W / 2, cy = H / 2
      var gx0 = cx - cols * u / 2, gy0 = cy - rows * u / 2
      var lw = Math.max(1, Math.round(u / 45))

      function X(v) { return Math.round(cx + v * u) }
      function Y(v) { return Math.round(cy + v * u) }
      // A rectangle in cell units, snapped to whole pixels.
      function box(x1, y1, x2, y2, color) {
        ctx.fillStyle = color
        var a = X(x1), b = Y(y1)
        ctx.fillRect(a, b, X(x2) - a, Y(y2) - b)
      }
      function px(x, y, w, h, color) {
        ctx.fillStyle = color
        ctx.fillRect(Math.round(x), Math.round(y), Math.round(w), Math.round(h))
      }

      // Border: white, with black blocks on every other cell, black corners
      // and a thin black line round the grid.
      px(0, 0, W, H, "#ffffff")
      for (var c = 1; c < cols; c += 2) {
        var bx = gx0 + c * u
        px(bx, 0, u, gy0, "#000000")
        px(bx, gy0 + rows * u, u, H - gy0 - rows * u, "#000000")
      }
      for (var r = 1; r < rows; r += 2) {
        var by = gy0 + r * u
        px(0, by, gx0, u, "#000000")
        px(gx0 + cols * u, by, W - gx0 - cols * u, u, "#000000")
      }
      px(0, 0, gx0, gy0, "#000000")
      px(gx0 + cols * u, 0, W, gy0, "#000000")
      px(0, gy0 + rows * u, gx0, H, "#000000")
      px(gx0 + cols * u, gy0 + rows * u, W, H, "#000000")
      px(gx0 - lw, gy0 - lw, cols * u + 2 * lw, rows * u + 2 * lw, "#000000")

      // Grey field with the white grid.
      px(gx0, gy0, cols * u, rows * u, "#808080")
      for (c = 1; c < cols; c++) px(gx0 + c * u - lw / 2, gy0, lw, rows * u, "#ffffff")
      for (r = 1; r < rows; r++) px(gx0, gy0 + r * u - lw / 2, cols * u, lw, "#ffffff")

      var half = cols / 2   // cells from the centre to the grid's side edge

      // Colour columns beside the circle (only where there is room for them).
      if (half >= 10) {
        box(-7.5, -5.5, -6.5, 0, "#00c896")
        box(-7.5, 0, -6.5, 5.5, "#c83264")
        box(-6.5, -5.5, -5.5, -3.5, "#6699ff")
        box(-6.5, 3.5, -5.5, 5.5, "#c86400")
        box(5.5, -5.5, 6.5, -3.5, "#6699ff")
        box(6.5, -5.5, 7.5, 0, "#649632")
        box(6.5, 0, 7.5, 5.5, "#6464ff")
        box(5.5, 3.5, 6.5, 5.5, "#c86400")
      }

      // Corner circles: white, a black square, a white cross.
      if (half >= 9.5) {
        var ox = half - 2
        var corners = [[-ox, -4.5], [ox, -4.5], [-ox, 4.5], [ox, 4.5]]
        for (var k = 0; k < corners.length; k++) {
          var ccx = cx + corners[k][0] * u, ccy = cy + corners[k][1] * u
          ctx.fillStyle = "#ffffff"
          ctx.beginPath(); ctx.arc(ccx, ccy, 1.5 * u, 0, 2 * Math.PI); ctx.fill()
          px(ccx - u, ccy - u, 2 * u, 2 * u, "#000000")
          px(ccx - lw / 2, ccy - u, lw, 2 * u, "#ffffff")
          px(ccx - u, ccy - lw / 2, 2 * u, lw, "#ffffff")
        }
      }

      // The big circle: everything below is clipped to it.
      ctx.save()
      ctx.beginPath(); ctx.arc(cx, cy, 6 * u, 0, 2 * Math.PI); ctx.closePath(); ctx.clip()

      box(-7, -7, 7, -4.5, "#ffffff")
      box(-2, -5.5, 2, -4.5, "#000000")                  // the label box

      box(-7, -4.5, 7, -3.5, "#000000")
      box(-3, -4.5, 3, -3.5, "#ffffff")

      // Light grey and black castellations.
      box(-7, -3.5, 7, -2.5, "#000000")
      for (var g = -6; g <= 5; g++) box(-0.625 + g * 1.375, -3.5, g * 1.375, -2.5, "#c0c0c0")

      // 100% colour bars.
      var bars = ["#ffff00", "#00ffff", "#00ff00", "#ff00ff", "#ff0000", "#0000ff"]
      for (var i = 0; i < 6; i++) box(-6 + 2 * i, -2.5, -4 + 2 * i, -0.5, bars[i])

      // Black band through the centre, with the grid lines over it.
      box(-7, -0.5, 7, 2.5, "#000000")
      for (var vx = -6.5; vx <= 6.5; vx += 1) px(X(vx) - lw / 2, Y(-0.5), lw, u, "#ffffff")
      px(X(-7), cy - lw / 2, 14 * u, lw, "#ffffff")

      // Frequency gratings: five bursts across 9 cells, the finest one a
      // single display pixel wide, the others at 1/6, 3/8, 7/12, 4/5 of it.
      var fracs = [0.17, 0.375, 0.58, 0.79, 1.0]
      var gx1 = X(-4.5), gx2 = X(4.5), gtop = Y(0.5), gh = Y(2.5) - gtop
      var burst = (gx2 - gx1) / 5
      ctx.fillStyle = "#ffffff"
      for (var b2 = 0; b2 < 5; b2++) {
        var period = Math.max(2, Math.round(2 / fracs[b2]))
        var start = Math.round(gx1 + b2 * burst), end = Math.round(gx1 + (b2 + 1) * burst)
        for (var sx = start; sx < end; sx += period)
          ctx.fillRect(sx, gtop, Math.min(Math.floor(period / 2), end - sx), gh)
      }

      // The centre block and its cross.
      box(-0.5, -1.5, 0.5, 1.5, "#000000")
      px(cx - lw / 2, Y(-1.5), lw, 3 * u, "#ffffff")
      px(X(-0.5), cy - lw / 2, u, lw, "#ffffff")

      // Grey steps, black to white.
      var steps = ["#000000", "#333333", "#666666", "#999999", "#cccccc", "#ffffff"]
      for (i = 0; i < 6; i++) box(-6 + 2 * i, 2.5, -4 + 2 * i, 3.5, steps[i])
      box(-7, 2.5, -6, 3.5, "#000000")
      box(6, 2.5, 7, 3.5, "#ffffff")

      box(-7, 3.5, 7, 4.5, "#ffffff")
      box(-3, 3.5, 3, 4.5, "#000000")

      box(-7, 4.5, 7, 7, "#ffff00")
      box(-0.5, 4.5, 0.5, 7, "#e00000")
      ctx.restore()

      // The active mode, in the black box at the top.
      if (card.label !== "") {
        var size = Math.round(u * 0.55)
        ctx.font = "bold " + size + "px sans-serif"
        while (size > 6 && ctx.measureText(card.label).width > 3.7 * u) {
          size -= 1
          ctx.font = "bold " + size + "px sans-serif"
        }
        ctx.fillStyle = "#ffffff"
        ctx.textAlign = "center"
        ctx.textBaseline = "middle"
        ctx.fillText(card.label, cx, cy - 5 * u)
      }
    }
  }
}
