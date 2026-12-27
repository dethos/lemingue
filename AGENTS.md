# AGENTS.md

Working notes for AI coding agents on this project. Keep this file current when
decisions change.

## Requirements

- Lemingue is a native Lemmy client for Ubuntu Touch.
- Fast and native, with a low memory footprint.
- Keep it simple and practical: solve the current step, do not add speculative
  features, options, or abstractions.
- Follow Ubuntu Touch design guidelines and use the Lomiri toolkit.
- Reuse native/Ubuntu Touch facilities instead of reimplementing them.
- On launch: if one or more accounts are saved, open the default account view;
  otherwise show onboarding (enter an instance, or pick from the popular
  instance list, then log in).

## Stack

- QML (Qt 5.15) + `Lomiri.Components 1.3` for the UI.
- JavaScript for non-UI logic. No Python or C++ runtime unless a concrete
  feature cannot be done otherwise; ask before adding one.
- CMake + Clickable, builder `pure-qml-cmake`.
- Lemmy HTTP API v3 (JSON over HTTPS). Lemmy 1.0 still serves v3 through a
  compatibility wrapper.
- Accounts are `{ instance, username, token }`, persisted as JSON in
  `Qt.labs.settings`; the default account is an index into that list. Home's
  **Accounts** action opens `qml/pages/AccountsPage.qml` to switch accounts,
  add another or remove one; switching resets to the selected account's home.
  `qml/core/accounts.js` owns the add/remove index logic.
- Login uses `POST /api/v3/user/login`. Only the JWT is stored, never the
  password.
- The home feed uses `GET /api/v3/post/list?type_=Subscribed&sort=Hot&limit=20`
  with `Authorization: Bearer <jwt>` (Lemmy 0.19+). The response's `next_page`
  is passed back as `page_cursor` to load more. Votes use
  `POST /api/v3/post/like` with `{ post_id, score }`.
- Comments use `GET /api/v3/comment/list?post_id=…&type_=All&sort=Top&limit=100&max_depth=8`
  (`type_=All` is required for federated comments).
  Lemmy returns a flat list; `qml/core/comments.js` builds the tree from
  `comment.path` and flattens it depth-first with siblings ordered by score
  (one Top view for now). Comment votes use `POST /api/v3/comment/like` with
  `{ comment_id, score }`. New comments use `POST /api/v3/comment` with
  `{ post_id, content, parent_id? }`; the page inserts the returned view and
  rebuilds the thread locally.
- Community search uses `GET /api/v3/search?q=…&type_=Communities&sort=TopAll&limit=20`;
  an empty search lists `GET /api/v3/community/list?type_=Subscribed&sort=TopAll&limit=50`.
  Subscribe/unsubscribe uses `POST /api/v3/community/follow` with
  `{ community_id, follow }`. Lemmy reports `Subscribed`, `NotSubscribed`, or
  `Pending` in `community_view.subscribed`; `qml/core/communities.js` maps it.
  Pending subscriptions are shown but not cancellable yet.
- New posts use `POST /api/v3/post` with `{ community_id, name, url?, body? }`.
  The submit screen lists the account's subscribed communities and supports
  text or link posts (one per submit).
- Community previews use `GET /api/v3/community?id=…` for the sidebar
  (`community.description`, `moderators`, subscriber/post counts, subscription
  state) and `GET /api/v3/post/list?community_id=…&sort=Hot&limit=20` for its
  posts; both post lists page with `page_cursor` / `next_page`.
  Feed and search rows open the preview; the shared row is
  `qml/components/PostListItem.qml`.
- The inbox merges replies (`GET /api/v3/user/replies?sort=New&limit=50&unread_only=false`),
  mentions (`GET /api/v3/user/mention?sort=New&limit=50&unread_only=false`) and
  private messages (`GET /api/v3/private_message/list?limit=50&unread_only=false`).
  `qml/core/inbox.js` maps and sorts them newest first. Mark-read uses
  `POST /api/v3/comment/mark_as_read` (`comment_reply_id`),
  `POST /api/v3/user/mention/mark_as_read` (`person_mention_id`) or
  `POST /api/v3/private_message/mark_as_read` (`private_message_id`), all with
  `{ read }`. Replies and mentions open the post comments focused on that
  comment when it is in the loaded page; private messages stay in the list. Inline replies use
  `POST /api/v3/comment` for comments and `POST /api/v3/private_message` with
  `{ recipient_id, content }` for private messages. Inbox rows keep every item
  visible and mark unread ones with a dot and a tinted background.
- User profiles use `GET /api/v3/user?username=…&sort=New&limit=50`, which
  returns `person_view`, recent `posts` and `comments`; `qml/core/users.js`
  merges the activity newest first. Profiles open from post, comment and inbox
  author links (`ProfilePage.qml`), show the person details, and link activity
  rows back to posts/comments. Paging is a single-page shortcut for now.
- Article links open in the system browser until an in-app post view exists.
- Session tokens stay in the app's AppArmor-confined settings, out of logs and
  URLs, and are removed on sign-out. UT has no Secret Service/keyring for
  confined apps, so there is nothing stronger to use today.
- Remote instances must use HTTPS; plain HTTP is only allowed for loopback
  development so a token is never sent unencrypted over the network.
- Do not add token encryption with a key bundled in the app: the key ships with
  the click and gives no protection. Revisit when UT exposes a keyring.

## Rules

- Use Lomiri components (`MainView`, `Page`, `PageHeader`, `ListItem`, ...)
  for UI. Do not introduce QtQuick.Controls or third-party UI kits.
- Do not add dependencies or new runtimes without explicit approval.
- Keep non-UI logic (network, storage, formatting) in plain JS modules, not
  inside QML pages, so it stays testable.
- Render post, comment and community-description Markdown with Qt's native
  `Text.MarkdownText` through `MarkdownLabel`; do not add a Markdown library.
  Feed rows use a plain-text preview to keep the list fast.
- Add a small Node test (`node --test`) for non-trivial logic; QML-only changes
  need a manual check on a device or `clickable desktop`.
- Keep changes small and reviewable. Work one step at a time.
- Never commit build artifacts (`build/`, `.clickable/`, `*.click`) or secrets.
- Update `README.md` when build, packaging, or run instructions change.

## Performance guardrails

- Prefer `ListView` with lightweight delegates over `Repeater` for long lists.
- Do not load full-size images into memory when a thumbnail will do.
- No WebView, no bundled web framework.

## Commands

```sh
clickable            # build + install on the connected device
clickable launch     # start the app
clickable logs       # follow app output
clickable desktop    # run on the desktop for quick iteration
clickable build      # build only

npm ci               # install dev tooling (ESLint)
npm test             # Node tests for qml/core
npm run lint         # ESLint for JS
npm run lint:qml     # qmllint for QML
npm run lint:all     # both linters
npm run audit        # dependency vulnerability audit
```
