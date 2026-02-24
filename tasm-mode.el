;;; tasm-mode.el --- TASM x86 assembly major mode -*- lexical-binding: t; -*-

;; Authors: Claude, Thomas Nguyen
;; Package-Requires: ((emacs "25.1"))
;; Keywords: languages
;; Version: 1.0.0

;; This file is NOT part of GNU Emacs.
;; This program is free software; you can redistribute it and/or
;; modify it under the terms of GNU General Public License.

;;; Commentary:

;; A major mode for editing Turbo Assembler (TASM) x86 assembly code.
;; Based on masm-mode by YiGeeker.  Includes syntax highlighting for
;; both MASM-compatible mode and TASM Ideal mode, automatic comment
;; indentation, and build commands for tasm/tasm32 and tlink/tlink32.

;;; Code:

(defgroup tasm nil
  "Options for `tasm-mode'."
  :link '(custom-group-link :tag "Font Lock Faces group" font-lock-faces)
  :group 'languages)

(defcustom tasm-program-type 'tasm32
  "Assembler variant for `tasm-mode'."
  :type '(choice (const :tag "TASM (16-bit)" tasm)
                 (const :tag "TASM32 (32-bit)" tasm32))
  :group 'tasm)

(defcustom tasm-compile-args '("/ml" "/m2" "/z")
  "Default arguments for the assembler in `tasm-mode'.
/ml = case-sensitive, /m2 = two passes, /z = display source on error."
  :type '(repeat string)
  :group 'tasm)

(defcustom tasm-link-args ()
  "Default arguments for the linker in `tasm-mode'."
  :type '(repeat string)
  :group 'tasm)

(defcustom tasm-executable-path ""
  "Path to the directory containing the tasm/tasm32 executable."
  :type 'directory
  :group 'tasm)

(defcustom tasm-include-path ()
  "Path for TASM include files in `tasm-mode'."
  :type '(repeat directory)
  :group 'tasm)

(defcustom tasm-library-path ()
  "Path for TASM library files in `tasm-mode'."
  :type '(repeat directory)
  :group 'tasm)

(defcustom tasm-build-executable "make"
  "Default executable for building the assembly project in `tasm-mode'."
  :type 'string
  :group 'tasm)

(defcustom tasm-build-args ()
  "Default arguments for the build command in `tasm-mode'."
  :type '(repeat string)
  :group 'tasm)

(defvar-local tasm--program-type nil
  "Buffer-local assembler type, set from `tasm-program-type'.")

(defvar-local tasm--compile-command-used nil
  "Save changed compile command.")

(defvar-local tasm--link-command-used nil
  "Save changed link command.")

(defvar-local tasm--build-command-used nil
  "Save changed build command.")

(defgroup tasm-mode-faces ()
  "Faces used by `tasm-mode'."
  :group 'tasm)

(defvar tasm-mode-abbrev-table nil
  "Abbrev table used while in `tasm-mode'.")
(define-abbrev-table 'tasm-mode-abbrev-table ())

(defface tasm-registers
  '((t :inherit (font-lock-variable-name-face)))
  "Face for registers."
  :group 'tasm-mode-faces)

(defface tasm-prefix
  '((t :inherit (font-lock-builtin-face)))
  "Face for prefix."
  :group 'tasm-mode-faces)

(defface tasm-types
  '((t :inherit (font-lock-type-face)))
  "Face for types."
  :group 'tasm-mode-faces)

(defface tasm-instructions
  '((t :inherit (font-lock-builtin-face)))
  "Face for instructions."
  :group 'tasm-mode-faces)

(defface tasm-directives
  '((t :inherit (font-lock-keyword-face)))
  "Face for directives."
  :group 'tasm-mode-faces)

(defface tasm-labels
  '((t :inherit (font-lock-function-name-face)))
  "Face for labels."
  :group 'tasm-mode-faces)

(defface tasm-subprogram
  '((t :inherit (font-lock-function-name-face)))
  "Face for subprogram."
  :group 'tasm-mode-faces)

(defface tasm-macro
  '((t :inherit (font-lock-function-name-face)))
  "Face for macro."
  :group 'tasm-mode-faces)

(defface tasm-section-name
  '((t :inherit (font-lock-type-face)))
  "Face for section/segment name."
  :group 'tasm-mode-faces)

(defface tasm-constant
  '((t :inherit (font-lock-constant-face)))
  "Face for constant."
  :group 'tasm-mode-faces)

(defface tasm-struct
  '((t :inherit (font-lock-type-face)))
  "Face for struct."
  :group 'tasm-mode-faces)

(defface tasm-union
  '((t :inherit (font-lock-type-face)))
  "Face for union."
  :group 'tasm-mode-faces)

;;; Registers

(eval-and-compile
  (defconst tasm-registers-16bit
    '("ah" "al" "ax" "bh" "bl" "bp" "bx" "ch" "cl" "cr0" "cr2" "cr3"
      "cs" "cx" "dh" "di" "dl" "dr0" "dr1" "dr2" "dr3" "dr6" "dr7"
      "ds" "dx" "es" "fpr0" "fpr1" "fpr2" "fpr3" "fpr4" "fpr5" "fpr6"
      "fpr7" "fs" "gs" "ip" "mmx0" "mmx1" "mmx2" "mmx3" "mmx4" "mmx5"
      "mmx6" "mmx7" "si" "sp" "ss" "st" "tr3" "tr4" "tr5" "tr6" "tr7")
    "16-bit registers for `tasm-mode'."))

(eval-and-compile
  (defconst tasm-registers-32bit
    '("eax" "ebp" "ebx" "ecx" "edi" "edx" "eip" "esi" "esp"
      "xmm0" "xmm1" "xmm2" "xmm3" "xmm4" "xmm5" "xmm6" "xmm7")
    "32-bit registers for `tasm-mode'."))

;;; Instructions

(eval-and-compile
  (defconst tasm-instructions
    '("aaa" "aad" "aam" "aas" "adc" "add" "and" "arpl" "bound"
      "bsf" "bsr" "bswap" "bt" "btc" "btr" "bts" "call" "cbw" "cdq"
      "clc" "cld" "cli" "clts" "cmc" "cmp" "cmps" "cmpsb" "cmpsd"
      "cmpsw" "cmpxchg" "cwd" "cwde" "daa" "das" "dec" "div" "enter"
      "esc" "f2xm1" "fabs" "fadd" "faddp" "fbld" "fbstp" "fchs"
      "fclex" "fcom" "fcomp" "fcompp" "fcos" "fdecstp" "fdisi" "fdiv"
      "fdivp" "fdivr" "fdivrp" "feni" "ffree" "fiadd" "ficom" "ficomp"
      "fidiv" "fidivr" "fild" "fimul" "fincstp" "finit" "fist" "fistp"
      "fisub" "fisubr" "fld" "fld1" "fldcw" "fldenv" "fldenvd"
      "fldenvw" "fldl2e" "fldl2t" "fldlg2" "fldln2" "fldpi" "fldz"
      "fmul" "fmulp" "fnclex" "fndisi" "fneni" "fninit" "fnop"
      "fnsave" "fnsaved" "fnsavew" "fnstcw" "fnstenv" "fnstenvd"
      "fnstenvw" "fnstsw" "fpatan" "fprem" "fprem1" "fptan" "frndint"
      "frstor" "frstord" "frstorw" "fsave" "fsaved" "fsavew" "fscale"
      "fsetpm" "fsin" "fsincos" "fsqrt" "fst" "fstcw" "fstenv"
      "fstenvd" "fstenvw" "fstp" "fstsw" "fsub" "fsubp" "fsubr"
      "fsubrp" "ftst" "fucom" "fucomp" "fucompp" "fwait" "fxam" "fxch"
      "fxtract" "fyl2x" "fyl2xp1" "hlt" "idiv" "imul" "in" "inc"
      "ins" "insb" "insd" "insw" "int" "into" "invd" "invlpg" "iret"
      "iretd" "iretdf" "iretf" "ja" "jae" "jb" "jbe" "jc" "jcxz" "je"
      "jecxz" "jg" "jge" "jl" "jle" "jmp" "jna" "jnae" "jnb" "jnbe"
      "jnc" "jne" "jng" "jnge" "jnl" "jnle" "jno" "jnp" "jns" "jnz"
      "jo" "jp" "jpe" "jpo" "js" "jz" "lahf" "lar" "lds" "lea"
      "leave" "les" "lfs" "lgdt" "lgs" "lidt" "lldt" "lmsw" "lods"
      "lodsb" "lodsd" "lodsw" "loop" "loopd" "loope" "looped" "loopew"
      "loopne" "loopned" "loopnz" "loopnzd" "loopnzw" "loopw" "loopz"
      "loopzd" "loopzw" "lsl" "lss" "ltr" "mov" "movs" "movsb"
      "movsd" "movsx" "movsw" "movzx" "mul" "neg" "nop" "not" "or"
      "out" "outs" "outsb" "outsd" "outsw" "pop" "popa" "popad" "popf"
      "popfd" "push" "pusha" "pushad" "pushd" "pushf" "pushfd" "pushw"
      "rcl" "rcr" "rep" "repe" "repne" "repnz" "repz" "ret" "retf"
      "retn" "rol" "ror" "sahf" "sal" "sar" "sbb" "scas" "scasb"
      "scasd" "scasw" "seta" "setae" "setb" "setbe" "setc" "sete"
      "setg" "setge" "setl" "setle" "setna" "setnae" "setnb" "setnbe"
      "setnc" "setne" "setng" "setnge" "setnl" "setnle" "setno"
      "setnp" "setns" "setnz" "seto" "setp" "setpe" "setpo" "sets"
      "setz" "sgdt" "shl" "shld" "shr" "shrd" "sidt" "sldt" "smsw"
      "stc" "std" "sti" "stos" "stosb" "stosd" "stosw" "str" "sub"
      "test" "verr" "verw" "wbinvd" "xadd" "xchg" "xlat" "xlatb"
      "xor")
    "TASM instructions for `tasm-mode'."))

;;; Segment/section names (both MASM-compat and Ideal mode)

(eval-and-compile
  (defconst tasm-section-name
    '(".code" ".const" ".data" ".data?" ".stack"
      "codeseg" "dataseg" "udataseg" "ucodeseg" "fardata"
      "stack" "const")
    "TASM section/segment names for `tasm-mode'."))

;;; Types

(eval-and-compile
  (defconst tasm-types
    '("byte" "dword" "fword" "qword" "real4" "real8" "real10" "sbyte"
      "sdword" "sword" "tbyte" "word" "pword" "near" "far" "short"
      "dataptr" "codeptr")
    "TASM types for `tasm-mode'."))

;;; Prefixes

(eval-and-compile
  (defconst tasm-prefix
    '("lock" "rep" "repe" "repne" "repnz" "repz")
    "TASM prefixes for `tasm-mode'."))

;;; Directives -- MASM-compatible directives

(eval-and-compile
  (defconst tasm-directives-masm-compat
    '(".186" ".286" ".286c" ".286p" ".287" ".386" ".386c" ".386p"
      ".387" ".486" ".486p" ".586" ".586p" ".686" ".686p"
      ".8086" ".8087" ".alpha" ".break"
      ".continue" ".cref" ".dosseg" ".else" ".elseif" ".endif" ".endw"
      ".err" ".err1" ".err2" ".errb" ".errdef" ".errdif" ".errdifi"
      ".erre" ".erridn" ".erridni" ".errnb" ".errndef" ".errnz"
      ".exit" ".fardata" ".fardata?" ".if" ".lall" ".lfcond" ".list"
      ".listall" ".listif" ".listmacro" ".listmacroall" ".mmx"
      ".model" ".msfloat" ".no87" ".nocref" ".nolist" ".nolistif"
      ".nolistmacro" ".radix" ".repeat" ".sall" ".seq" ".sfcond"
      ".startup" ".tfcond" ".type" ".until" ".untilcxz" ".while"
      ".xall" ".xcref" ".xlist" "%out" "carry?" "invoke" "overflow?"
      "parity?" "sign?" "zero?")
    "MASM-compatible directives for `tasm-mode'."))

;;; Directives -- TASM Ideal mode directives

(eval-and-compile
  (defconst tasm-directives-ideal
    '("ideal" "masm" "quirks" "model"
      "smart" "nosmart" "jumps" "nojumps"
      "multerrs" "nomulterrs" "emul" "noemul"
      "locals" "nolocals" "warn" "nowarn"
      "display" "startupcode" "exitcode"
      "p186" "p286" "p286n" "p286p" "p287"
      "p386" "p386n" "p386p" "p387"
      "p486" "p486n" "p486p"
      "p586" "p586n" "p686" "p686n"
      "p8086" "p8087" "pn087"
      "arg" "returns" "global" "publicdll" "extrndll")
    "TASM Ideal mode directives for `tasm-mode'."))

;;; Directives -- common to both modes

(eval-and-compile
  (defconst tasm-directives-common
    '("alias" "align" "assume" "catstr" "comm" "comment" "db" "dd"
      "df" "dosseg" "dq" "dt" "dup" "dw" "echo" "else" "elseif"
      "elseif1" "elseif2" "elseifb" "elseifdef" "elseifdif"
      "elseifdifi" "elseife" "elseifidn" "elseifidni" "elseifnb"
      "elseifndef" "end" "endif" "endm" "endp" "ends" "eq" "equ"
      "even" "exitm" "extern" "externdef" "extrn" "for" "forc" "ge"
      "goto" "group" "gt" "high" "highword" "if" "if1" "if2" "ifb"
      "ifdef" "ifdif" "ifdifi" "ife" "ifidn" "ifidni" "ifnb" "ifndef"
      "include" "includelib" "instr" "irp" "irpc" "label" "le"
      "length" "lengthof" "local" "low" "lowword" "lroffset" "lt"
      "macro" "mask" "mod" "name" "ne" "offset" "opattr" "option"
      "org" "page" "popcontext" "proc" "proto" "ptr" "public" "purge"
      "pushcontext" "record" "repeat" "rept" "seg" "segment"
      "size" "sizeof" "sizestr" "struc" "struct" "substr" "subtitle"
      "subttl" "textequ" "this" "title" "type" "typedef" "union" "uses"
      "while")
    "TASM common directives for `tasm-mode'."))

;;; Regular expressions

(defconst tasm-label-regexp
  "\\(\\_<[a-zA-Z_@][a-zA-Z0-9_@?]*\\_>\\):\\s-*"
  "Regexp for `tasm-mode' for matching labels.")

(defconst tasm-subprogram-regexp
  "\\(\\_<[a-zA-Z_@]+\\_>\\)[ \t]+\\(proc\\|endp\\)\\s-*"
  "Regexp for `tasm-mode' for matching subprogram.")

(defconst tasm-ideal-subprogram-regexp
  "^\\s-*\\(proc\\|endp\\)[ \t]+\\(\\_<[a-zA-Z_@]+\\_>\\)\\s-*"
  "Regexp for `tasm-mode' for matching Ideal mode subprogram.")

(defconst tasm-constant-regexp
  "\\<[-+]?\\([0-9]+[Dd]?\\|[01]+[Bb]\\|[0-7]+[Qq]\\|[0-9A-Fa-f]+[Hh]\\)\\([-+]\\([0-9]+[Dd]?\\|[01]+[Bb]\\|[0-7]+[Qq]\\|[0-9A-Fa-f]+[Hh]\\)\\)*\\>"
  "Regexp for `tasm-mode' for matching numeric constants.")

(defconst tasm-struct-regexp
  "\\(\\_<[a-zA-Z_@]+\\_>\\)[ \t]+\\(struct\\|struc\\|ends\\)\\s-*"
  "Regexp for `tasm-mode' for matching struct.")

(defconst tasm-union-regexp
  "\\(\\_<[a-zA-Z_@]+\\_>\\)[ \t]+\\(union\\|ends\\)\\s-*"
  "Regexp for `tasm-mode' for matching union.")

(defconst tasm-macro-regexp
  "\\(\\_<[a-zA-Z_@]+\\_>\\)[ \t]+macro\\s-*"
  "Regexp for `tasm-mode' for matching macro.")

(defmacro tasm--opt (keywords)
  "Prepare KEYWORDS for `looking-at'."
  `(eval-when-compile
     (regexp-opt ,keywords 'words)))

(defconst tasm-imenu-generic-expression
  `((nil ,(concat "^\\s-*" tasm-label-regexp) 1)
    (nil ,(concat "\\(\\_<[a-zA-Z_@]+\\_>\\)[ \t]+"
                  (tasm--opt '("proc" "macro")))
         1)
    (nil ,(concat "^\\s-*proc[ \t]+"
                  "\\(\\_<[a-zA-Z_@]+\\_>\\)")
         1))
  "Expressions for `imenu-generic-expression'.")

;;; Font-lock keywords

(defconst tasm-font-lock-keywords
  `((,(tasm--opt tasm-section-name) . 'tasm-section-name)
    (,(tasm--opt tasm-registers-16bit) . 'tasm-registers)
    (,(tasm--opt tasm-registers-32bit) . 'tasm-registers)
    (,(tasm--opt tasm-types) . 'tasm-types)
    (,(tasm--opt tasm-instructions) . 'tasm-instructions)
    (,(tasm--opt tasm-prefix) . 'tasm-prefix)
    (,tasm-label-regexp (1 'tasm-labels))
    (,tasm-subprogram-regexp (1 'tasm-subprogram))
    (,tasm-ideal-subprogram-regexp (2 'tasm-subprogram))
    (,tasm-constant-regexp . 'tasm-constant)
    (,tasm-struct-regexp (1 'tasm-struct))
    (,tasm-union-regexp (1 'tasm-union))
    (,tasm-macro-regexp (1 'tasm-macro))
    (,(tasm--opt tasm-directives-common) . 'tasm-directives)
    (,(tasm--opt tasm-directives-masm-compat) . 'tasm-directives)
    (,(tasm--opt tasm-directives-ideal) . 'tasm-directives))
  "Font-lock keywords for `tasm-mode'.")

;;; Syntax table

(defconst tasm-mode-syntax-table
  (with-syntax-table (copy-syntax-table)
    (modify-syntax-entry ?_  "w")
    (modify-syntax-entry ?@  "w")
    (modify-syntax-entry ?\? "w")
    (modify-syntax-entry ?\. "w")
    (modify-syntax-entry ?\; "<")
    (modify-syntax-entry ?\n ">")
    (modify-syntax-entry ?\" "\"")
    (modify-syntax-entry ?\' "\"")
    (syntax-table))
  "Syntax table for `tasm-mode'.")

;;; Keymap

(defvar tasm-mode-map
  (let ((map (make-sparse-keymap)))
    (define-key map ":"        #'tasm-colon)
    (define-key map "\C-c;"    #'comment-region)
    (define-key map ";"        #'tasm-comment)
    (define-key map "\C-j"     #'tasm-newline-and-indent)
    (define-key map "\C-m"     #'tasm-newline-and-indent)
    (define-key map "\C-c\C-c" #'tasm-build)
    (define-key map "\C-c\C-b" #'tasm-compile)
    (define-key map "\C-c\C-l" #'tasm-link)
    (define-key map [menu-bar tasm-mode] (cons "Tasm" (make-sparse-keymap)))

    (define-key map [menu-bar tasm-mode newline-and-indent]
      '(menu-item "Insert Newline and Indent" tasm-newline-and-indent
                  :help "Insert a newline, then indent according to major mode"))
    (define-key map [menu-bar tasm-mode tasm-colon]
      '(menu-item "Insert Colon" tasm-colon
                  :help "Insert a colon; if it follows a label, delete the label's indentation"))
    (define-key map [menu-bar tasm-mode tasm-link]
      '(menu-item "Link the obj file" tasm-link
                  :help "Use tlink to link the obj file"))
    (define-key map [menu-bar tasm-mode tasm-compile]
      '(menu-item "Compile the file" tasm-compile
                  :help "Use tasm to compile the file"))
    (define-key map [menu-bar tasm-mode tasm-build]
      '(menu-item "Build the project" tasm-build
                  :help "Use make to build the project"))
    (define-key map [menu-bar tasm-mode comment-region]
      '(menu-item "Comment Region" comment-region
                  :help "Comment or uncomment each line in the region"))
    map)
  "Keymap for `tasm-mode'.")

;;; Interactive functions

(defun tasm-colon ()
  "Insert a colon; if it forms a label, remove the line's indentation."
  (interactive)
  (call-interactively #'self-insert-command)
  (when (tasm--label-line-p)
    (save-excursion
      (back-to-indentation)
      (delete-horizontal-space))))

(defun tasm--label-line-p ()
  "Return non-nil if the current line is a label definition."
  (save-excursion
    (beginning-of-line)
    (looking-at (concat "^\\s-*" tasm-label-regexp "$"))))

(defun tasm-newline-and-indent ()
  "Auto-indent the new line.
If the current line is a label, indent the new line to `tab-width'."
  (interactive)
  (let ((on-label (tasm--label-line-p))
        (indent
         (save-excursion
           (back-to-indentation)
           (current-column)))
        (col (current-column)))
    (newline-and-indent)
    (cond
     (on-label (indent-line-to tab-width))
     ((eql indent col) (indent-line-to indent)))))

(defun tasm--current-line ()
  "Return the current line as a string."
  (save-excursion
    (let ((start (line-beginning-position))
          (end (line-end-position)))
      (buffer-substring-no-properties start end))))

(defun tasm--empty-line-p ()
  "Return non-nil if current line has non-whitespace."
  (not (string-match-p "\\S-" (tasm--current-line))))

(defun tasm--line-has-comment-p ()
  "Return non-nil if current line contain a comment."
  (save-excursion
    (end-of-line)
    (nth 4 (syntax-ppss))))

(defun tasm--line-has-non-comment-p ()
  "Return non-nil if the current line has code."
  (let* ((line (tasm--current-line))
         (match (string-match-p "\\S-" line)))
    (when match
      (not (eql ?\; (aref line match))))))

(defun tasm--inside-indentation-p ()
  "Return non-nil if point is within the indentation."
  (save-excursion
    (let ((point (point))
          (start (line-beginning-position))
          (end (save-excursion (back-to-indentation) (point))))
      (and (<= start point) (<= point end)))))

(defun tasm-insert-comment ()
  "Insert a comment if the current line doesn't contain one."
  (let ((comment-insert-comment-function nil))
    (if (or (tasm--empty-line-p) (nth 3 (syntax-ppss)))
        (insert ";")
      (comment-indent))))

(defun tasm-comment (&optional arg)
  "Begin or edit a comment with context-sensitive placement.

The right-hand comment gutter is far away from the code, so this
command uses the mark ring to help move back and forth between
code and the comment gutter.

* If no comment gutter exists yet, mark the current position and
  jump to it.
* If already within the gutter, pop the top mark and return to
  the code.
* If on a line with no code, just insert a comment character.
* If within the indentation, just insert a comment character.
  This is intended to prevent interference when the intention is to
  comment out the line.

With a prefix ARG, kill the comment on the current line with
`comment-kill'."
  (interactive "p")
  (if (not (eql arg 1))
      (comment-kill nil)
    (cond
     ;; Empty line, or inside a string? Insert.
     ((or (tasm--empty-line-p) (nth 3 (syntax-ppss)))
      (insert ";"))
     ;; Inside the indentation? Comment out the line.
     ((tasm--inside-indentation-p)
      (insert ";"))
     ;; Currently in a right-side comment? Return.
     ((and (tasm--line-has-comment-p)
           (tasm--line-has-non-comment-p)
           (nth 4 (syntax-ppss)))
      (goto-char (mark))
      (pop-mark))
     ;; Line has code? Mark and jump to right-side comment.
     ((tasm--line-has-non-comment-p)
      (push-mark)
      (comment-indent))
     ;; Otherwise insert.
     ((insert ";")))))

;;; Compilation functions

(defun tasm--assembler-name ()
  "Return the assembler executable name based on `tasm--program-type'."
  (if (eq tasm--program-type 'tasm32) "tasm32" "tasm"))

(defun tasm--linker-name ()
  "Return the linker executable name based on `tasm--program-type'."
  (if (eq tasm--program-type 'tasm32) "tlink32" "tlink"))

(defun tasm-compile (_savep command)
  "Compile COMMAND in `tasm-mode'."
  (interactive
   (list (if (buffer-modified-p)
             (let ((savep (y-or-n-p (format "Buffer %s modified; Save it before compile? " (current-buffer)))))
               (if savep
                   (save-buffer))))
         (if tasm--compile-command-used
             (read-shell-command "Compile command: " tasm--compile-command-used)
           (let ((command (concat
                           (tasm--assembler-name) " "
                           (mapconcat #'identity tasm-compile-args " ")
                           " "
                           (file-name-nondirectory buffer-file-name))))
             (read-shell-command "Compile command: " command)))))
  (setq tasm--compile-command-used command)
  (let ((process-environment
         (append
          (list
           (concat "PATH=" tasm-executable-path ";"
                   (getenv "PATH"))
           (concat "INCLUDE=" (mapconcat #'file-name-as-directory tasm-include-path ";")
                   (getenv "INCLUDE"))
           (concat "LIB=" (mapconcat #'file-name-as-directory tasm-library-path ";")
                   (getenv "LIB")))
          process-environment)))
    (compilation-start
     command nil (lambda (_maj-mode)
                   (format "*tasm %s compile*" (tasm--assembler-name))))))

(defun tasm-link (command)
  "Link COMMAND in `tasm-mode'."
  (interactive
   (list (if tasm--link-command-used
             (read-shell-command "Link command: " tasm--link-command-used)
           (let ((command (concat
                           (tasm--linker-name) " "
                           (mapconcat #'identity tasm-link-args " ")
                           " "
                           (file-name-base buffer-file-name)
                           ".obj")))
             (read-shell-command "Link command: " command)))))
  (setq tasm--link-command-used command)
  (let ((process-environment
         (append
          (list
           (concat "PATH=" tasm-executable-path ";"
                   (getenv "PATH"))
           (concat "INCLUDE=" (mapconcat #'file-name-as-directory tasm-include-path ";")
                   (getenv "INCLUDE"))
           (concat "LIB=" (mapconcat #'file-name-as-directory tasm-library-path ";")
                   (getenv "LIB")))
          process-environment)))
    (compilation-start
     command nil (lambda (_maj-mode)
                   (format "*tasm %s link*" (tasm--linker-name))))))

(defun tasm-build (_savep command)
  "Build COMMAND in `tasm-mode'."
  (interactive
   (list (if (buffer-modified-p)
             (let ((savep (y-or-n-p (format "Buffer %s modified; Save it before build? " (current-buffer)))))
               (if savep
                   (save-buffer))))
         (if tasm--build-command-used
             (read-shell-command "Build command: " tasm--build-command-used)
           (let ((command (concat
                           tasm-build-executable " "
                           (mapconcat #'identity tasm-build-args " "))))
             (read-shell-command "Build command: " command)))))
  (setq tasm--build-command-used command)
  (let ((process-environment
         (append
          (list
           (concat "PATH=" tasm-executable-path ";"
                   (getenv "PATH"))
           (concat "INCLUDE=" (mapconcat #'file-name-as-directory tasm-include-path ";")
                   (getenv "INCLUDE"))
           (concat "LIB=" (mapconcat #'file-name-as-directory tasm-library-path ";")
                   (getenv "LIB")))
          process-environment)))
    (compilation-start
     command nil (lambda (_maj-mode)
                   "*tasm build*"))))

;;; Mode definition

;;;###autoload
(define-derived-mode tasm-mode prog-mode "TASM"
  "Major mode for editing Turbo Assembler (TASM) programs."
  :group 'tasm
  (setq local-abbrev-table tasm-mode-abbrev-table)
  (setq-local tasm--program-type tasm-program-type)
  (setq-local font-lock-defaults '(tasm-font-lock-keywords nil :case-fold))
  (setq-local comment-start ";")
  (setq-local comment-insert-comment-function #'tasm-insert-comment)
  (setq-local imenu-generic-expression tasm-imenu-generic-expression))

(provide 'tasm-mode)

;; Local Variables:
;; indent-tabs-mode: nil
;; End:

;;; tasm-mode.el ends here
