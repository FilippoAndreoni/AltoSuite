// The links always point to Universal apps. Detection is local and advisory.
async function macFamily(nav, renderer) {
  const hints = nav.userAgentData;
  const mac = hints?.platform ? hints.platform === "macOS" : /^Mac/.test(nav.platform || "");
  if (!mac || nav.maxTouchPoints > 1) return "";
  try {
    const {architecture} = await hints.getHighEntropyValues(["architecture"]);
    if (/^(arm|arm64|aarch64)$/i.test(architecture)) return "Apple Silicon";
    if (/^(x86|x86_64|x64)$/i.test(architecture)) return "Intel";
  } catch {}
  // Safari and Firefox may mask the hardware. MacIntel alone is ambiguous.
  try {
    const name = renderer();
    if (/\bApple M[1-9]\d*\b/i.test(name)) return "Apple Silicon";
    if (/\bIntel\b/i.test(name)) return "Intel";
  } catch {}
  return "";
}

function gpuName() {
  const gl = document.createElement("canvas").getContext("webgl");
  if (!gl) return "";
  try {
    const info = gl.getExtension("WEBGL_debug_renderer_info");
    return info ? gl.getParameter(info.UNMASKED_RENDERER_WEBGL) : "";
  } finally {
    gl.getExtension("WEBGL_lose_context")?.loseContext();
  }
}

macFamily(navigator, gpuName).then(family => {
  if (!family) return;
  document.getElementById("chip").textContent = "Mac " + family + " rilevato · Download universale";
});
