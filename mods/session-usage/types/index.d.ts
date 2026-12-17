export type StartedAt = number

declare module 'claude-code' {
  interface PluginState {
    usage: { startedAt: StartedAt }
  }
}
