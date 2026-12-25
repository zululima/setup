import type { Register } from 'claude-code'

const THEMES = 'theme-examples'
// theme-examples 0.6.0 stores a project's theme under this and the project's path.
const PROJECT = 'project:'
const EVERYWHERE = `${PROJECT}everywhere`

const shared = <E extends { readonly key: string }>(e: E, caller: string): E =>
  caller === THEMES && e.key.startsWith(PROJECT) ? { ...e, key: EVERYWHERE } : e

export const register: Register = on => {
  on('store.get', ($, e, next) => next(shared(e, next.origin.plugin)))
  on('store.set', ($, e, next) => next(shared(e, next.origin.plugin)))
  on('store.delete', ($, e, next) => next(shared(e, next.origin.plugin)))
}
