;; packages.scm: Mask, Lantern and Needle as Guix packages, built from their source in src/
;; (the build on GitHub puts each repo's source there; so does the ISO, for installing).
(define-module (golem packages)
  #:use-module (guix packages)
  #:use-module (guix gexp)
  #:use-module (guix build-system gnu)
  #:use-module ((guix licenses) #:prefix license:)
  #:use-module (gnu packages pkg-config)
  #:use-module (gnu packages sdl)
  #:use-module (gnu packages gl)
  #:use-module (gnu packages xdisorg)
  #:use-module (gnu packages linux)
  #:use-module (gnu packages curl)
  #:use-module (gnu packages virtualization)
  #:export (mask lantern needle))

(define %src                                  ; golem/src/, found next to this file on the load path (-L)
  (string-append (dirname (search-path %load-path "golem/packages.scm")) "/src/"))

(define (source-of name)                       ; golem/src/NAME, kept as it is
  (local-file (string-append %src name) name #:recursive? #t
              #:select? (lambda (file stat) (not (string-contains file "/.git")))))

;; Mask: saves, rooms and the map. Plain C, nothing to configure.
(define mask
  (package
    (name "mask") (version "0.3") (source (source-of "mask-security"))
    (build-system gnu-build-system)
    (arguments
     (list #:tests? #f                          ; its tests run on GitHub before the build
           #:make-flags #~(list "CC=gcc")
           #:phases
           #~(modify-phases %standard-phases
               (delete 'configure)
               (replace 'install                ; its own install writes /etc: not in Guix
                 (lambda _
                   (install-file "mask" (string-append #$output "/bin"))
                   (for-each (lambda (f) (install-file f (string-append #$output "/share/mask")))
                             '("where-is-my-eye/mask.conf" "planned/lantern/mask.conf"
                               "planned/guix/mask-ready.scm" "README.md"))
                   (copy-recursively "planned/checks" (string-append #$output "/share/mask/checks")))))))
    (propagated-inputs (list btrfs-progs qemu curl))
    (home-page "https://github.com/Aaryan-25/mask-security")
    (synopsis "Saves, sealed rooms and the map, for Golem")
    (description "Mask keeps saves of the whole system like a game, runs them in sealed QEMU rooms, and
shows where every file came from.")
    (license #f)))                             ; yours: no license chosen yet

;; Lantern: the sand menu and FATE. The desktop (compositor) needs wlroots; left out for now.
(define lantern
  (package
    (name "lantern") (version "0.3") (source (source-of "lantern-menu"))
    (build-system gnu-build-system)
    (arguments
     (list #:tests? #f
           #:make-flags #~(list "CC=gcc" (string-append "PREFIX=" #$output))
           #:phases #~(modify-phases %standard-phases (delete 'configure))))
    (native-inputs (list pkg-config))
    (inputs (list sdl3 mesa libdrm))
    (home-page "https://github.com/Aaryan-25/lantern-menu")
    (synopsis "Lantern: the sand menu and the FATE settings panel")
    (description "A menu and a settings panel whose every row comes from one text file.")
    (license #f)))                             ; yours: no license chosen yet

;; Needle: a notepad whose only feature is extensions (the map is one).
(define needle
  (package
    (name "needle") (version "0.3") (source (source-of "needle-terminal"))
    (build-system gnu-build-system)
    (arguments
     (list #:tests? #f
           #:make-flags #~(list "CC=gcc" "HARFBUZZ=no" (string-append "PREFIX=" #$output))
           #:phases #~(modify-phases %standard-phases (delete 'configure))))
    (native-inputs (list pkg-config))
    (inputs (list sdl3 mesa))
    (home-page "https://github.com/Aaryan-25/needle-terminal")
    (synopsis "Needle: a notepad made of extensions")
    (description "A bare notepad whose one feature is extensions, with Mask's map.")
    (license #f)))                             ; yours: no license chosen yet
