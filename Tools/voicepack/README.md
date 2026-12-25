# Voice packs

A voice pack is an addon that holds recorded lines for Smart Reminders to play instead of the game's
text to speech. It needs no code.

```
MyVoicePack/
    MyVoicePack.toc
    Sounds/
        shield_wall.ogg
        call_for_external.ogg
```

`MyVoicePack.toc`:

```
## Interface: 120107, 120200
## Title: My Voice Pack
## X-SmartReminders-VoicePack: My Voice
```

The name after `X-SmartReminders-VoicePack` is what players see in Setup > Sounds and Voice > Voice Pack.

## File names

A file is named after the words it says, in lower case, with every run of spaces and punctuation
turned into one `_`:

| Smart Reminders says | File |
| --- | --- |
| Shield Wall | `shield_wall.ogg` |
| Call for external | `call_for_external.ogg` |
| Anti-Magic Shell | `anti_magic_shell.ogg` |
| Shield Wall and Last Stand | `shield_wall_and_last_stand.ogg` |

It says the defensive's name in the player's language, or the player's own callout text when they
wrote one. A line without a file is spoken by text to speech, so a pack does not have to be complete.

Sounds are Ogg Vorbis. The game finds new files only when it starts, not on a reload.
