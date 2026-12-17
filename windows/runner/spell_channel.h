#ifndef RUNNER_SPELL_CHANNEL_H_
#define RUNNER_SPELL_CHANNEL_H_

#include <flutter/binary_messenger.h>

// Karargâh yazım denetimi: Windows'un kendi denetleyicisi (ISpellChecker).
void RegisterSpellChannel(flutter::BinaryMessenger* messenger);

#endif  // RUNNER_SPELL_CHANNEL_H_
