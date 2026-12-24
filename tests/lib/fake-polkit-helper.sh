#!/usr/bin/env bash
# In place of polkit-agent-helper-1, which would ask the real password database and
# count wrong answers. Speaks its protocol; the only right password is "right horse".
read -r cookie
echo "helper $1 $cookie" >> "$COMMAND_LOG"
echo "PAM_PROMPT_ECHO_OFF Password: "
read -r answer || exit 1
sleep 0.4 # long enough to see that it is being checked
if [[ "$answer" == "right horse" ]]; then echo SUCCESS; else echo FAILURE; exit 1; fi
