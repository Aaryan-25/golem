;; live.scm: the Golem 3 pendrive. It starts Lantern's FATE on its own screen, with an INSTALL page
;; (pick the laptop, pick the disk, type ERASE). Guix's own installer is still there: Ctrl+Alt+F1.
;; Built on GitHub with nonguix (the Linux kernel and the Wi-Fi firmware both laptops need).
(use-modules (gnu) (gnu system install) (gnu services shepherd) (gnu services base)
             (nongnu packages linux) (nongnu system linux-initrd) (golem packages))
(use-package-modules disk linux admin certs bash)

(define golem-files                            ; this folder, on the pendrive as /etc/golem
  (local-file "." "golem3" #:recursive? #t
              #:select? (lambda (file stat) (not (string-contains file "/.git")))))

(define fate-on-tty7                           ; FATE on screen 7, which is shown at start
  (shepherd-service
   (provision '(golem-fate)) (requirement '(user-processes))
   (start #~(make-forkexec-constructor
             (list #$(file-append bash "/bin/sh") "-c"
                   (string-append "export PATH=/run/current-system/profile/bin:/run/current-system/profile/sbin; "
                                  "echo GOLEM3 READY > /dev/ttyS0; chvt 7; "
                                  "exec openvt -c 7 -f -w -- env LANTERN_CONF=/etc/golem/install.conf HOME=/root "
                                  "sh -c 'lantern-menu || { echo FATE could not start: type  sh /etc/golem/golem-install; exec sh; }'"))))
   (stop #~(make-kill-destructor))
   (respawn? #f)))

(operating-system
  (inherit installation-os)
  (host-name "golem3")
  (kernel linux)
  ;; (the installer's own initrd: microcode-initrd panicked booting from the ISO, 19 Dec)
  (firmware (list iwlwifi-firmware ibt-hw-firmware i915-firmware mediatek-firmware realtek-firmware))
  (kernel-arguments (append (list "console=ttyS0" "console=tty0")
                          (operating-system-user-kernel-arguments installation-os)))
  (packages (append (list mask lantern needle parted btrfs-progs dosfstools kbd)
                    (operating-system-packages installation-os)))
  (services (append (list (simple-service 'golem-files etc-service-type `(("golem" ,golem-files)))
                          (simple-service 'golem-fate shepherd-root-service-type (list fate-on-tty7)))
                    (operating-system-user-services installation-os))))
