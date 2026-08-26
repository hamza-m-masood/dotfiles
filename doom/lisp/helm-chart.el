;;; lisp/helm-chart.el -*- lexical-binding: t; -*-

;;; Helm charts (Kubernetes) -- equivalent of LazyVim's `lang.helm' extra.
;;; NOTE: nothing to do with the Emacs `helm' completion framework.
;;;
;;; Everything here hangs off shared yaml hooks, so every entry point is gated
;;; on `+helm-chart-buffer-p'. Plain YAML -- values.yaml, Chart.yaml, CI
;;; configs, anything outside a chart -- must behave exactly as it did before.

(defconst +helm-chart-file-regexp "/templates/.*\\.\\(ya?ml\\|tpl\\)\\'"
  "Files inside a chart's templates/ directory: YAML plus Go templating.
Chart.yaml and values.yaml are deliberately excluded -- they are plain YAML.
This is the same split vim-helm uses, which is what LazyVim's extra relies on.")

(defun +helm-chart-buffer-p ()
  "Non-nil if this buffer visits a file in a chart's templates/ directory.
The single gate for every hook below, so nothing here can leak into ordinary
YAML buffers."
  (and buffer-file-name
       (string-match-p +helm-chart-file-regexp buffer-file-name)
       t))

;; Doom truncates long lines everywhere (`truncate-lines' is t by default) but
;; also puts `visual-line-mode' on `text-mode-hook' for prose. `yaml-mode' is
;; derived from `text-mode', so it inherits soft wrapping by accident -- which
;; is miserable for long `{{ toYaml ... | nindent 8 }}' lines. Opt chart
;; templates back out; prose modes and plain YAML are left alone.
;; Parent hooks run before the derived mode's own, so this wins.
(add-hook 'yaml-mode-hook
          (defun +helm-chart-disable-line-wrap-h ()
            (when (+helm-chart-buffer-p)
              (visual-line-mode -1)
              ;; `visual-line-mode' cleared `truncate-lines' on the way in and
              ;; restores the global value on the way out; be explicit anyway.
              (setq-local truncate-lines t))))

;; yaml-mode only claims .yaml/.yml/.eyaml/.raml, so a chart's _helpers.tpl
;; lands in fundamental-mode and every hook below silently skips it. Point the
;; whole templates/ directory at yaml-mode; `set-auto-mode' matches entries
;; containing a slash against the full path, so the regexp works unchanged.
(add-to-list 'auto-mode-alist (cons +helm-chart-file-regexp #'yaml-mode))

(after! lsp-mode
  ;; lsp-mode ships a helm-ls client (lsp-kubernetes-helm.el) that activates on
  ;; the "helm-ls" language id, but nothing maps to that id out of the box.
  ;; `lsp-buffer-language--configured-id' returns the FIRST match and tests
  ;; string keys against the file path, so this must come before the generic
  ;; ("\\ya?ml$" . "yaml") entry -- `add-to-list' prepends, which is what we want.
  (add-to-list 'lsp-language-id-configuration
               (cons +helm-chart-file-regexp "helm-ls")))

(after! lsp-kubernetes-helm
  ;; helm-ls shells out to yaml-language-server for Kubernetes schema
  ;; validation. It defaults to enabled;;turn it on only when the binary is
  ;; actually present so a missing one can't wedge the server.
  (setq lsp-kubernetes-helm-yaml-ls-enable
        (and (executable-find lsp-kubernetes-helm-yaml-ls-server-path) t)))

;; Doom only wires lsp! into yaml buffers under the +lsp flag, which would
;; start a server for *every* yaml file. Start one just for chart templates.
(add-hook 'yaml-mode-local-vars-hook
          (defun +helm-chart-lsp-maybe-h ()
            (when (+helm-chart-buffer-p)
              (lsp!)
              (+helm-chart-chain-checker-h))))

;; Go template delimiters aren't valid YAML, so yaml-mode renders "{{- if }}"
;; as broken structure. Fontify the actions ourselves instead. LazyVim gets
;; this from the treesitter `gotmpl' grammar (vim-helm sets ft=helm, which
;; nvim-treesitter maps to that parser); matching it in Emacs would need
;; :tools tree-sitter *plus* a hand-written yaml/gotmpl `treesit-range-rules',
;; so these font-lock rules approximate the same token classes instead.

(defconst +helm-chart--action-re "{{[^{}]*}}"
  "One Go template action, e.g. \"{{- .Values.x | quote }}\".
Braces are excluded rather than matched non-greedily so that two actions on
one line stay separate; a literal brace inside an action is vanishingly rare.")

(defconst +helm-chart--comment-re
  "{{-?[[:space:]]*/\\*\\(?:[^*]\\|\\*+[^*/]\\)*\\*+/[[:space:]]*-?}}"
  "A Go template comment, \"{{/* ... */}}\".  May span lines.")

(defun +helm-chart--in-action (regexp &rest highlights)
  "Build a font-lock anchored highlighter for REGEXP within one action.
The PRE-MATCH-FORM rewinds point to the start of the action that the outer
matcher just found and returns its end as the search limit.  This is safe to
chain: `font-lock-fontify-anchored-keywords' wraps the inner search in
`save-match-data', so every highlighter still sees the outer action's bounds."
  `(,regexp (progn (goto-char (match-beginning 0)) (match-end 0)) nil ,@highlights))

(defconst +helm-chart-font-lock-keywords
  ;; Ordered least- to most-specific: font-lock applies a keyword's highlights
  ;; left to right and each overrides the last, so a bare word is coloured as a
  ;; function first and `if' is then repainted as a keyword; strings come near
  ;; the end so nothing inside them keeps a stray colour, and the delimiters
  ;; are painted last.
  `((,+helm-chart--action-re
     ;; Neutralise yaml-mode's reading of the action, then colour it token by
     ;; token. Without this the leftover characters keep yaml's fontification.
     (0 'default t)
     ;; A bare word (not preceded by "." or "$") is a function: include, quote,
     ;; nindent, eq, default, toYaml...  Too open-ended to enumerate.
     ,(+helm-chart--in-action "[^.$[:alnum:]_]\\([a-zA-Z_][a-zA-Z0-9_]*\\)"
                              '(1 'font-lock-function-call-face t))
     ;; Field access: .Values.image.tag, and the bare "." root context.
     ,(+helm-chart--in-action "\\.\\(?:[a-zA-Z_][a-zA-Z0-9_]*\\)?"
                              '(0 'font-lock-property-use-face t))
     ;; Template variables: $, $name, $ (range assignments).
     ,(+helm-chart--in-action "\\$\\(?:[a-zA-Z_][a-zA-Z0-9_]*\\)?"
                              '(0 'font-lock-variable-name-face t))
     ,(+helm-chart--in-action
       (concat "\\_<" (regexp-opt '("if" "else" "end" "range" "with" "define"
                                    "template" "block" "break" "continue"))
               "\\_>")
       '(0 'font-lock-keyword-face t))
     ,(+helm-chart--in-action
       (concat "\\_<" (regexp-opt '("true" "false" "nil")) "\\_>")
       '(0 'font-lock-constant-face t))
     ;; After the field rule, so the "." of 1.5 is repainted as part of the
     ;; number rather than left looking like a field access.
     ,(+helm-chart--in-action "[^.$[:alnum:]_]\\([0-9]+\\(?:\\.[0-9]+\\)?\\)"
                              '(1 'font-lock-number-face t))
     ,(+helm-chart--in-action "|\\|:=" '(0 'font-lock-operator-face t))
     ,(+helm-chart--in-action "[(),]" '(0 'font-lock-punctuation-face t))
     ,(+helm-chart--in-action "\"\\(?:[^\"\\\\]\\|\\\\.\\)*\"\\|`[^`]*`"
                              '(0 'font-lock-string-face t))
     ,(+helm-chart--in-action "{{-?\\|-?}}" '(0 'font-lock-bracket-face t)))
    ;; Last, so a comment's body wins over anything the action rule painted.
    (,+helm-chart--comment-re (0 'font-lock-comment-face t)))
  "Font-lock rules approximating the treesitter `gotmpl' token classes.")

(add-hook 'yaml-mode-hook
          (defun +helm-chart-fontify-h ()
            (when (+helm-chart-buffer-p)
              (font-lock-add-keywords nil +helm-chart-font-lock-keywords 'append)
              ;; Actions and {{/* */}} comments can straddle lines; without this
              ;; an edit only refontifies the line it touched.
              (setq-local font-lock-multiline t)
              (setq-local show-paren-data-function
                          #'+helm-chart-show-paren-data)
              (add-hook 'post-command-hook
                        #'+helm-chart-update-block-highlight nil 'local)
              ;; A chart template is NOT valid YAML -- "{{- if ... -}}" on line 1
              ;; makes yamllint report `expected the node content, but found "-"'.
              ;; LazyVim dodges this by giving templates their own `helm'
              ;; filetype so YAML tooling never sees them; we stay in yaml-mode,
              ;; so switch the YAML checkers off explicitly instead. helm-lint
              ;; (which understands templating) still runs.
              ;; `bound-and-true-p': flycheck is deferred, so this hook can run
              ;; before flycheck.el has defined the variable. Reading it
              ;; unguarded raises void-variable, which aborts the rest of
              ;; `yaml-mode-hook' -- silently taking the line-wrap and any
              ;; later hook down with it.
              (setq-local flycheck-disabled-checkers
                          (append (bound-and-true-p flycheck-disabled-checkers)
                                  '(yaml-yamllint yaml-jsyaml
                                    yaml-actionlint yaml-ruby))))))

(defun +helm-chart-root (&optional dir)
  "Return the Helm chart root (nearest ancestor holding Chart.yaml), or nil."
  (when-let* ((start (or dir
                         (and buffer-file-name
                              (file-name-directory buffer-file-name)))))
    (locate-dominating-file start "Chart.yaml")))

;;;; Matching {{if}}/{{end}}
;;
;; helm-ls advertises no diagnostics (verified against its `initialize'
;; response: completion/hover/definition/references/documentSymbol only), so an
;; unterminated block is silently accepted. `show-paren-mode' can be taught to
;; match the keywords, which surfaces the problem while typing. Doom already
;; relies on show-paren here -- it disables smartparens' overlays as "too
;; distracting" -- so overriding `show-paren-data-function' is the right seam.

;; `+helm-chart--action-re' is shared with the font-lock rules above.
(defconst +helm-chart--open-re
  "\\`{{-?[ \t]*\\(if\\|range\\|with\\|define\\|block\\)\\_>"
  "Actions opening a block that must be closed by {{end}}.")
(defconst +helm-chart--close-re "\\`{{-?[ \t]*end\\_>")

(defun +helm-chart--actions ()
  "Return (BEG END KIND) for each template action; KIND is open, close or nil."
  (save-excursion
    (goto-char (point-min))
    (let (acc)
      (while (re-search-forward +helm-chart--action-re nil t)
        (let ((txt (match-string-no-properties 0)))
          (push (list (match-beginning 0) (match-end 0)
                      (cond ((string-match-p +helm-chart--open-re txt) 'open)
                            ((string-match-p +helm-chart--close-re txt) 'close)))
                acc)))
      (nreverse acc))))

(defun +helm-chart--match (actions cur)
  "Find the action in ACTIONS matching CUR, honouring nesting. Nil if unmatched."
  (let* ((kind (nth 2 cur))
         (pos (seq-position actions cur))
         (rest (if (eq kind 'open)
                   (nthcdr (1+ pos) actions)
                 (reverse (seq-take actions pos))))
         (depth 1))
    (seq-find (lambda (a)
                (pcase (nth 2 a)
                  ('nil nil)
                  ((pred (eq kind)) (setq depth (1+ depth)) nil)
                  (_ (setq depth (1- depth)) (zerop depth))))
              rest)))

(defun +helm-chart-show-paren-data ()
  "`show-paren-data-function' that also pairs {{if}}...{{end}}.
Falls back to the default for ordinary brackets."
  (let* ((actions (+helm-chart--actions))
         (cur (seq-find (lambda (a) (and (>= (point) (nth 0 a))
                                         (<= (point) (nth 1 a))))
                        actions)))
    (if (and cur (nth 2 cur))
        (let ((other (+helm-chart--match actions cur)))
          ;; 5th element non-nil renders as a mismatch face -- an unclosed
          ;; {{if}} lights up rather than looking fine.
          (list (nth 0 cur) (nth 1 cur)
                (and other (nth 0 other))
                (and other (nth 1 other))
                (null other)))
      (show-paren--default))))

;;;; Emphasising the enclosing {{if}}...{{end}}
;;
;; show-paren above only fires when point is ON one of the two actions. This is
;; the other half of what vim-matchup gives LazyVim: while point is anywhere
;; INSIDE a block, its opening keyword, any {{else}} branches and its {{end}}
;; are emphasised, so it stays obvious which conditional you are editing in.

(defface +helm-chart-block-face
  '((t :inherit (bold region)))
  "Face for the block keywords enclosing point in a chart template.
Inherits `region' for its background rather than `show-paren-match' or
`highlight', which also set a foreground -- that would overwrite the keyword
colour the font-lock rules just applied, and the point here is to add emphasis
on top of it, not replace it.")

(defconst +helm-chart--mid-re "\\`{{-?[ \t]*else\\_>"
  "Actions continuing a block rather than opening or closing one.")

(defvar-local +helm-chart--actions-cache nil
  "Cons of (MODIFIED-TICK . ACTIONS) so plain motion doesn't rescan the buffer.")

(defun +helm-chart--actions-cached ()
  "Like `+helm-chart--actions', but only rescan when the buffer has changed.
This runs from `post-command-hook', so it has to be cheap when idle."
  (let ((tick (buffer-chars-modified-tick)))
    (unless (eq (car +helm-chart--actions-cache) tick)
      (setq +helm-chart--actions-cache (cons tick (+helm-chart--actions))))
    (cdr +helm-chart--actions-cache)))

(defun +helm-chart--enclosing-block (actions pos)
  "Return the actions of the innermost block in ACTIONS containing POS.
That is its opening action, any {{else}} branches, and its {{end}}."
  (let (stack result)
    (dolist (a actions)
      (unless result
        (pcase (nth 2 a)
          ('open (push (list a) stack))
          ('close
           (when-let* ((frame (and stack (nreverse (pop stack))))
                       (open (car frame)))
             ;; A block always closes before its parent does, so the first pair
             ;; to close around POS is the innermost one enclosing it.
             (when (and (<= (nth 0 open) pos) (<= pos (nth 1 a)))
               (setq result (append frame (list a))))))
          (_
           (when (and stack
                      (string-match-p
                       +helm-chart--mid-re
                       (buffer-substring-no-properties (nth 0 a) (nth 1 a))))
             (push a (car stack)))))))
    result))

(defun +helm-chart--keyword-bounds (action)
  "Return (BEG . END) bounding ACTION's leading keyword, or nil.
Only the keyword is emphasised -- lighting up the whole of a long
\"{{- if and (eq .Values.mode \\\"ha\\\") ... }}\" would be shouty."
  (save-excursion
    (goto-char (nth 0 action))
    (when (looking-at "{{-?[ \t]*\\([a-z]+\\)")
      (cons (match-beginning 1) (match-end 1)))))

(defvar-local +helm-chart--block-overlays nil)
(defvar-local +helm-chart--block-last nil)

(defun +helm-chart-update-block-highlight ()
  "Emphasise the block keywords surrounding point.  For `post-command-hook'."
  (let ((block (+helm-chart--enclosing-block (+helm-chart--actions-cached)
                                             (point))))
    ;; Tearing down and rebuilding the overlays after every command would
    ;; flicker; the enclosing block only changes now and then.
    (unless (equal block +helm-chart--block-last)
      (setq +helm-chart--block-last block)
      (mapc #'delete-overlay +helm-chart--block-overlays)
      (setq +helm-chart--block-overlays nil)
      (dolist (a block)
        (when-let* ((bounds (+helm-chart--keyword-bounds a))
                    (ov (make-overlay (car bounds) (cdr bounds))))
          (overlay-put ov 'face '+helm-chart-block-face)
          (push ov +helm-chart--block-overlays))))))

;;;; yamllint config discovery
;;
;; `flycheck-yamllintrc' only searches ancestors for ".yamllint",
;; ".yamllint.yaml" and ".yamllint.yml". Projects that keep their yamllint
;; config elsewhere (e.g. camunda-platform-helm's CI passes
;; "-c .github/config/yamllint.yaml" explicitly) never have it found, so
;; flycheck falls back to yamllint's strict built-in defaults -- which is how
;; a large plain values.yaml racks up 1000+ spurious errors and trips
;; `flycheck-checker-error-threshold'. `flycheck-locate-config-file-ancestor-\
;; directories' accepts a name containing slashes (it is just joined onto
;; each ancestor directory in turn), so appending this candidate is enough;
;; it is a no-op for every project that doesn't happen to have this exact
;; path.
(after! flycheck
  (add-to-list 'flycheck-yamllintrc ".github/config/yamllint.yaml" 'append))

;;;; helm lint as a flycheck checker
;;
;; The actual error reporting helm-ls doesn't provide.
(after! flycheck
  (flycheck-define-checker helm-lint
    "A Helm chart checker using `helm lint'."
    :command ("helm" "lint"
              (eval (file-name-nondirectory
                     (directory-file-name (+helm-chart-root)))))
    ;; helm prints "<chartname>/templates/x.yaml" -- relative to the chart's
    ;; PARENT, no matter which directory helm itself is run from. Run there so
    ;; flycheck resolves the path to the buffer being edited.
    :working-directory (lambda (_)
                         (when-let* ((root (+helm-chart-root)))
                           (file-name-directory (directory-file-name root))))
    :error-patterns
    ;; Located: "[ERROR] templates/: parse error at (chart/templates/x.yaml:79): unexpected EOF"
    ((error line-start "[ERROR] " (zero-or-more (not (any ":"))) ": "
            (zero-or-more nonl) " at (" (file-name) ":" line "): " (message) line-end)
     (warning line-start "[WARNING] " (zero-or-more (not (any ":"))) ": "
              (zero-or-more nonl) " at (" (file-name) ":" line "): " (message) line-end)
     ;; Unlocated: "[ERROR] Chart.yaml: version is required"
     (error line-start "[ERROR] " (file-name (one-or-more (not (any ": ")))) ": "
            (message) line-end)
     (warning line-start "[WARNING] " (file-name (one-or-more (not (any ": ")))) ": "
              (message) line-end))
    :modes (yaml-mode yaml-ts-mode)
    :predicate (lambda ()
                 (and (+helm-chart-buffer-p) (+helm-chart-root) t)))

  (add-to-list 'flycheck-checkers 'helm-lint 'append))

;; Chain after the lsp checker: helm-ls owns the buffer's flycheck slot but
;; reports nothing, so helm-lint runs behind it.
;;
;; This MUST be lazy. lsp-mode defines the `lsp' checker only when
;; `lsp-diagnostics-mode' activates in a buffer (`lsp-diagnostics-lsp-checker-\
;; if-needed'), so calling `flycheck-add-next-checker' at load time signals
;; "lsp is not a valid syntax checker" *while lsp-diagnostics is loading* --
;; which aborts LSP startup and silently kills completion in every language.
(defvar +helm-chart--checker-chained nil)

(defun +helm-chart-chain-checker-h ()
  "Chain helm-lint behind the lsp checker, once, from a chart buffer."
  (unless +helm-chart--checker-chained
    (when (and (fboundp 'lsp-diagnostics-lsp-checker-if-needed)
               (fboundp 'flycheck-add-next-checker))
      (lsp-diagnostics-lsp-checker-if-needed)   ; ensure `lsp' exists first
      (flycheck-add-next-checker 'lsp '(t . helm-lint) 'append)
      (setq +helm-chart--checker-chained t))))
