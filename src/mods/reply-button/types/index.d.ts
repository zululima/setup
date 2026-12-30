export type Question = string | null

declare module 'claude-code' {
  interface PluginState {
    'reply-button': { isFar: boolean; question: Question }
  }
}
