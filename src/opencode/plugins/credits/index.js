import { Plugin } from "@opencode/plugin"
import { Rpc } from "@opencode/plugin/rpc"

const Credits = Rpc.define({
  id: "credits",
  methods: {
    balance: {
      input: { type: "object", additionalProperties: false },
      output: {
        type: "object",
        properties: {
          total: { type: "number" },
          used: { type: "number" },
          remaining: { type: "number" },
        },
        required: ["total", "used", "remaining"],
        additionalProperties: false,
      },
      errors: {},
    },
  },
  events: {},
})

export default Plugin.define({
  id: "credits",
  async setup(ctx) {
    await ctx.rpc.register(Credits, {
      balance: async (_input, context) => {
        const connection = await ctx.integration.connection.active("openrouter")
        if (!connection) throw new Error("OpenRouter is not connected")
        const credential = await ctx.integration.connection.resolve(connection)
        if (!credential || credential.type !== "key" || typeof credential.key !== "string") {
          throw new Error("OpenRouter key is unavailable")
        }
        const response = await fetch("https://openrouter.ai/api/v1/credits", {
          headers: { Authorization: `Bearer ${credential.key}` },
          signal: context.signal,
        })
        if (!response.ok) throw new Error(`OpenRouter returned ${response.status}`)
        const body = await response.json()
        const data = body?.data ?? body
        const total = Number(data?.total_credits)
        const used = Number(data?.total_usage)
        if (!Number.isFinite(total) || !Number.isFinite(used)) {
          throw new Error("OpenRouter returned no credit figures")
        }
        return { total, used, remaining: Math.max(0, total - used) }
      },
    })
  },
})
