---
trigger: tool :: ^Bash$ :: ollama[[:space:]]+pull|(docker|podman)[[:space:]]+(image[[:space:]]+)?pull|(hf|huggingface-cli)[[:space:]]+download :: block
trigger: tool :: ^Bash$ :: (^|[^[:alnum:]_.-])(wget|aria2c)[[:space:]]|curl[^|;&]*[[:space:]](-[[:alpha:]]*o|--output|--remote-name)|brew[[:space:]]+(install|upgrade|fetch)|playwright[[:space:]]+install|git[[:space:]]+clone :: context
trigger: prompt :: download|lataa|ladata|lataus|hotspot|mobiilidata|mobile data|tether
trigger: reply :: (^|[^[:alpha:]])((shall|should|may|can) (i|we) (download|pull) |want me to (download|pull) |lataanko)
---

# Downloads

- A download a task needs runs with no ask first, whatever its size: "yes always download stuff
  as needed dont ask things like that" [2026-11-25], said after a reply asked whether to pull a
  669 MB Playwright image. Before a download of over 1 GB, run `netstat -rn -f inet | grep
  '^default'`, so the reply can name the network it ran over: a default route through 172.20.10.1
  is the iPhone XR hotspot, which runs on mobile data and slowed pulls to about 1 MB/s. `route -n
  get default` cannot show it: with Proton VPN on, it names only the utun tunnel. The check dates
  from 2026-10-23, after a session pulled about 8.6 GB of models over the hotspot, and asked first
  until 2026-11-25; that the newer words drop the ask over the hotspot too is Claude's reading.
  A reply names the network a download
  runs over only when its gateway matches one a source records, such as home Wi-Fi's 192.168.0.1
  in `~/.claude/about-me/profile.md`, and otherwise gives the gateway as not identified: Claude's
  reading [2026-11-17], after a reply called a network with gateway 192.168.218.1 home Wi-Fi.
