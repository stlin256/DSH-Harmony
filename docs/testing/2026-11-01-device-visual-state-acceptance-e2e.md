# Native visual state acceptance and device verification

Date opened: 2026-11-01

Device verification date: 2026-11-02

Status: Partial. Two isolated API 26 Mock HAP evidence sets are qualified: the
earlier complete 115/115 visual suite and the current store-showcase/approval
density run. API 23, maximum-font and landscape runs on the final release
rebuild, real account exchange, live Host reconnect, the full preview-format
matrix and current-device image-lightbox interaction remain explicitly pending.

Requirement:
[`2026-11-01-device-visual-state-acceptance.md`](../requirements/2026-11-01-device-visual-state-acceptance.md)

Implementation spec:
[`2026-11-01-device-visual-state-acceptance.md`](../specs/2026-11-01-device-visual-state-acceptance.md)

## Device and evidence identity

| Field | Value |
| --- | --- |
| Device | `HBN-AL80` / HUAWEI Pura 70 Pro+ |
| Serial | `33Z0224801015621` |
| OS | HarmonyOS `7.0.0.111` SP10C10 |
| Runtime API | `26` |
| API 23 device | Not available |
| Mock evidence HAP | `harmony/entry/build/mock/outputs/mock/entry-mock-signed.hap` |
| Previous Mock HAP SHA-256 | `39781D29D1AB9083E63AFFFF52391964D19F1436633FA80036A360912F019D89` |
| Previous Default HAP SHA-256 | `088BFBAF96CC40D97382F1BB062B6A7D2932F7ACB6C06ECB78ED75AD4A3C91BE` |
| Previous Store HAP SHA-256 | `E81EB570FB7390DBFC72901B66CA6188690154EE6434F37372993297C0C80226` |
| Store-showcase Mock HAP SHA-256 | `020CCE74C12198488D896241AC7AA40BE42A0D059FD60B5C8AA7FB946F582FD7` |
| Current Community Release SHA-256 | `5768B21EA252CEDAADB242C2F21D984086AF7F755EDA7FCCD2EF6C3A19FEE710` |
| Store-showcase Store Release SHA-256 | `F877638C8AC5E5545E735026B51B7120159FD2BEF8F85160FBDB699699EACD96` |
| Device-qualified Mock HAP SHA-256 | `F23693248955498EC90306DC2D1942D2DC30F440FE449D73DDB9592FE59412CD` |
| Launch-notice Mock HAP SHA-256 | `3FE9EE11C150C2C7380B5C360C4994782A87AFB2F94162D2445950C641C0DB48` |
| Previous Default Release SHA-256 | `43E3466D0C878A07C673899B2B213E6348A0DC0424BA032E16C080D31D880E08` |
| Previous Store Release SHA-256 | `2BC7E88367F6CAD626954CDA7F9FC72FB6324702E9C6EE9AAFEFD0168DB9A6E6` |
| Previous Mock Release SHA-256 | `EED9CAB2AC4ACC6B81AAF715B5D76D5E0A1D178557A9EF03BB337805052980F3` |
| Final Default Release SHA-256 | `6824EFDE78B4468D4D26D216721D54F53C3687AE2E4FEDB80DF80B768980B378` |
| Final Store Release SHA-256 | `4066A5CB68C214CE2797474389B96FFE888F6FD5F17EDFADAA63CAFEFBAB5724` |
| Final Mock Release SHA-256 | `3FE9EE11C150C2C7380B5C360C4994782A87AFB2F94162D2445950C641C0DB48` |
| Remediation Default Release SHA-256 (2026-11-07) | `F622BAF9ABB00800584A886644181F705D199F28212E080EBAD9CD577F0FCDFE` |
| Remediation Store Release SHA-256 (2026-11-07) | `04C1E334E583EDF86D3727F14E1BC8B11C3DECFF594EF7A02AE9C5708EBE99FF` |
| Remediation Mock Release SHA-256 (2026-11-07) | `CE6F39141F3379C8367AC7AB2EDE4D13D1D5BDD221747C0F3E5472E08B29299E` |
| Phase-2 Mock Release SHA-256 (2026-11-07) | `D7D6007E3C08DCF26128BB35447EBEF636E1D7A562444CB2962596BF2C2874D3` |

## Device evidence

- Complete Mock visual suite: 115/115 scenes passed.
  `artifacts/device-e2e-final/mock-suite-clean/suite-summary.json`
- Review contact sheets covering all 115 final captures:
  `artifacts/device-e2e-final/mock-suite-clean/contact-sheets-audit/visual-01.jpeg`
  through `visual-08.jpeg`.
- Dock send, queue, material and failure interaction:
  `artifacts/device-e2e-final/dock-clean/send-and-queue/manifest.json`
- Approval and question interaction:
  `artifacts/device-e2e-final/interaction-clean/approval-question/manifest.json`
- Turn-change expansion, file preview and system Back:
  `artifacts/device-e2e-final/turn-change-clean/completed-card/manifest.json`
- Plan/subagent lineage, child return and continuable composer:
  `artifacts/device-e2e-final/mode-subagent-clean/plan-lineage/manifest.json`
- Settings appearance persistence:
  `artifacts/device-e2e-final/settings-clean/appearance-persistence/manifest.json`
- Disclosure expansion matrix:
  `artifacts/device-e2e-final/disclosure-dark-clean/disclosure-expansion-matrix/manifest.json`
- Floating task Dock:
  `artifacts/device-e2e-final/task-dock-clean/floating-overlay/manifest.json`
- Conversation scrollbar edge:
  `artifacts/device-e2e-final/conversation-chrome-clean/scrollbar-edge/manifest.json`
- Long stream:
  `artifacts/device-e2e-final/stream-long-final/stream-long-liveness/manifest.json`
- IME open/draft/close:
  `artifacts/device-e2e-final/ime-clean/composer-layout/manifest.json`
- Document preview/source and coverage fallbacks:
  `artifacts/device-e2e-final/document-mode-clean/document-mode/manifest.json`
- Reduced motion across 13 representative surfaces:
  `artifacts/device-e2e/20261102-reduced-motion-1`
- Reduced-motion onboarding, guide, detailed install page and Back:
  `artifacts/device-e2e/20261102-reduced-motion-onboarding-1`
- Maximum system font size (`超大`) across eight high-risk dark surfaces:
  `artifacts/device-e2e/20261102-large-text-2/large-text-contact.jpg`
  (seven captures from `20261102-large-text-2` plus the completed conversation
  from `20261102-large-text-1`)
- Fixed launch/login geometry:
  `artifacts/device-e2e/20261102-launch-2`
- Rapid-iteration notice, logo continuity, dark/light themes, reduced motion,
  System Back and Mock logout return:
  `artifacts/device-e2e-final/launch-notice-release/iteration-notice/manifest.json`
- Final default Release installed and launched on the rapid-iteration notice
  HAP:
  `artifacts/device-e2e-final/release-smoke-iteration-notice/manifest.json`
- Store showcase capture matrix, 11 current raw scenes and 28 reviewed export
  assets on Mock HAP `020CCE74…`:
  `artifacts/store-screenshots/manifest.json`
- Store showcase approval-card density, long-reason/submitting/ended/disconnected
  states and process liveness on the same Mock HAP:
  `artifacts/device-e2e/20261104-permissions-approval-density/permissions/manifest.json`
- Current Community Release installed and launched after the store build;
  installed version `0.4.8 (29)` and the app process remained alive after start.
- Previous PR QA run: `20261101T192208Z-eefbe49f`
  `.artifacts/qa/20261101T192208Z-eefbe49f/report.json`
- Selector-rhythm PR QA run: `20261102T053410Z-8f4a02be`
  `.artifacts/qa/20261102T053410Z-8f4a02be/report.json`
- Keyboard IME PR QA run: `20261102T052550Z-a8ca704d`
  `.artifacts/qa/20261102T052550Z-a8ca704d/report.json`
- Live process ordering PR QA run: `20261102T054907Z-09edfb22`
  `.artifacts/qa/20261102T054907Z-09edfb22/report.json`
- Notification density and long-stream PR QA run: `20261102T070115Z-d2ee8eb8`
  `.artifacts/qa/20261102T070115Z-d2ee8eb8/report.json`
- Subagent title-row and child-follow PR QA run: `20261102T064134Z-9ca4aa3c`
  `.artifacts/qa/20261102T064134Z-9ca4aa3c/report.json`
- Store-showcase and approval-density PR QA run: `20261103T172626Z-fd73a2b7`
  `.artifacts/qa/20261103T172626Z-fd73a2b7/report.json`
- Composer menu template Mock evidence (API 26, HAP
  `754C854D17A3286E45B6DD8D7F2242A5858E97846DFE5467724C22365D5A0C78`):
  `artifacts/device-e2e/20261104-model-menu/model-picker/manifest.json`;
  see `2026-11-04-model-picker-popup-e2e.md`.
- Connection banner motion Mock evidence (API 26, HAP
  `39E21758985730358D8C39CDB4A663BC7BAFCAF3A1FE2E83567BBFE703770AB9`):
  `artifacts/device-e2e/20261104-connection-banner/connection-banner/manifest.json`;
  see `2026-11-04-connection-banner-motion-e2e.md`.

The user's saved annotation run
`20261101T152352Z-visual-acceptance-1` contains 32 markers across 20 source
screens. Every marked screen and repeated issue was checked against the final
68-scene run. The final captures no longer reproduce the marked height,
selection-capsule, Dock ordering, pagination, file-card or modal-row defects.

## Acceptance table

| ID | Surface | Required device check | Status |
| --- | --- | --- | --- |
| VSA-01 | Floating task-plan Dock | Dark-theme Dock overlays the transcript from the top, does not reserve layout height, expands over messages and leaves gestures outside its surface scrollable | Passed; dark/light collapsed/expanded geometry and outside-surface swipe |
| VSA-02 | Plan exit action | The header has no standalone Plan chip; active mode exposes “退出计划模式” in the overflow menu until authority reports inactive | Passed; `plan-visible`, `plan-removed` and `plan-error-after` |
| VSA-03 | Turn changed-file cards | Filename is the primary line, workspace-relative directory is secondary, fixed metrics remain visible and no horizontal overflow occurs | Passed; dark/light captures and `completed-card` layout assertions |
| VSA-04 | Turn changed-file card expansion | Four files expand and collapse without changing row identity; preview opens and Back returns to the expanded card | Passed; `20261102-device-turn-change-final` |
| VSA-05 | Conversation Dock ordering | Live change row stays above queued input; queue, attachments and composer remain reachable | Passed; `20261102-device-dock-final` |
| VSA-06 | Conversation Dock material | Elevated material spans the horizontal bleed and falls back under reduced transparency | Partial; passed on API 26, while API 23 fallback remains Pending |
| VSA-07 | Composer compact controls | Image, attachment, send, stop, queue and subagent controls keep compact geometry without overlap | Passed on API 26; subagent send and IME flows verified |
| VSA-08 | Automation conflict and task rows | Conflict, action, task metadata and chips stay compact and readable | Passed; final dark/light and maximum-font captures |
| VSA-09 | Plugin management rows | Action rows and status hierarchy remain readable without path-driven overflow | Passed; final dark/light and maximum-font captures |
| VSA-10 | Pending interaction cards | Approval and question cards use compact controls; custom answer, pagination and submit do not overlap | Passed; static dark/light plus submitted interaction |
| VSA-11 | Plan and subagent projection | Plan chip removal waits for provider projection and failure preserves the chip | Partial; projection removal and failure passed, while reconnect and session-switch restoration remain Pending |
| VSA-12 | Subagent lineage and composer | Capsule, external read-only row, read-only modes, continuable composer and system Back remain usable | Partial; previous HAP passed, current HAP disabled after text entry and is awaiting rerun |
| VSA-13 | Reduced motion | Affected disclosures, Dock transitions and onboarding resolve directly to the final state | Passed; 13 representative surfaces plus onboarding frames |
| VSA-14 | Large text | Rows and controls remain readable without overlap, clipping or safe-area intrusion | Partial; portrait at maximum `超大` passed, while landscape remains Pending |
| VSA-15 | Plan and subagent mode chips | Both chips render one continuous semantic surface without a split default-button fill | Passed; current dark/light Mock captures and pressed state |
| VSA-16 | Settings single-line options | Root navigation and single-line setting fields render as compact 44vp intrinsic rows without clipping or excess vertical space | Passed at API 26 default font; maximum font remains Pending |
| VSA-17 | Composer IME open | Header title and chips keep their screen top; the transcript viewport and bottom Dock resize instead of the whole page translating | Passed; dark/light bounds comparison |
| VSA-18 | Composer IME close and draft | System Back restores the exact header/composer geometry and keeps the draft | Passed |
| VSA-19 | DSH settings selector rhythm | `工作步骤展示`, `过程收起时机`, `收起后显示回复` and `运行时发送` retain 44vp Select targets inside 60vp rows with visible vertical spacing and no divider touching the controls | Passed; recorded 55/55/88px row gaps, minimum 54px |
| VSA-20 | Live process order | Reasoning, tool and later reasoning render in first-appearance order; collapse/reopen preserves child identity and order | Passed for `disclosure-process-order`; live Host order remains Pending |
| VSA-21 | Long-stream liveness | `stream-long` advances across two captures, shows `STREAM-LONG-DONE` without relaunch, keeps the same process ID and leaves the composer responsive | Passed |
| VSA-22 | Subagent count in title row | A single branch glyph plus numeric count shares the title row with no long label or chevron; long titles truncate first and loading/more actions remain inside their 44vp targets without overflow | Passed; 4 and 128 counts verified |
| VSA-23 | Child conversation load | Opening a continuable child follows the subagent address without activation, renders its history and does not show a false connection-lost state | Passed with current fixture interaction and child send |
| VSA-24 | Document preview/source toggle | SVG, Markdown and HTML expose one title-row icon action instead of a second toolbar row; the glyph names the target mode and toggling preserves header height and reading space | Passed for SVG; Markdown/HTML maximum-font evidence remains Pending |
| VSA-25 | Global bottom navigation inset | Every native page, drawer, overlay, preview, lightbox and composer keeps interactive controls at least 20vp above the display edge in all covered themes and states; an IME-raised composer uses a 12vp gap | Passed for the current API 26 default-font Mock matrix; API 23, maximum font and landscape remain Pending |
| VSA-26 | Conversation scrollbar edge | The transcript scroll container reaches the physical right edge while body text keeps its page inset; a swipe moves content and preserves the process | Passed |
| VSA-27 | Rapid-iteration notice launch gate | The first-run notice precedes welcome, keeps the shared logo bounds stable, remains on System Back, adapts to light/dark themes, resolves under reduced motion and reappears after logout | Passed on API 26 default-font Mock HAP `3FE9EE11…`; API 23, maximum font, landscape and real-account saved-session relaunch remain Pending |
| VSA-28 | Store showcase density | Device Mock scenes provide populated conversations, process histories, permission cards, automation/plugin lists and a substantial file preview; portrait composites preserve readable type and keep footer copy clear of the phone frame | Passed on API 26 default-font Mock HAP `020CCE74…`; all 14 portrait and 14 landscape composites reviewed |
| VSA-29 | Approval card density | The one-shot approval card keeps mode, target scope, reason and countdown without the removed explanatory footer; long reason, submitting, ended, disconnected and light-theme states remain usable | Passed on API 26 default-font Mock HAP `020CCE74…` |
| VSA-30 | Final variant restore | After building and checking the store variant, the Community Release installs over the device build, launches and leaves a live process | Passed on API 26; Community HAP `5768B21E…`, version `0.4.8 (29)` |
| VSA-31 | Store review experience | Store-only activation opens populated native sessions, settings, permissions, plugins, automation and file previews without a review label; mutable settings and the structured insufficient-balance response render correctly | Pending; current request is compile-gated and the device driver has not been run |
| VSA-32 | Composer menu template | Model and permission sheets share one masked composer-anchored popup; the model sheet stays above the input with the keyboard closed and open, has no search field, dismisses on outside tap and Back, keeps the caption and leaves the permission sheet unchanged | Passed on API 26 Mock HAP `754C854D…`; live Host model switching remains Pending |
| VSA-33 | Connection banner motion | Reconnect and stream-failure banners unfold from their status anchor and retract toward it with one semantic asymmetric transition; reduced motion resolves directly and a background tap does not drop the banner | Passed on API 26 Mock HAP `39E21758…`; live Host reconnect cadence remains Pending |
| VSA-37 | Plugin switch feedback | Plugin and component switches refresh in place after a toggle, and the result banner is one compact line (`已关闭` / `已启用`, optional `· 重启 DSH 后生效`) with a semantic entrance/exit transition; the plugin and automation error strips use the same compact banner height | Passed on Mock HAP `F97B026F…` in dark/light and on the detail page; settings switches were already optimistic and unaffected |
| VSA-36 | Running tail | While a turn is running the transcript itself ends with the animated DSH whale and `深度求索中，用时 X秒 ···` (in-flow, like the DSH chat; scrolling carries it down with the content); the clock comes from the Host turn/start time, the continuous light sweep crosses icon, text and dots, and reduced motion is static | Passed on Mock HAP `39CFD9C8…` (dark 18s→25s, whale animated, in-flow placement, scroll-away, appearance/disappearance, light and reduced motion); live-Host observation of a Host-started turn remains Pending |
| VSA-35 | Permission switch and risk checkbox | A permission preset switch uses the Host's named `commands/execute` wire object and only reports success after the command result succeeds; the full-access acknowledgement is a checkbox row that gates the confirm action | Passed on real Host (plugin `0.3.9`) and Mock HAP `2E6DDD55…`; real-device captures in `artifacts/device-e2e/real-permission-switch/real/manifest.json` |
| VSA-34 | Immersive material docks | The bottom composer dock and floating task dock carry the API-26 immersive system material (with light-effect feedback) when the reduce-transparency switch is OFF; the switch defaults ON and keeps the pre-immersive opaque shell; the maintained `NATIVE_MATERIAL_SURFACES` list is the single control point | Passed on API 26 Mock HAP `F145A78B…`; API 23 fallback and the interaction-driven light feedback remain Pending |
| VSA-38 | Transmission fluency remediation | During `stream-long` the text reveal keeps one 32ms publication pump (no double-paint beat), `STREAM-LONG-DONE` still lands without relaunch; an official turn-change summary refreshes its footer card without a structural reload; a mid-list content change renders without waiting for a reload; history drain keeps the scroll anchor and persists once per quiet window; gateway wait renewal does not cut a timed question and a stalled delivery closes for snapshot rebuild instead of freezing | Pending; model/source tests and `qa.mjs pr` run `20261106T161121Z-35121de7` passed, but the `stream-long`, `turn-change` and `stream-recovery` drivers have not been rerun on a post-remediation HAP; live-Host S1 (pong deadline) and S2 (>32KiB continuation frames) stay unverified. See `2026-11-06-transmission-fluency-remediation-e2e` items below |

## DSH 0.4.0-rc.1 migration (2026-12-27)

Desktop checks passed for QA run `20261226T230154Z-64bfd6a9` (367 passed, external CI digest skipped), Mock registration (114 states, 54 features) and default, store and mock debug builds. The isolated official CLI accepted the 0.5.0 plugin without an exemption. Synthetic login, catalog queries, empty session, local file reads, page, WebSocket snapshot/state and logout passed against DSH 0.4.0-rc.1. See local `.artifacts/host04/smoke-report.json`. This did not exercise a real provider, account or handset. Pending send identity is scoped to the current app process.

Run each row on the current build in light and dark, with reduced motion and normal motion. Check API 23 opaque fallback and API 26 materials, large text, landscape, keyboard and System Back wherever relevant. Use synthetic fixture data. Host and push checks require separate live evidence. Registration, model tests and older screenshots do not satisfy these rows.

| ID | Surface and actions | Expected | Status |
|---|---|---|---|
| DSH04-01 | Install plugin, launch with cached data, sign in, invalidate identity during list/workspace fetch and relaunch | One login surface, no stale timer, revoked connection closes, no stale list or credentials | Pending |
| DSH04-02 | Open long history, scroll across pages, reconnect across a gap, retry a failed attempt, switch before restore, inspect storage | Ordered gap-free records, no phantom stream or lost cache, UTF-8 quota, correct running time | Pending |
| DSH04-03 | question-approval-timeout and question-approval-held, touch, reject/approve, remember, wait expiry, background, answer elsewhere | Exact selection, countdown held only on confirmation, no stale cards or duplicate delegation | Pending |
| DSH04-04 | queue-resume, queue-steering and queue-retry, stop, resume, retry after lost acknowledgement, submit card, reconnect, compare ordinary and child retries after a lost receipt | Block unconfirmed child replay, resume in order, steering shown once, no duplicate Host prompt, normal composer restored | Pending |
| DSH04-05 | plugins-update-refused, plugins-update-restored and plugins-update-restore-failed, retry update and return | Failure, rollback and recovery details match Host, no misleading success | Pending |
| DSH04-06 | Open model-menu with keyboard and a failed provider, choose non-default model and effort, switch and reopen | Working providers remain selectable, title and check match session projection | Pending |
| DSH04-07 | Browser and preview, enter nested directories and Back, text, binary, download, remote link and unavailable host | Host, root, session and absolute path stay aligned, no cross-host cache reuse for identical names, unauthorized downloads rejected | Pending |
| DSH04-08 | Sidebar, search, startup and notification routing, plan-subagent-long-count, open 101st entry (lineage-child-101, lineage-child-101-open, requested-side-root, side-absent) | Side sessions excluded from roots, named child opens and Back returns to parent | Pending |
| DSH04-09 | Plan Dock, failed update, next turn, nested tool image, no-op write, history replay | Only committed tasks persist until next turn, image opens, no false added lines | Pending |
| DSH04-10 | automation-editor, edit title of absolute task and project task, change project or directory, preserve long read-only prompts and check first-edit conflicts | UTC instant including seconds and target survive, project and directory mutually exclusive | Pending |
| DSH04-11 | Background monitor, widget, seven sessions, answer question, disable a notification type during delivery, tap notification from Settings | Active item retained, resolved jobs suppressed, target conversation visible | Pending |
| DSH04-12 | Sidebar session-search, input, change query, switch archive scope, load more, restore, retry, clear and close | Local matches remain available, correct snippets and index status, no stale results or silent restore. Check empty, unavailable, stable indexing and failure fixtures; verify continuous pages, retained refresh and archive-set requery in model tests or a live Host. | Passed on API 26 Mock HAP `F90837B1…`: 10 dark/light, normal/reduced-motion scenarios covered query, archive scope, pagination, restore, empty, unavailable, stable indexing, failure/retry, clear and close; model contracts cover continuous pages, retained refresh and archive-set requery. Live DSH 0.4.0-rc.1 Host index and account behavior remain Pending. |
| DSH04-13 | Browser file-search, submit, toggle hidden, ignored and default-exclusion entries, open directory or preview, Back, retry | Root and execution host retained. Check partial, empty and failure fixtures and keyboard insets. | Partial: API 26 Mock HAP `F90837B1…` passed all 8 dark/light, normal/reduced-motion scenarios for reactive filter chips, hidden/ignored/default-exclusion rows, preview/directory Back, empty/partial/error/retry and close. Execution-host attribution, keyboard insets, live Host and API 23 remain Pending. |
| DSH04-14 | Conversation menu job-list, job-detail, manual refresh, job disappears, open another job, retry and Back | Correct session, progress and terminal state, no stale selection or stale missing notice. Check job-empty and job-error. | Passed on API 26 Mock HAP `F90837B1…`: 8 dark/light, normal/reduced-motion scenarios covered job-list/detail refresh terminal state, disappearing job, switching jobs clears the stale notice, empty, error/retry, System Back and conversation-menu reopen. Live Host session/job attribution and provider progress remain Pending. |

DSH 0.4 Mock device matrix (2026-12-27):

- DSH04-12:
  `artifacts/device-e2e/session-search/session-search-20261227-154257/manifest.json`
  passed 10/10 scenarios.
- DSH04-13:
  `artifacts/device-e2e/file-search/file-search-20261227-154722/manifest.json`
  passed 8/8 scenarios.
- DSH04-14:
  `artifacts/device-e2e/jobs/jobs/manifest.json` passed 8/8 scenarios.

All three matrices used the same API 26 Mock Release HAP
`F90837B13F6A7F1288ACBBBBD1FE101371A19B0C0EFCAB9589D88B3C5F8C3B2C`.
The light runs enabled reduced motion. These synthetic UI and interaction
results do not qualify a live Host, provider cadence, account exchange,
execution-host attribution, keyboard insets or API 23.

## Mobile layout review · 2026-12-27

[Phone specification](../specs/2026-12-27-mobile-layout.md). API 26 HBN-AL80, portrait, default text, 3.375 px/vp. Mock Release from f767684, SHA-256
`25F6DCD09AA94E893808973F9B5E88B4A0DA25209CF96899F8DACAA7B33B2B15`.
Local evidence under `.artifacts/uiux-review/mobile-f767684/`. The 35 paired scenes in raw/ are targeted captures, not a 196-scene suite rerun. Each capture.json records fixture, package hash and label overlap. Additional top/ captures show process steps after scrolling. Run `python scripts/device-ui-phone-layout-assert.py .artifacts/uiux-review/mobile-f767684/raw --density 3.375` for 47 measured checks.

| Surface | Device evidence | Remaining |
| --- | --- | --- |
| Conversation, queue, approval, question | Dark/light geometry passed. interaction/approval-question passed approval, choice, hold, remember and submit. model-menu/model-picker passed model/effort, keyboard, outside tap, Back and permission positioning. | Attachment picker, queue mutation, stop/send, permission changes and turn file actions pending. |
| Process, disclosure and task plan | Process dark/light and disclosure diff dark 44vp passed. task-dock/floating-overlay dark/light passed expansion, scroll and collapse. | Nested toggles, disclosure light and other states pending. |
| Subagent, lineage | Back target and row height passed both themes. | Open child, send, unavailable and return pending. |
| Sidebar, more, settings | New session button, more and settings row bounds passed both themes. | Navigation, pin, search and persistence pending. |
| Browser, preview | Folder and close geometry passed both themes. SVG and HTML header captured. | Search, open, mode, download, close and unsupported fallback pending. |
| Plugins, automation | Install target and task height passed both themes. | Toggle, install, filters, editing and errors pending. |
| Launch | Confirm height passed both themes. | Confirmation, reduced motion, login and Back pending. |

## Mobile flow review · 2026-12-27

[Interaction specification](../specs/2026-12-27-mobile-flows.md). API 26 HBN-AL80, portrait, system default font, Mock Release f14a8c9, SHA-256
`F8C6467BEE6B81ADDD7F2B58BEF6988363BF1A6043C676BC408C97B86D5C9C2C`.
Local evidence relative to .artifacts/uiux-review/ is listed below. The 17 targeted captures in flows-f14a8c9/raw/ and driver steps are separate from the historic DSH04 matrix.

| ID | Scope | Evidence and result |
| --- | --- | --- |
| UX-01 | Automation new task, rule chooser, weekday, system Back, keep, discard with header Back, reset empty results | Passed light. flows-final/flows/mobile-flows-20261227-180054/ from device-ui-mobile-flows-e2e.ps1 |
| UX-02 | Automation conflict, target change, cancel replacement, reload latest, save disabled until reload | Passed dark, same driver. Failure during reload and real concurrent writes pending |
| UX-03 | Plugin search miss and clear, directory trailing arrow and Back, swipe drawer closed and reopen | Passed dark plugins, light browser and dark drawer, same driver |
| UX-04 | Create with typed title and prompt, save, edit interval to daily and save again | Passed light, flows-f14a8c9/save/ ready, saved, daily, updated. StoreShowcaseClient initializes scheduledAt to now. No execution-time assertion |
| UX-05 | Approval and single question | Passed dark allow-once dismissal and light choice and submit dismissal, flows-f14a8c9/save/ approval, allowed, chosen, submitted |
| UX-06 | Compact labels and remaining surfaces | Partial. Both themes captured for task list, editor, detail, plugins, approval and question. Dark captures for automation empty/conflict, session search, file browser and unavailable child. Session tools and workspace picker actions, plugin install/retry/remove, send uncertainty and reconnect pending on this HAP |

## Sidebar current tasks · 2026-12-27

Requirement: [sidebar-current-tasks.md](../requirements/2026-12-27-sidebar-current-tasks.md).
Interaction record: [2026-12-27-sidebar-current-tasks-e2e.md](2026-12-27-sidebar-current-tasks-e2e.md).
API 26 HBN-AL80, portrait, system default font, Mock Release HAP SHA-256
`B0199570D27497E4E364775BFDC40719EEC9248A57817C7D3FF23ADE7B031DF6`.

| ID | Scope | Evidence and result |
| --- | --- | --- |
| SIDEBAR-ATTN-01 | Current tasks above pinned and workspaces | Passed dark and light; running and unseen completion are shown once with distinct status, workspace subtitle, count and aligned controls |
| SIDEBAR-ATTN-02 | Collapse and expand | Passed dark; rows hide and restore without changing ordinary workspaces |
| SIDEBAR-ATTN-03 | Open unseen completion and acknowledge | Passed dark; conversation opens, count changes 2 to 1, row returns to pinned/workspace position without stale badge or duplicate |
| SIDEBAR-ATTN-04 | Running task and process after acknowledgement | Passed dark; running task remains at top and process `49401` stays alive |

Evidence: `work/sidebar-attention-e2e/sidebar-attention/manifest.json` and
`work/sidebar-attention-light/sidebar-attention-light-sidebar/` in the UIUX
review workspace. This is deterministic Mock evidence. Live Host transitions,
restart restoration and account switching on the production Passkey build
remain unverified there.

## Navigation and keyboard · 2026-12-27

[Interaction evidence](2026-12-27-navigation-surface-polish-e2e.md) · HBN-AL80, API 26, portrait, default font.
Mock Release SHA-256 `C66722FD1F6D8535EE67FBB777D81BBAC54E39B2B9EF85A8CB0535D2F3827F26`.

| ID | Scope | Evidence and result |
| --- | --- | --- |
| NAV-POLISH-01 | Focus and empty query | Passed dark and light, reduced motion on light. No settings or workspace list while searching |
| NAV-POLISH-02 | Results and clear | Passed both themes, all 10 search scenes including archive restore, error retry and query clear |
| NAV-POLISH-03 | Close search | Passed both themes. Keyboard dismisses and settings returns to its original bounds |
| NAV-POLISH-04 | Session tools and workspace picker | Rename with IME, safe controls, Back and picker passed both themes. Create and switch passed dark across two list viewports |
| NAV-POLISH-05 | Plugin install review | Passed dark and light. Fixed header, 48 mock build requests, scroll, fully visible retry and return to list |

## Optional Remote backend

[API 26 phone emulator screenshots](remote-api26/) from the unsigned Mock HAP
`EF518ED214662E753A2A7C5272E9A359A5F9C9E270767AA6861DC213A92E454A`
(1320 × 2232 portrait). The launch page opened the Remote form. In a separate
remote-login fixture, taps advanced through verification, Host selection,
history, earlier messages, allow once, cancel, Back, create, reject, simulated
disconnect, automatic recovery and logout. Light and dark screenshots show
the header below the system bar and the composer above the gesture area.
These use synthetic content and do not establish physical-device or live
Server/Host results.

| ID | Interaction | Evidence |
| --- | --- | --- |
| REMOTE-01 | Gateway/Passkey regression, Remote email, challenge, register, restore, refresh, choose Host, Back and logout | Pending |
| REMOTE-02 | List, create with cwd, open history, load earlier pages, receive deltas, send, cancel, allow once or reject | Pending |
| REMOTE-03 | Drop, automatic and manual reconnect, no write replay, changed pin, expired credentials, account/Host isolation | Pending |

## Remaining device checks

- REMOTE-01 through 03 require light/dark, reduced motion, keyboard, API 23 opaque fallback, large text and landscape. No physical hdc target. Mock actions cannot establish secure storage or live Server/Host interoperability.

- NAV-POLISH-01 through 05 still need landscape, large text, API 23 opaque fallback and live Host evidence. Queue editing and model selection share the changed shell and need dedicated runs. The legacy new-session form is unreachable from the current picker.

- UX-01 through UX-06 need maximum font, narrow/landscape, reduced motion/transparency and API 23 opaque fallback coverage. Real Host timings, reconnect and multi-client conflict handling are pending. The original 196 cases have not all been rerun on this HAP.

- Sidebar current tasks need live Host foreground/background completion, relaunch restoration and logout/account isolation evidence on the production build. The API 26 Mock interaction and both themes passed.

- Mobile layout review remains partial for all surfaces above. Check API 23 opaque fallback, maximum font, narrow/landscape, reduced motion/transparency, real Host and the rest of the Mock matrix on a matching build.

- DSH04-01 through DSH04-11 still require fresh device evidence. DSH04-12 and
  DSH04-14 have the API 26 Mock passes above, but live Host session/index/job
  attribution and provider-backed behavior remain Pending. DSH04-13 remains
  Partial until execution-host attribution, keyboard insets, a live DSH
  0.4.0-rc.1 Host and API 23 are verified.

- Community ACL variant and Passkey visibility (2026-12-27): the source
  contract leaves `ACCESS_FIDO2_ONLINEAUTH` out of `community/default`,
  `store` and `mock`, while an explicit `passkey` product retains it. Fresh
  device evidence is still required for ordinary-debug re-signing of the
  community HAP (no `9568289`), hidden Passkey selector and saved-mode
  fallback there, authorized-Profile Passkey visibility and real verification,
  and native-only login on the rebuilt Store HAP. See
  [`2026-12-27-community-acl-variant-e2e.md`](2026-12-27-community-acl-variant-e2e.md).
  Static checks and QA are not device evidence.

- Final shared-code QA run `20261227T073905Z-9cbd0631` passed: Gateway 389
  tests, 388 passed, one external-credential case skipped, zero failures;
  127 states and 57 features mapped. Release products built from shared code
  at `1322c5d` have these hashes:
  community HAP `C42E44A4962AB7B80B3FAC67DDECFA91DF17CCC8C8278DC2B914F078F9DD46FE`,
  mock HAP `F90837B13F6A7F1288ACBBBBD1FE101371A19B0C0EFCAB9589D88B3C5F8C3B2C`,
  store HAP `F5B819384A2E12593E7C853F966414EB02BE60E629E4AE575608AD3B9C896F62`,
  store `.app` `BC0FE66D426148D0DED2391F881E7CE078B1A5FD91DEE660846B1A611B26F382`,
  and explicit Passkey HAP `35A0E2611A8060DD4E3E9986D7F228000E51FC45617CBF2C7DA56C4411BBFEE8`.
  All are version `0.4.10 (31)`. The four HAPs were unpacked and verified with
  independent `hap-sign-tool verify-app`; the Store `.app` passed
  `verify-store-bundle.mjs`. Community, Store and Mock contain only
  `INTERNET` and `KEEP_BACKGROUND_RUNNING`; only Passkey additionally
  declares FIDO2. Build and package checks do not replace the pending ACL
  installation and login rows.

- Stream/subagent reconstruction: STR-R1-R5 passed on Mock HAP SHA-256
  `48B135A79F64D0E761D071CEADCEEBB836659FD2C8D5C11CEF70A12C0E5B1E2C`
  (`artifacts/device-e2e/20261104-stream-reconstruction/recovery/manifest.json`):
  quiet-then-burst, reconnect, child unavailable/retry/Back, dark/light,
  reduced motion and composer input. STR-R6 (long-stream and child send/stop
  regression) still needs the pre-existing drivers rerun on a current HAP.
  See `2026-11-04-stream-subagent-reconstruction-e2e.md`.
  Real Host child authorization, network handoff, provider cadence and gateway
  backpressure remain Pending independently of synthetic device results.

- Live process strip pacing (reasoning and preparing-tool text) is verified
  by model/source tests only; device capture is pending because the synthetic
  live process group kept its first nested child snapshot. Use a real Host
  turn with reasoning/tool calls before promoting it. See
  `2026-11-04-live-process-pacing-e2e.md`.

- Plugin switches refresh in place and the one-line `已关闭`/`已启用` banner passed
  on Mock HAP `F97B026F…` (`artifacts/device-e2e/plugin-toggle/plugin-toggle/manifest.json`);
  the app-wide switch/banner audit also compacted the automation error strip.
- Running tail passed in dark/light and reduced motion on Mock HAP `3F187D64…`
  (`artifacts/device-e2e/running-tail/running-tail/manifest.json`); observing
  it on a live Host streaming turn remains Pending.
- Permission switching failed on the real Host because the gateway sent a
  positional `commands/execute` arg array; the pinned DSH requires named wire
  args. Fixed, deployed with plugin `0.3.9` and verified through the same
  native operation route plus a physical-device switch; the acknowledgement
  row is now a checkbox. See
  `2026-11-05-permission-switch-host-fix-e2e.md`.
- Immersive material docks passed in dark/light and the opaque default on Mock
  HAP `F145A78B…` (`artifacts/device-e2e/material/material/manifest.json`).
  The material's light-sensing feedback is interaction-driven and cannot be
  proven by a still frame; API 23 opaque fallback also stays Pending. See
  `2026-11-05-immersive-material-docks-e2e.md`.
- API 23 material fallback requires a physical or emulated API 23 target.
- Valid saved-session restore, expired-session recovery and logout/relaunch need
  a real account exchange and must not be inferred from Mock fixtures.
- Final-clean-HAP maximum-font and landscape layouts require controlled runs.
- Provider reconnect, real-Host long-stream cadence and session-switch
  restoration require a live Host stream.
- Current-device image-lightbox interaction still requires the target device.
- JPEG/WebP/GIF/BMP/HEIC/ICO and the full extensionless-file preview matrix
  remain outside the current deterministic fixtures.
- Large-text onboarding/login must be repeated before claiming that complete
  launch flow at maximum system font size.
- Reduced-motion task Dock can be rerun when a final-clean-HAP artifact must be
  qualified independently from the tested Mock HAP.
- The rapid-iteration notice still needs API 23, maximum-font and landscape
  runs, plus a real-account saved-session relaunch after confirmation.
- Store-showcase landscape exports were reviewed as generated images, not as
  live app landscape layouts; live landscape behavior remains Pending.
- The store review experience still requires the pending driver run in
  [`2026-11-04-store-review-demo-e2e.md`](2026-11-04-store-review-demo-e2e.md)
  on a store Release HAP, including restore, settings mutation, send failure
  and logout.
- Transmission fluency remediation (2026-11-06): the hot-path fixes
  (signature-gated live pill, O(1) turn-change signature, field-level list
  comparison with mid-list visibility, single publication pump, per-page
  journal parsing, debounced drain persistence, read/write decoupling) and
  the gateway fixes (wait-timer renewal, 60s delivery-stall watchdog,
  idle-snapshot page RPC skip, 64MiB upstream frame bound) are covered by
  model/source tests and `qa.mjs pr` run `20261106T161121Z-35121de7`.
  Device follow-up (2026-11-07): `device-ui-stream-recovery-e2e.ps1` PASSED on
  the remediation Mock HAP `CE6F3914…`
  (`artifacts/device-e2e/20261107-fluency-remediation/stream-recovery/recovery/manifest.json`)
  and on the phase-2 Mock HAP `D7D6007E…`
  (`artifacts/device-e2e/20261107-fluency-remediation-phase2/stream-recovery/recovery/`),
  covering quiet-burst, reconnect, child unavailable/retry/Back in dark/light
  and reduced motion. `device-ui-turn-change-e2e.ps1` now PASSES end to end
  after the driver-encoding fixes (commit `5d45800`: Windows PowerShell 5.1
  read BOM-less scripts as ANSI and hex-encoded mojibake for the card query;
  the card itself was always rendered): evidence
  `artifacts/device-e2e/20261107-fluency-remediation/turn-change-fixed/completed-card/`
  on Mock HAP `CCEF5B87…` (the phase-2 tree plus the in-flight running-tail
  working changes). `device-ui-stream-long-e2e.ps1` still fails for a
  pre-existing reason: the long-stream reveal freezes the JS thread
  mid-stream between callbacks — captured at paragraph 46 on the remediation
  HAP, at reveal ~5053 with steady 33ms ticks on the phase-2 HAP, and
  reproduced identically on `092cf40` and `340d97b`, both of which predate the
  remediation commits; fine-grained paint logs show every paint stage
  completing sub-millisecond, so the freeze sits in framework-side work after
  a finished paint. It belongs to the running-tail/conversation-stability
  iteration's known device-freeze investigation and must not be regressed
  against the fluency remediation.
  The audit's S1 (HarmonyOS automatic pong vs the 20s gateway deadline) and
  S2 (>32KiB continuation-frame decoding) still need a live Host stream. See
  [`2026-11-06-transmission-fluency-remediation.md`](../specs/2026-11-06-transmission-fluency-remediation.md).

- Security audit remediation device round (2026-11-07, HDC restored on HBN-AL80
  API 26, USB `33Z0224801015621`): the mock suite now runs with the
  ReduceMotion forwarding fix, so `iteration-notice-dark-launch-reduced-motion`
  records `reduceMotion: true` for the first time; secret masking, the plugin
  scrollbar edge, the sidebar lazy-list assertion, the dark Dock material and
  the composer identification all pass on device. See
  [2026-11-07-security-audit-remediation-e2e.md](2026-11-07-security-audit-remediation-e2e.md)
  for the per-finding evidence table.

- Security audit remediation (2026-11-07, no HDC access this round): the
  full-project audit (docs/research/2026-11-07-security-audit-remediation.md)
  fixed server, web, plugin and client issues under `qa.mjs pr` run
  `20261106T183242Z-5ee448b2` and fresh default/store/mock release builds, but
  the following device-visible behaviors changed and MUST be re-captured before
  any release claim (details and full list:
  [2026-11-07-security-audit-remediation-e2e.md](2026-11-07-security-audit-remediation-e2e.md)):
  - HTML preview egress lockdown (scripts keep running; authored remote assets
    load; anything a script composes is blocked) — re-capture the "HTML with
    CSS/image/script references" scene plus a remote-asset page and a >8 MiB
    binary asset page (F-H1/F-I1/F-I8).
  - ALL previously captured reduced-motion scenes are INVALID until re-captured:
    the mock suite never forwarded ReduceMotion, so those captures were
    normal-motion (F-QA1). This includes the iteration-notice reduced-motion
    row and every `-reduced-motion` capture directory.
  - Transcript/display fixes needing visual confirmation: masked credentials in
    backticks (F-I2), 阅读全文 on a tabular document (F-I3), one/two-hyphen
    table delimiters (F-I4), 4-backtick fences (F-I5), empty tool rows without
    the unsupported fallback (F-I7), mid-list streaming updates (F-J1),
    30-block plugin cards (F-J2), interrupted-turn process groups (F-J3).
  - Plugin surface: failed toggle revert (F-K1), 运行组件 search filtering
    (F-K2), install-spec edit after a pending-builds notice (F-K3).
  - Composer/origin: LAN http rejection message (F-G1), oversize attachment
    pick error (F-H3).
  - Model directory malformed-catalog error path (F-J5) and 90-second
    automation interval preservation (F-J4).
  - Large-listing/long-read flows under the new response budgets (F-H2/F-H4).

These environment-bound checks remain `Pending`; source tests and the current
API 26 portrait default-font device run are not substitutes for them.
