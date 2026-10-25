#!/bin/sh

PREREQ=""

# Output pre-requisites

prereqs()
{
    echo "$PREREQ"
}

case "$1" in
    prereqs)
        prereqs
        exit 0
    ;;
esac

grep -q "ima=off" /proc/cmdline && exit 0

# gooroom-boot-protector ships an initrd that is built and signed elsewhere, so the
# certificates and the policy are read from the mounted root file system: the
# organization certificate that replaced x509_ima.der in the package, and
# /etc/keys/ima/*.der. A root file system without exe-protector loads nothing.
SRC=""
if [ -n "${rootmnt}" ]; then
    [ -d "${rootmnt}/usr/share/gooroom/security/gooroom-exe-protector" ] || exit 0
    SRC="${rootmnt}"
fi

ima_id="`awk '/\.ima:/ { printf "%d", "0x"$1; }' /proc/keys`"
# Without CONFIG_INTEGRITY_TRUSTED_KEYRING the kernel creates no .ima keyring
# and looks up a "_ima" keyring instead, which accepts locally generated keys.
[ -n "$ima_id" ] || ima_id="`keyctl newring _ima @u`"

# Organization certificates go in /etc/keys/ima/ (kept across package updates).
for cert in "$SRC"/usr/share/gooroom/security/gooroom-exe-protector/x509_ima.der "$SRC"/etc/keys/ima/*.der; do
    [ -e "$cert" ] || continue
    cat "$cert" | keyctl padd asymmetric '' $ima_id
done

IMA_POLICY=/sys/kernel/security/ima/policy
LSM_POLICY="$SRC"/usr/share/gooroom/security/gooroom-exe-protector/ima_policy

if [ -e "$LSM_POLICY" ] ; then
    grep -v "^#" "$LSM_POLICY" > $IMA_POLICY
fi
