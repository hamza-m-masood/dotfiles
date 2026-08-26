;;; $DOOMDIR/config.el -*- lexical-binding: t; -*-

;; Place your private configuration here! Remember, you do not need to run 'doom
;; sync' after modifying this file!


;; Some functionality uses this to identify you, e.g. GPG configuration, email
;; clients, file templates and snippets. It is optional.
;; (setq user-full-name "John Doe"
;;       user-mail-address "john@doe.com")
;;; Go --- kept at the very top so a later error in this file can't skip it.

;; Emacs.app never reads ~/.zshrc, so ~/go/bin (where goimports and gopls live)
;; is absent from exec-path in GUI sessions. Set it directly: no subprocess, so
;; unlike `exec-path-from-shell' this cannot hang or fail.
(let ((gobin (expand-file-name "~/go/bin")))
  (when (file-directory-p gobin)
    (add-to-list 'exec-path gobin)
    (setenv "PATH" (concat gobin path-separator (getenv "PATH")))))

;; `gofmt-command' belongs to go-mode, not lsp-mode. Setting it inside an
;; `after! lsp-mode' block means it stays "gofmt" until lsp-mode happens to
;; load -- which is why saving reformatted the buffer but never added imports.
(setq gofmt-command "goimports")

(add-hook 'go-mode-hook
  (lambda ()
    (add-hook 'before-save-hook #'gofmt-before-save nil t)))

;; `K' -> gopls hover: struct definition + doc comment + every method on the
;; type, in a real *lsp-help* buffer (Doom pops it up selected; q quits).
;;
;; Doom's go module registers `godoc-at-point' as go-mode's :documentation
;; handler, and major-mode handlers outrank lsp-mode's (a minor mode) in
;; `+lookup''s sort, so plain `K' never reaches gopls. Bind it directly.
;;
;; A real buffer, not `lsp-ui-doc': the childframe renders unreliably on macOS
;; (stale parent-buffer text bleeding into the popup), can't be scrolled after
;; `lsp-ui-doc-glance' (it hides itself on `post-command-hook'), and Doom caps
;; it at 8 lines -- useless for a type like `http.Client'. A buffer scrolls,
;; searches, and yanks normally.
(map! :after go-mode
      :map go-mode-map
      :n "K" #'lsp-describe-thing-at-point)

(after! lsp-ui
  ;; Disable the childframe hover entirely -- same macOS rendering bug, and it
  ;; would otherwise still fire on idle. Set back to t to re-enable.
  (setq lsp-ui-doc-enable nil))

;; `gd' inside the *lsp-help* buffer that `K' opens.
;;
;; That buffer is plain rendered markdown in a `help-mode' derivative -- it
;; carries no document URI and no source positions, so a real
;; textDocument/definition request is impossible from it. Instead, take the
;; symbol at point, close the popup (returning to the Go buffer, where a
;; workspace *is* attached) and query gopls's workspace symbols by name.
(defun +lsp/help-find-symbol-at-point ()
  "Jump to the definition of the symbol at point in a *lsp-help* buffer.
Searches gopls's workspace symbols by name rather than by position, since
the help buffer has no position to send."
  (interactive)
  (let* ((raw (thing-at-point 'symbol t))
         ;; Strip a leading pointer star / ampersand: on "*Request" or
         ;; "*Client" `thing-at-point' includes the sigil, which matches no
         ;; workspace symbol.
         (sym (and raw (replace-regexp-in-string "\\`[^[:alnum:]_]+" "" raw))))
    (when (or (null sym) (string-empty-p sym))
      (user-error "No symbol at point"))
    (quit-window)
    (minibuffer-with-setup-hook
        (lambda () (insert sym))
      (call-interactively #'consult-lsp-symbols))))

(map! :after lsp-mode
      :map lsp-help-mode-map
      :nm "gd" #'+lsp/help-find-symbol-at-point)

;; Make "." fire completion immediately.
;;
;; `corfu-auto-prefix' (Doom sets 2) requires 2 chars of prefix before the
;; popup appears, but after "fmt." the prefix is empty -- so nothing happened
;; until you typed 2 more characters. `corfu-auto-trigger' is corfu's designed
;; escape hatch: a character listed here bypasses `corfu-auto-prefix'
;; entirely (see the `seq-contains-p' check in corfu-auto.el). Preferable to
;; lowering `corfu-auto-prefix' globally, which corfu warns loads Emacs on
;; every keystroke.
(after! corfu
  (setq corfu-auto-trigger "."))

(after! lsp-go
  ;; `lsp-go-library-directories' defaults to ["/usr"], which finds GOROOT on
  ;; Linux but not Homebrew/Apple Silicon, where it is
  ;; /opt/homebrew/Cellar/go/<ver>/libexec. Without this, jumping into stdlib
  ;; opens a buffer gopls isn't attached to, so `gd' there falls through Doom's
  ;; lookup chain to the etags backend -- the "Visit tags table" prompt.
  ;; Matching is a prefix test, so /opt/homebrew covers every Go version.
  ;; $GOPATH/pkg/mod is already included via
  ;; `lsp-go-library-directories-include-go-modules'.
  (setq lsp-go-library-directories ["/usr" "/opt/homebrew"]))

;; Helm charts (Kubernetes) config -- see lisp/helm-chart.el.
(load! "lisp/helm-chart")

;; Automatically answer "no" to any file watching prompts
(advice-add 'yes-or-no-p :around
  (lambda (orig-fn prompt &rest args)
    (if (string-match-p "Watching\\|watch" prompt)
        nil
      (apply orig-fn prompt args))))

;;; ---------------------------------------------------------------------

(setq projectile-project-search-path '("~/projects/"))
(setq doom-font (font-spec :family "JetBrains Mono" :size 15))

;; Wrapped: if the login shell errors or hangs, it must not abort the rest of
;; this file (that would silently revert gofmt-command to plain "gofmt").
(use-package! exec-path-from-shell
  :when (memq window-system '(mac ns))
  :config
  (with-demoted-errors "exec-path-from-shell: %S"
    (exec-path-from-shell-initialize)))

(after! lsp-mode
  (setq lsp-go-use-gofumpt nil)) ;; optional, if you don't use gofumpt

;; agent-shell: native Emacs shell for LLM agents via ACP.
;; https://github.com/xenodium/agent-shell
(use-package! agent-shell
  :commands (agent-shell
             agent-shell-toggle
             agent-shell-new-shell
             agent-shell-new-worktree-shell
             agent-shell-anthropic-start-claude-code)
  :config
  ;; Default: login-based auth, reusing the `claude` CLI's existing session
  ;; (run `claude` once outside Emacs to log in if you haven't already).
  (setq agent-shell-anthropic-authentication
        (agent-shell-anthropic-make-authentication :login t))

  ;; Upstream defaults to `display-buffer-same-window', so the shell takes over
  ;; the current window and the next `display-buffer' (opening a file from
  ;; dired, say) takes it straight back -- the shell vanishes.
  ;;
  ;; A *side* window fixes this structurally: side windows are not candidates
  ;; for `display-buffer' reuse or `get-lru-window', so a file can never be
  ;; opened over the shell. Unlike a Doom popup they stay reachable by normal
  ;; window motions -- Doom's `+popup-default-parameters' sets
  ;; `no-other-window', which would make `C-w w' skip the shell entirely.
  ;; `no-delete-other-windows' keeps `SPC w o' from closing it.
  ;; `dedicated' additionally covers the case where point is *inside* the
  ;; shell when a file opens (following a path in the agent's output): without
  ;; it, `switch-to-buffer' replaces the shell in its own window. With it, the
  ;; file is redirected to another window instead.
  (setq agent-shell-display-action
        '(display-buffer-in-side-window
          (side . right)
          (slot . 0)
          (window-width . 0.42)
          (dedicated . t)
          (window-parameters . ((no-delete-other-windows . t))))))

;; One worktree == one Doom workspace (tab), holding a dired buffer for the
;; worktree root plus the Claude shell in its side window. Files opened from
;; that dired buffer stay on the same tab, so N worktrees means N
;; self-contained tabs instead of one pile of buffers to keep straight.
(defun +agent-shell--open-worktree (worktree)
  "Switch to WORKTREE's own workspace, with dired and a Claude shell.

When the workspace already exists its window layout -- live shell
included -- is restored as-is, so revisiting never starts a second
shell for the same worktree."
  (require 'agent-shell)
  (let ((name (file-name-nondirectory (directory-file-name worktree))))
    (if (+workspace-exists-p name)
        (+workspace-switch name)
      (+workspace-switch name t)
      (dired worktree)
      (let ((default-directory worktree))
        (agent-shell-anthropic-start-claude-code)))))

;; Deliberately built from primitives (`substring', `string=') rather than the
;; `string-remove-prefix'/`string-empty-p' niceties: those live in subr-x, and
;; this runs before `require'ing agent-shell pulls subr-x in.
(defun +agent-shell--worktrees ()
  "Return an alist of (NAME . PATH) for this repository's git worktrees.
NAME is the worktree's directory name; the main worktree comes first."
  (let (worktrees)
    (dolist (line (split-string
                   (shell-command-to-string "git worktree list --porcelain 2>/dev/null")
                   "\n" t))
      (when (string-prefix-p "worktree " line)
        (let ((path (substring line (length "worktree "))))
          (push (cons (file-name-nondirectory (directory-file-name path)) path)
                worktrees))))
    (nreverse worktrees)))

(defun +agent-shell--git-repo-root ()
  "Return the current git repository's root, or nil outside one."
  (let ((root (car (split-string
                    (shell-command-to-string "git rev-parse --show-toplevel 2>/dev/null")
                    "\n" t))))
    (and root (file-directory-p root) root)))

(defun +agent-shell--create-worktree (name)
  "Create a git worktree called NAME, then open it.

Placed under the repo's .agent-shell/worktrees/ via
`agent-shell--dot-subdir', matching where `agent-shell' puts its own
worktrees (and inheriting its one-time .gitignore courtesy). Git names
the new branch after NAME."
  (let* ((default-directory (or (+agent-shell--git-repo-root)
                                (user-error "Not in a git repository")))
         (path (expand-file-name name (agent-shell--dot-subdir "worktrees"))))
    (when (file-exists-p path)
      (user-error "Worktree directory already exists: %s" path))
    (let ((output (shell-command-to-string
                   (format "git worktree add %s 2>&1" (shell-quote-argument path)))))
      (unless (file-directory-p path)
        (user-error "Failed to create worktree: %s" output)))
    (+agent-shell--open-worktree path)))

(defun +agent-shell/worktree-shell ()
  "Open a git worktree in its own workspace, with dired and a Claude shell.

Completes over the repo's existing worktrees. Selecting one reopens its
view -- the way back in after restarting Emacs, since a shell's
subprocess cannot be restored from a saved session. Typing a name that
is not in the list instead creates a new worktree (and branch) by that
name; submitting an empty prompt picks a random name, as upstream's
`agent-shell-new-worktree-shell' does."
  (interactive)
  ;; `agent-shell-new-worktree-shell' autoloads from agent-shell-worktree.el,
  ;; which only `declare-function's the `agent-shell--dot-subdir' it calls (a
  ;; real `require' would be circular -- agent-shell.el requires the worktree
  ;; file). Loading either alone therefore leaves that helper void, so pull in
  ;; agent-shell.el explicitly first.
  (require 'agent-shell)
  (let ((worktrees (+agent-shell--worktrees)))
    (unless worktrees
      (user-error "Not in a git repository"))
    (let ((choice (completing-read "Worktree (unused name creates one): "
                                   (mapcar #'car worktrees) nil nil)))
      (if-let* ((existing (cdr (assoc choice worktrees))))
          (+agent-shell--open-worktree existing)
        (+agent-shell--create-worktree
         (if (string= choice "")
             (agent-shell-worktree--generate-name)
           choice))))))

(map! :leader :desc "Claude agent shell" "o a" #'agent-shell-anthropic-start-claude-code)
(map! :leader :desc "Worktree + Claude agent shell" "o w" #'+agent-shell/worktree-shell)

(use-package! nyan-mode
  :config
  (nyan-mode 1))

(use-package! org-super-agenda
  :after org-agenda
  :init
  (setq org-super-agenda-groups '((:name "Today"
                                         :time-grid t
                                         :scheduled today)
                                  (:name "Due today"
                                         :deadline today)
                                  (:name "Important"
                                         :priority "A")
                                  (:name "overdue"
                                         :deadline past)
                                  (:name "Due soon"
                                         :deadline future)
                                  (:name "Big Outcomes"
                                         :tag "bo")))
  :config
  (org-super-agenda-mode)
   )
(after! org
  (map! :map org-mode-map
        :n "M-j" #'org-metadown
        :n "M-k" #'org-metaup))

;; Doom only enables the (navigation insert textobjects additional calendar)
;; evil-org key-themes, which excludes the "todo" theme — so `t'/`T' in normal
;; state fall back to plain evil's `t' (evil-snipe till-char) instead of
;; `org-todo'. Add it back.
(after! evil-org
  (setq evil-org-key-theme '(navigation insert textobjects additional calendar todo))
  (evil-org-set-key-theme))

(after! org
  ;; Where the agenda looks for files. Keep this block ABOVE the orgcal block
  ;; below: `after!' bodies run in registration order, so a `setq' here after
  ;; orgcal's `add-to-list' would discard the calendar entry.
  (setq org-agenda-files '("~/org"))

  ;; When a TODO is set to a done state, record a timestamp.
  (setq org-log-done 'time)

  ;; RET on a link follows it.
  (setq org-return-follows-link t)

  ;; Nicer indentation.
  (add-hook 'org-mode-hook #'org-indent-mode)

  ;; Doom's default "t" template inserts a literal "[ ]" in the headline,
  ;; which looks like a checkbox but isn't one (checkboxes only work inside
  ;; plain list items) — `t'/`org-todo' and `org-toggle-checkbox' both no-op
  ;; on it. Use a real TODO keyword so cycling, agenda, and org-log-done work.
  (setq org-capture-templates
        (cons '("t" "Personal todo" entry
                (file+headline +org-capture-todo-file "Inbox")
                "* TODO %?\n%i\n%a" :prepend t)
              (assoc-delete-all "t" org-capture-templates))))

;;; Outlook calendar -> org (read-only)
;; `orgcal' (scripts/orgcal.swift) exports macOS Calendar, which holds the
;; Exchange account, into ~/org/calendar.org. A launchd agent refreshes it
;; every 15 minutes; this just makes the file visible to the agenda and
;; provides an on-demand resync.

(defvar +orgcal-file nil
  "Org file generated from the macOS Calendar store. Never edit by hand.
Resolved from `org-directory', which is set further down this file.")

(defvar +orgcal-launchd-label "com.hamzamasood.orgcal"
  "Label of the launchd agent that runs the `orgcal' exporter.")

(defvar +orgcal-log-file (expand-file-name "~/.local/state/orgcal.log")
  "Where the launchd agent writes its output.")

(after! org
  (setq +orgcal-file (expand-file-name "calendar.org" org-directory))
  (when (file-exists-p +orgcal-file)
    (add-to-list 'org-agenda-files +orgcal-file)))

(defun +orgcal--reload-buffer ()
  "Drop a stale visiting buffer so the agenda re-reads from disk."
  (when-let* ((buf (find-buffer-visiting +orgcal-file)))
    (with-current-buffer buf
      (unless (buffer-modified-p) (revert-buffer t t t)))))

(defun +orgcal--await (mtime tries quiet)
  "Wait for the export to land, then reload. MTIME is the pre-sync mtime."
  (cond
   ((not (equal mtime (file-attribute-modification-time
                       (file-attributes +orgcal-file))))
    (+orgcal--reload-buffer)
    (unless quiet (message "orgcal: calendar synced")))
   ((< tries 50)
    (run-at-time 0.3 nil #'+orgcal--await mtime (1+ tries) quiet))
   (t (message "orgcal: sync timed out — see %s" +orgcal-log-file))))

(defun +orgcal-sync (&optional quiet)
  "Refresh `+orgcal-file' from the macOS Calendar store, asynchronously.
Unless QUIET, report the result once the export lands.

The work is delegated to the launchd agent rather than run directly:
macOS attributes calendar access to the responsible process, and
Emacs.app holds no Calendars grant, whereas the launchd job does."
  (interactive)
  ;; Reachable via `SPC o c' before org has loaded, in which case the file
  ;; path has not been resolved yet.
  (unless +orgcal-file
    (setq +orgcal-file (expand-file-name "calendar.org" org-directory)))
  (let ((mtime (file-attribute-modification-time
                (file-attributes +orgcal-file)))
        (service (format "gui/%d/%s" (user-uid) +orgcal-launchd-label)))
    (if (/= 0 (call-process "/bin/launchctl" nil nil nil "kickstart" "-k" service))
        (message "orgcal: launchctl could not start %s — is the agent loaded?"
                 +orgcal-launchd-label)
      (+orgcal--await mtime 0 quiet))))

;; Freshen the export whenever the agenda is opened.
(advice-add 'org-agenda :before (lambda (&rest _) (+orgcal-sync t)))

(map! :leader :desc "Sync Outlook calendar" "o c" #'+orgcal-sync)

;; Doom exposes five (optional) variables for controlling fonts in Doom:
;;
;; - `doom-font' -- the primary font to use
;; - `doom-variable-pitch-font' -- a non-monospace font (where applicable)
;; - `doom-big-font' -- used for `doom-big-font-mode'; use this for
;;   presentations or streaming.
;; - `doom-symbol-font' -- for symbols
;; - `doom-serif-font' -- for the `fixed-pitch-serif' face
;;
;; See 'C-h v doom-font' for documentation and more examples of what they
;; accept. For example:
;;
;;(setq doom-font (font-spec :family "Fira Code" :size 12 :weight 'semi-light)
;;      doom-variable-pitch-font (font-spec :family "Fira Sans" :size 13))
;;
;; If you or Emacs can't find your font, use 'M-x describe-font' to look them
;; up, `M-x eval-region' to execute elisp code, and 'M-x doom/reload-font' to
;; refresh your font settings. If Emacs still can't find your font, it likely
;; wasn't installed correctly. Font issues are rarely Doom issues!

;; There are two ways to load a theme. Both assume the theme is installed and
;; available. You can either set `doom-theme' or manually load a theme with the
;; `load-theme' function. This is the default:
(setq doom-theme 'doom-one)

;; Dashboard welcome banner (from pearcidar/mydotfiles), styled like
;; https://xenodium.com/emacs-a-welcoming-experiment/ -- just the image and a
;; greeting, none of Doom's menu/footer/package-count widgets.
(setq fancy-splash-image (expand-file-name "banners/emacs.png" doom-user-dir))

(defun +dashboard-widget-welcome-message ()
  ;; Centered the same way `+dashboard-widget-banner' centers the image: a
  ;; `display' :align-to property, recomputed by Emacs on every redisplay.
  ;; Literal space padding (the first version of this) goes stale the moment
  ;; the frame is resized, since it's baked in as fixed characters at the
  ;; time the widget runs rather than recalculated live.
  ;; `+dashboard-strlen' (not `string-width'): it measures actual pixel width
  ;; via `string-pixel-width', which accounts for the :height bump below.
  ;; `string-width' only counts columns at the default face size, so it would
  ;; under-measure the enlarged text and throw the centering off.
  (let* ((text (propertize "Welcome to Emacs!"
                           'face '(:height 1.4 :inherit +dashboard-menu-title)))
         (prefix `(space :align-to (- center ,(/ (+dashboard-strlen text) 2)))))
    (insert (propertize " " 'display prefix))
    (insert text)
    (insert "\n")))

(setq +dashboard-functions '(+dashboard-widget-banner +dashboard-widget-welcome-message))

;; The blog's version hides the mode-line on its welcome buffer too.
;; `after-change-major-mode-hook' (appended, so it runs last) rather than
;; `+dashboard-mode-hook': doom-modeline installs its format via the same
;; mode-hook machinery, and since `add-hook' prepends by default, that install
;; was running *after* this override and clobbering it back.
(add-hook 'after-change-major-mode-hook
          (lambda () (when (eq major-mode '+dashboard-mode)
                  (setq-local mode-line-format nil)))
          100)

;; This determines the style of line numbers in effect. If set to `nil', line
;; numbers are disabled. For relative line numbers, set this to `relative'.
(setq display-line-numbers-type t)

;; If you use `org' and don't want your org files in the default location below,
;; change `org-directory'. It must be set before org loads!
(setq org-directory "~/org/")


;; Whenever you reconfigure a package, make sure to wrap your config in an
;; `with-eval-after-load' block, otherwise Doom's defaults may override your
;; settings. E.g.
;;
;;   (with-eval-after-load 'PACKAGE
;;     (setq x y))
;;
;; The exceptions to this rule:
;;
;;   - Setting file/directory variables (like `org-directory')
;;   - Setting variables which explicitly tell you to set them before their
;;     package is loaded (see 'C-h v VARIABLE' to look them up).
;;   - Setting doom variables (which start with 'doom-' or '+').
;;
;; Here are some additional functions/macros that will help you configure Doom.
;;
;; - `load!' for loading external *.el files relative to this one
;; - `add-load-path!' for adding directories to the `load-path', relative to
;;   this file. Emacs searches the `load-path' when you load packages with
;;   `require' or `use-package'.
;; - `map!' for binding new keys
;;
;; To get information about any of these functions/macros, move the cursor over
;; the highlighted symbol at press 'K' (non-evil users must press 'C-c c k').
;; This will open documentation for it, including demos of how they are used.
;; Alternatively, use `C-h o' to look up a symbol (functions, variables, faces,
;; etc).
;;
;; You can also try 'gd' (or 'C-c c d') to jump to their definition and see how
;; they are implemented.
