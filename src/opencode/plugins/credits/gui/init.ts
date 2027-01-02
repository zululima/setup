import plugin from "@opencode/plugin"
import ui from "@opencode/ui"

export default plugin.defineWindow((ctx) => {
  const Server = ctx.GetService("Server")
  const changed = ctx.CreateSignal()
  let state = { text: "OpenRouter: ...", tone: "text-weak" }
  let lastFetch = 0
  let pending = false

  async function refresh(force = false) {
    const now = Date.now()
    if (!force && (pending || now - lastFetch < 30_000)) return
    pending = true
    lastFetch = now
    try {
      if (!Server.IsLive()) {
        state = { text: "OpenRouter: offline", tone: "text-weak" }
        return
      }
      const res = await Server.RpcAsync("credits", "balance", {})
      if (!res.ok) {
        state = { text: `OpenRouter: ${res.error ?? "unavailable"}`, tone: "text-weak" }
        return
      }
      const payload = res.json?.output ?? res.json
      const remaining = Number(payload?.remaining)
      if (!Number.isFinite(remaining)) {
        state = { text: "OpenRouter: no balance", tone: "text-weak" }
        return
      }
      state = {
        text: `OpenRouter $${remaining.toFixed(2)} left`,
        tone: remaining < 5 ? "status-danger" : "text-weak",
      }
    } catch {
      state = { text: "OpenRouter: unavailable", tone: "text-weak" }
    } finally {
      pending = false
      changed.Fire()
    }
  }

  task.spawn(() => refresh(true))
  Server.OnEvent("session.updated", { allServers: true }).Connect(() => {
    void refresh(false)
  })

  ctx.AddCommand({
    id: "refresh",
    title: "Credits: Refresh balance",
    slash: { name: "credits" },
    run: () => refresh(true),
  })

  const renderBalance = (view) =>
    view.Memo("balance", `${state.text}:${changed.Version()}`, () =>
      ui.row({ gap: 6, px: 8, py: 4, align: "center" }, [
        ui.text(state.text, { size: 11, color: state.tone }),
      ]),
    )

  ctx.AddSlot({ id: "sidebar-balance", at: "sidebar.footer", render: renderBalance })
  ctx.AddSlot({ id: "titlebar-balance", at: "titlebar.end", render: renderBalance })
})
