<img src="docs/icon.png" width="88" alt="">

# Fukutsu

不屈, *unbending*. A daily habit grid for macOS.

<picture>
  <source media="(prefers-color-scheme: dark)" srcset="docs/home-dark.png">
  <img src="docs/home-light.png" alt="The Home page: tasks in rows, days in columns, grouped into Morning and Evening, with a growing plant in the corner.">
</picture>

Tasks are rows and days are columns. Click a cell to mark it done, click again to skip that day. Tasks that are counted, such as pages or kilometres, take a number and a target instead.

A task can be due every day, on chosen weekdays, or a number of times a week. Skipped days, and days paused for travel, illness or rest, don't break a streak.

## A companion and a garden

<picture>
  <source media="(prefers-color-scheme: dark)" srcset="docs/mascots-dark.png">
  <img src="docs/mascots-light.png" alt="Pixel art of the seven cats and two cubs among all twenty-three plants in bloom.">
</picture>

Plants grow with your habits. A day with something finished gives one point, and a day with everything finished gives two. There are twenty-three, from a mushroom that blooms after one point to a royal poinciana that takes 150. The one you choose stands at the bottom of the screen and on Home. It never shrinks, whatever kind of week you have.

A companion lives down there too: one of seven cats, a Bengal tiger cub or a lion cub. It sleeps until something is finished, and celebrates finished days. Point at it and press the button beside it, and it does something at random. Tilt a MacBook that has a motion sensor, and it slides toward the lower side, holding on. The companion and the plants can be turned off in Settings > Mascot.

### It reminds you

<picture>
  <source media="(prefers-color-scheme: dark)" srcset="docs/reminder-dark.png">
  <img src="docs/reminder-light.png" width="550" alt="The calico cat asks about a task called Walk, in a bubble with the buttons Done, Doing and Later.">
</picture>

When a task is due, at its reminder or when its time on the timetable begins, your companion runs over, meows and asks about it in a small bubble:

- **Done** ticks it off.
- **Doing** leaves you alone until the task's time ends.
- **Later** asks again in 10 minutes.

If you don't answer, it meows again after 3 and 6 minutes.

## Timetable

Give a task a time range and it takes its place in the day. Blocks can be dragged to move or resize them, and doing so never changes the order on Home.

<picture>
  <source media="(prefers-color-scheme: dark)" srcset="docs/timetable-dark.png">
  <img src="docs/timetable-light.png" alt="The Timetable page: one day drawn as blocks of time.">
</picture>

## Looking back

Every task has a year of its own. Stats, a weekly review and short insights cover the rest: what is holding, what is slipping, and which days go best.

<picture>
  <source media="(prefers-color-scheme: dark)" srcset="docs/year-dark.png">
  <img src="docs/year-light.png" alt="The Year page: one square per day for each task.">
</picture>

## Hijri and Gregorian dates

Show either calendar, or both with one as the main date. Hijri dates are calculated on the Mac from the Umm al-Qura calendar and can be shifted by up to three days to match a local moon sighting.

## Also

- Today's tasks in the menu bar, ready to tick off
- Reminders, one-off tasks and notes on any day
- A dated backup each day the app is used, in a folder you choose, and a factory reset to start over
- Light and dark appearance

## Install

Download the disk image from [Releases](../../releases/latest), open it, and drag Fukutsu to Applications. It needs an Apple silicon Mac with macOS 14 or later.

The app isn't notarized by Apple, so macOS blocks it the first time. To allow it, open System Settings > Privacy & Security and choose Open Anyway.

## Build

Requires Apple's Command Line Tools. Xcode isn't needed.

```sh
./build.sh
open build/Fukutsu.app
```

The script also runs the tests, and stops if one fails. `./dmg.sh` makes the disk image.

## Data

There is no account and the app makes no network requests. Everything is kept in one readable file, `~/Library/Application Support/ToDoGrid/data.json`.

The motion sensor is read only while the companion can be seen, to tell which way the Mac is tilted. Nothing from it is kept, and it can be turned off in Settings > Mascot.

## License

You may use, modify and share Fukutsu, but not sell it or put ads in it. The terms are the [PolyForm Noncommercial License 1.0.0](LICENSE.md). The snowflake icon is from Material UI, under the MIT License, and the cats are from the [Pet Cats Pack](https://luizmelo.itch.io/pet-cat-pack) by LuizMelo, released under CC0; see [NOTICE.md](NOTICE.md).
