;; system.scm: the Golem 3 system that golem-install puts on a laptop (and /etc/config.scm after).
;; golem-install fills in @HOST@, @ROOT@ and @EFI@. Change it later, then: doas guix system reconfigure -L /etc/golem /etc/config.scm
(use-modules (gnu) (gnu system setuid) (nongnu packages linux) (nongnu system linux-initrd) (golem packages))
(use-package-modules admin linux)
(use-service-modules networking)

(operating-system
  (host-name "@HOST@")
  (timezone "Asia/Kolkata")
  (locale "en_US.utf8")
  (kernel linux)                                   ; nonguix: Linux with the firmware loader
  (initrd microcode-initrd)
  ;; Only what the Dell and the Asus need: Intel Wi-Fi and Bluetooth, Intel graphics, MediaTek Wi-Fi, Realtek.
  (firmware (list iwlwifi-firmware ibt-hw-firmware i915-firmware mediatek-firmware realtek-firmware))
  (initrd-modules (append '("9p" "9pnet" "9pnet_virtio" "virtio_pci") %base-initrd-modules))  ; rooms
  (bootloader (bootloader-configuration (bootloader grub-efi-bootloader) (targets '("/boot/efi"))))
  ;; One btrfs disk, no subvol=: Mask picks which save boots. The EFI part may be missing in a room.
  (file-systems (append (list (file-system (mount-point "/") (device (uuid "@ROOT@")) (type "btrfs"))
                              (file-system (mount-point "/boot/efi") (device (uuid "@EFI@" 'fat))
                                           (type "vfat") (mount-may-fail? #t)))
                        %base-file-systems))
  (users (cons (user-account (name "golem") (group "users")
                             (supplementary-groups '("wheel" "audio" "video" "input" "kvm" "netdev")))
               %base-user-accounts))
  (packages (append (list mask lantern needle opendoas btrfs-progs) %base-packages))
  (setuid-programs (cons (setuid-program (program (file-append opendoas "/bin/doas"))) %setuid-programs))
  (services
   (append (list (service network-manager-service-type)
                 (service wpa-supplicant-service-type)
                 (simple-service 'golem-files etc-service-type `(("golem" ,(local-file "/etc/golem" "golem3" #:recursive? #t))))
                 (extra-special-file "/etc/doas.conf"
                   (plain-file "doas.conf"
                     (string-append "permit persist :wheel\n"
                       "permit nopass :wheel as root cmd /usr/local/bin/mask args -y save\n"
                       "permit nopass :wheel as root cmd /usr/local/bin/mask args load --quick\n"
                       "permit nopass :wheel as root cmd /usr/local/bin/mask args list\n"
                       "permit nopass :wheel as root cmd /usr/local/bin/mask args list --rows\n")))
                 (extra-special-file "/usr/local/bin/mask" (file-append mask "/bin/mask"))   ; one path for doas
                 (extra-special-file "/etc/mask.conf" (local-file "/etc/golem/golem/src/mask-security/mask.conf")))
           (modify-services %base-services
             (guix-service-type config => (guix-configuration (inherit config)
               (substitute-urls (append (list "https://substitutes.nonguix.org") %default-substitute-urls))
               (authorized-keys (append (list (local-file "/etc/golem/nonguix.pub")) %default-authorized-guix-keys))))))))
