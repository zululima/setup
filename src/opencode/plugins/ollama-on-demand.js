// Starts Ollama when a session sends a local model a message, and stops it once it is unused.
import { execFile, spawn } from "node:child_process"

const HOST = "127.0.0.1:11436" // not 11434: recall stops the server it started there
const CHECK_AFTER = 6 * 60_000 // Ollama unloads a model 5 minutes after its last answer

// OpenCode loads a plugin once per folder, all in one process.
const shared = (globalThis.ollamaOnDemand ??= { server: undefined, starting: undefined, timer: undefined })

const get = (path) =>
  fetch(`http://${HOST}${path}`, { signal: AbortSignal.timeout(2000) }).then((r) => r.json(), () => undefined)

function stop() {
  shared.server?.stdin.end()
  shared.server = undefined
}

async function start() {
  if (await get("/api/version")) return
  stop()
  // The shell ends Ollama when its input closes, so a crash of OpenCode stops it too.
  shared.server = spawn("/bin/sh", ["-c", "/opt/homebrew/bin/ollama serve & cat; kill $!; wait"], {
    stdio: ["pipe", "ignore", "ignore"],
    env: { ...process.env, OLLAMA_HOST: HOST, OLLAMA_FLASH_ATTENTION: "1", OLLAMA_KV_CACHE_TYPE: "q8_0" },
  })
  shared.server.unref()
  for (let i = 0; i < 100; i++) {
    await new Promise((done) => setTimeout(done, 100))
    if (await get("/api/version")) return
  }
  stop()
  throw new Error("Ollama did not start within 10 seconds")
}

// Ollama runs each model in a child process, from the start of loading until it unloads.
const holdsModel = () =>
  new Promise((done) =>
    execFile("/bin/sh", ["-c", `pgrep -P "$(pgrep -P ${shared.server.pid} ollama)"`], (error) =>
      done(typeof error?.code !== "number"),
    ),
  )

function stopWhenUnused() {
  clearTimeout(shared.timer)
  shared.timer = setTimeout(async () => {
    if (!shared.server) return
    if (await holdsModel()) return stopWhenUnused()
    stop()
  }, CHECK_AFTER)
  shared.timer.unref?.()
}

export default {
  id: "ollama-on-demand",
  async setup(ctx) {
    await ctx.session.hook(
      "http.request",
      async () => {
        shared.starting ??= start().finally(() => (shared.starting = undefined))
        await shared.starting
        stopWhenUnused()
      },
      { providerID: "ollama" },
    )
  },
}
