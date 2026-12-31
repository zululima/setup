---
trigger: tool :: ^WebSearch$ :: specifications|specs|owner.?s manual|headphone|jack|ports|firmware :: context
trigger: prompt-words :: jack|port|ports|output|outputs|input|inputs|specs|firmware|liitäntä|liitännät|laiteohjelmisto|laiteohjelmiston :: 1
---

# What a device has

- A port, control or feature a reply says one of the user's devices has, such as a headphone jack
  on a TV, comes from the maker's own spec page or owner's manual for that model. A third-party
  spec sheet that lists something the maker's page leaves out is no source for it. When the maker's
  page is silent, its pages for sister models of the same year show whether the maker lists that
  feature at all, and an owner's manual that covers several models marks what depends on the model.
  A step that relies on the feature waits until one of those settles it, and a reply that cannot
  settle it says so and asks for a photo of that side of the device.
- Before a reply says a feature works between two of the user's devices on an older system
  version, such as an accessory with a phone that cannot get the latest OS, it searches the maker's
  community forum and other owners' reports for that pairing as well as the maker's spec page. A
  spec footnote that names an older version is the maker's claim, and a report that the feature
  fails on that version is given beside it, the report leading when it matches the user's devices.
- Before a reply says a maker's feature works only with that maker's own devices, such as a TV
  remote's volume over an optical link, it searches GitHub and hobbyist sites such as Hackaday for a
  reverse-engineered implementation of that feature, and names one it finds with its project, the
  release that has it and the hardware it runs on. A lock-in the maker's docs state is the maker's
  claim, not a limit of what others built.
- Before a reply advises for or against a firmware update of a device, it searches for unofficial
  firmware and patches for that model as well as the maker's own releases, since a patch can undo
  the side effect that speaks against the update. It names each one found with the versions it
  supports, whether its change log calls it released or a test version, and what a failed install
  costs.
