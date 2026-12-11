// src/inle/wasm/gl.mjs -- gles 3 for a process, over webgl 2: the imports a module built with
// mooncc's -Wl,--allow-undefined names, answered in its own worker (proc.mjs) on a context of an
// OffscreenCanvas it makes itself. lore's glhelp is the one that asks (src/apps/lore/glhelp.c):
// it draws into framebuffers of its own and reads them back, so nothing here is ever shown.
//
// a call comes as uni's: eight integer words (BigInt) and eight floats, the C arguments in order
// within each, a float as its bits; the answer goes back as uni's four. gl's names are numbers, webgl's are objects:
// each kind keeps a table from the one to the other. where gles answers a query at once that
// webgl answers only after the task ends (a query object's result), the answer is the safe one.
//
//   webgl_open ()                   1 with a context, 0 where there is no webgl 2 (node)
//   webgl_glNAME (..)               the gles call of that name
//   webgl_glTexImage2Dv (args)      glTexImage2D and glBlitFramebuffer, whose integer arguments
//   webgl_glBlitFramebufferv (args) are past uni's eight: their words in memory, 8 bytes each
//   webgl_glGetStringb (e, b, cap)  glGetString's string laid at b, NUL-ended, at most cap bytes

export function glImports(memory) {
  let gl = null;
  const dec = new TextDecoder(), enc = new TextEncoder();
  const buf = () => memory().buffer;
  const u8 = () => new Uint8Array(buf());
  const i32 = (v) => Number(BigInt.asIntN(32, v)), u32 = (v) => Number(BigInt.asUintN(32, v)), ptr = (v) => Number(v);
  // a C float rides its float slot as x64's does: its own 32 bits, the low half of the double
  const fx = new DataView(new ArrayBuffer(8)), f32 = (x) => (fx.setFloat64(0, x, true), fx.getFloat32(0, true));
  const cstr = (p) => { const m = u8(), e = m.indexOf(0, p); return dec.decode(m.subarray(p, e < 0 ? m.length : e)); };
  const put32 = (p, v) => new DataView(buf()).setInt32(p, v | 0, true);
  const words = (p, n) => { const d = new DataView(buf()), a = []; for (let k = 0; k < n; k++) a.push(Number(d.getBigInt64(p + 8 * k, true))); return a; };
  const floats = (p, n) => new Float32Array(buf().slice(p, p + 4 * n));
  const ints = (p, n) => new Int32Array(buf().slice(p, p + 4 * n));

  // gl's numbers for webgl's objects, 0 none
  const table = () => { const m = new Map(); let next = 1; return { m, add: (o) => (m.set(next, o), next++), get: (k) => m.get(k) ?? null, drop: (k) => m.delete(k) }; };
  const fbs = table(), rbs = table(), bufs = table(), vaos = table(), texs = table(), qs = table(), shs = table(), progs = table(), locs = table();
  const gen = (t, make) => (I) => { const n = i32(I[0]), p = ptr(I[1]); for (let k = 0; k < n; k++) put32(p + 4 * k, t.add(make())); };
  const del = (t, kill) => (I) => { const n = i32(I[0]), p = ptr(I[1]), d = new DataView(buf());
    for (let k = 0; k < n; k++) { const id = d.getUint32(p + 4 * k, true), o = t.get(id); if (o) kill(o), t.drop(id); } };

  // a pixel array's view: its type's own, as webgl asks, over as many as w by h of the format take
  const chans = { 0x1908: 4, 0x1907: 3, 0x1903: 1, 0x8227: 2, 0x1902: 1 };   // RGBA RGB RED RG DEPTH_COMPONENT
  const pixels = (p, w, h, fmt, ty) => {
    if (!p) return null;
    const n = w * h * (chans[fmt] ?? 4);
    return ty === 0x1406 ? new Float32Array(buf(), p, n) : ty === 0x1405 ? new Uint32Array(buf(), p, n) : new Uint8Array(buf(), p, n); };

  // ..webgl's names for these, said as gles names them: glass in one draw by two colours where the gpu has them
  const want = ['EXT_color_buffer_float', 'EXT_float_blend', 'OES_texture_float_linear', 'WEBGL_blend_func_extended'];
  const said = { WEBGL_blend_func_extended: 'EXT_blend_func_extended' };
  let exts = '';

  const F = {
    open: () => {
      if (gl) return 1;
      try { gl = typeof OffscreenCanvas === 'function'
              ? new OffscreenCanvas(1, 1).getContext('webgl2', { antialias: false, depth: false, stencil: false, alpha: true, premultipliedAlpha: false })
              : null; }
      catch { gl = null; }
      if (!gl) return 0;
      exts = want.filter((e) => gl.getExtension(e)).map((e) => 'GL_' + (said[e] ?? e)).join(' ');
      return 1; },
    glGetStringb: (I) => {
      const e = u32(I[0]), b = ptr(I[1]), cap = i32(I[2]);
      const s = e === 0x1F03 ? exts : e === 0x1F01 ? 'webgl 2: ' + (gl.getParameter(gl.getExtension('WEBGL_debug_renderer_info') ? 0x9246 : gl.RENDERER) ?? '') : String(gl.getParameter(e) ?? '');
      const x = enc.encode(s).subarray(0, Math.max(0, cap - 1));
      u8().set(x, b), u8()[b + x.length] = 0;
      return b; },
    glGenFramebuffers: gen(fbs, () => gl.createFramebuffer()),
    glBindFramebuffer: (I) => gl.bindFramebuffer(u32(I[0]), fbs.get(u32(I[1]))),
    glDeleteFramebuffers: del(fbs, (o) => gl.deleteFramebuffer(o)),
    glGenRenderbuffers: gen(rbs, () => gl.createRenderbuffer()),
    glBindRenderbuffer: (I) => gl.bindRenderbuffer(u32(I[0]), rbs.get(u32(I[1]))),
    glDeleteRenderbuffers: del(rbs, (o) => gl.deleteRenderbuffer(o)),
    glRenderbufferStorage: (I) => gl.renderbufferStorage(u32(I[0]), u32(I[1]), i32(I[2]), i32(I[3])),
    glFramebufferRenderbuffer: (I) => gl.framebufferRenderbuffer(u32(I[0]), u32(I[1]), u32(I[2]), rbs.get(u32(I[3]))),
    glCheckFramebufferStatus: (I) => gl.checkFramebufferStatus(u32(I[0])),
    glCreateShader: (I) => shs.add(gl.createShader(u32(I[0]))),
    glShaderSource: (I) => {
      const n = i32(I[1]), ss = words(ptr(I[2]), n), lp = ptr(I[3]), ls = lp ? ints(lp, n) : null;
      gl.shaderSource(shs.get(u32(I[0])), ss.map((p, k) => ls && ls[k] >= 0 ? dec.decode(u8().subarray(p, p + ls[k])) : cstr(p)).join('')); },
    glCompileShader: (I) => gl.compileShader(shs.get(u32(I[0]))),
    glGetShaderiv: (I) => {
      const s = shs.get(u32(I[0])), e = u32(I[1]);
      put32(ptr(I[2]), e === 0x8B84 ? (gl.getShaderInfoLog(s) ?? '').length + 1 : +!!gl.getShaderParameter(s, e)); },
    glGetShaderInfoLog: (I) => {
      const cap = i32(I[1]), lp = ptr(I[2]), b = ptr(I[3]), x = enc.encode(gl.getShaderInfoLog(shs.get(u32(I[0]))) ?? '').subarray(0, Math.max(0, cap - 1));
      u8().set(x, b), u8()[b + x.length] = 0;
      if (lp) put32(lp, x.length); },
    glCreateProgram: () => progs.add(gl.createProgram()),
    glAttachShader: (I) => gl.attachShader(progs.get(u32(I[0])), shs.get(u32(I[1]))),
    glLinkProgram: (I) => gl.linkProgram(progs.get(u32(I[0]))),
    glGetProgramiv: (I) => {
      const p = progs.get(u32(I[0])), e = u32(I[1]);
      put32(ptr(I[2]), e === 0x8B84 ? (gl.getProgramInfoLog(p) ?? '').length + 1 : +!!gl.getProgramParameter(p, e)); },
    glUseProgram: (I) => gl.useProgram(progs.get(u32(I[0]))),
    glGenBuffers: gen(bufs, () => gl.createBuffer()),
    glBindBuffer: (I) => gl.bindBuffer(u32(I[0]), bufs.get(u32(I[1]))),
    glDeleteBuffers: del(bufs, (o) => gl.deleteBuffer(o)),
    glBufferData: (I) => {
      const t = u32(I[0]), n = ptr(I[1]), p = ptr(I[2]), use = u32(I[3]);
      p ? gl.bufferData(t, new Uint8Array(buf(), p, n), use) : gl.bufferData(t, n, use); },
    glBufferSubData: (I) => gl.bufferSubData(u32(I[0]), ptr(I[1]), new Uint8Array(buf(), ptr(I[3]), ptr(I[2]))),
    glGenVertexArrays: gen(vaos, () => gl.createVertexArray()),
    glBindVertexArray: (I) => gl.bindVertexArray(vaos.get(u32(I[0]))),
    glDeleteVertexArrays: del(vaos, (o) => gl.deleteVertexArray(o)),
    glVertexAttribPointer: (I) => gl.vertexAttribPointer(u32(I[0]), i32(I[1]), u32(I[2]), !!u32(I[3]), i32(I[4]), ptr(I[5])),
    glEnableVertexAttribArray: (I) => gl.enableVertexAttribArray(u32(I[0])),
    glDisableVertexAttribArray: (I) => gl.disableVertexAttribArray(u32(I[0])),
    glGenTextures: gen(texs, () => gl.createTexture()),
    glBindTexture: (I) => gl.bindTexture(u32(I[0]), texs.get(u32(I[1]))),
    glDeleteTextures: del(texs, (o) => gl.deleteTexture(o)),
    glActiveTexture: (I) => gl.activeTexture(u32(I[0])),
    glTexImage2Dv: (I) => {
      const [t, lv, ifm, w, h, b, fmt, ty, p] = words(ptr(I[0]), 9);
      gl.texImage2D(t, lv, ifm, w, h, b, fmt, ty, pixels(p, w, h, fmt, ty)); },
    glTexParameteri: (I) => gl.texParameteri(u32(I[0]), u32(I[1]), i32(I[2])),
    glGetUniformLocation: (I) => { const l = gl.getUniformLocation(progs.get(u32(I[0])), cstr(ptr(I[1]))); return l ? locs.add(l) : -1; },
    glUniform1f: (I, X) => gl.uniform1f(locs.get(i32(I[0])), f32(X[0])),
    glUniform1i: (I) => gl.uniform1i(locs.get(i32(I[0])), i32(I[1])),
    glUniform1fv: (I) => gl.uniform1fv(locs.get(i32(I[0])), floats(ptr(I[2]), i32(I[1]))),
    glUniform4fv: (I) => gl.uniform4fv(locs.get(i32(I[0])), floats(ptr(I[2]), 4 * i32(I[1]))),
    glUniform1iv: (I) => gl.uniform1iv(locs.get(i32(I[0])), ints(ptr(I[2]), i32(I[1]))),
    glUniform2f: (I, X) => gl.uniform2f(locs.get(i32(I[0])), f32(X[0]), f32(X[1])),
    glUniform3f: (I, X) => gl.uniform3f(locs.get(i32(I[0])), f32(X[0]), f32(X[1]), f32(X[2])),
    glUniform4f: (I, X) => gl.uniform4f(locs.get(i32(I[0])), f32(X[0]), f32(X[1]), f32(X[2]), f32(X[3])),
    glUniform2i: (I) => gl.uniform2i(locs.get(i32(I[0])), i32(I[1]), i32(I[2])),
    glUniformMatrix4fv: (I) => gl.uniformMatrix4fv(locs.get(i32(I[0])), !!u32(I[2]), floats(ptr(I[3]), 16 * i32(I[1]))),
    glScissor: (I) => gl.scissor(i32(I[0]), i32(I[1]), i32(I[2]), i32(I[3])),
    glPixelStorei: (I) => gl.pixelStorei(u32(I[0]), i32(I[1])),
    glEnable: (I) => gl.enable(u32(I[0])),
    glDisable: (I) => gl.disable(u32(I[0])),
    glDepthFunc: (I) => gl.depthFunc(u32(I[0])),
    glCullFace: (I) => gl.cullFace(u32(I[0])),
    glFrontFace: (I) => gl.frontFace(u32(I[0])),
    glDrawArrays: (I) => gl.drawArrays(u32(I[0]), i32(I[1]), i32(I[2])),
    glBlendFuncSeparate: (I) => gl.blendFuncSeparate(u32(I[0]), u32(I[1]), u32(I[2]), u32(I[3])),
    glDepthMask: (I) => gl.depthMask(!!u32(I[0])),
    glFramebufferTexture2D: (I) => gl.framebufferTexture2D(u32(I[0]), u32(I[1]), u32(I[2]), texs.get(u32(I[3])), i32(I[4])),
    glCopyTexSubImage2D: (I) => gl.copyTexSubImage2D(u32(I[0]), i32(I[1]), i32(I[2]), i32(I[3]), i32(I[4]), i32(I[5]), i32(I[6]), i32(I[7])),
    glBlitFramebufferv: (I) => { const a = words(ptr(I[0]), 10); gl.blitFramebuffer(...a); },
    glClearBufferfv: (I) => { const b = u32(I[0]); gl.clearBufferfv(b, i32(I[1]), floats(ptr(I[2]), b === 0x1801 ? 1 : 4)); },   // DEPTH one, COLOR four
    glBlendEquationSeparate: (I) => gl.blendEquationSeparate(u32(I[0]), u32(I[1])),
    glColorMask: (I) => gl.colorMask(!!u32(I[0]), !!u32(I[1]), !!u32(I[2]), !!u32(I[3])),
    glViewport: (I) => gl.viewport(i32(I[0]), i32(I[1]), i32(I[2]), i32(I[3])),
    glClearColor: (I, X) => gl.clearColor(f32(X[0]), f32(X[1]), f32(X[2]), f32(X[3])),
    glClear: (I) => gl.clear(u32(I[0])),
    glDrawElements: (I) => gl.drawElements(u32(I[0]), i32(I[1]), u32(I[2]), ptr(I[3])),
    glReadPixels: (I) => {
      const w = i32(I[2]), h = i32(I[3]), fmt = u32(I[4]), ty = u32(I[5]);
      gl.readPixels(i32(I[0]), i32(I[1]), w, h, fmt, ty, pixels(ptr(I[6]), w, h, fmt, ty)); },
    glGenQueries: gen(qs, () => gl.createQuery()),
    glBeginQuery: (I) => gl.beginQuery(u32(I[0]), qs.get(u32(I[1]))),
    glEndQuery: (I) => gl.endQuery(u32(I[0])),
    // ..webgl has no result before the task ends, so glhelp asks none on wasm: a pixel drawn
    glGetQueryObjectuiv: (I) => put32(ptr(I[2]), 1),
  };

  // as uni's: the words and floats in, four answers out
  const env = {};
  for (const [k, f] of Object.entries(F))
    env['webgl_' + k] = (...v) => { const r = f(v.slice(0, 8), v.slice(8, 16)); return [BigInt(typeof r === 'number' ? Math.trunc(r) : 0), 0n, 0, 0]; };
  return env; }
