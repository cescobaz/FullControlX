// Remix Icons, inlined as SVG at build time.
import arrowDown from 'remixicon/icons/Arrows/arrow-down-line.svg?raw'
import arrowLeft from 'remixicon/icons/Arrows/arrow-left-line.svg?raw'
import arrowRight from 'remixicon/icons/Arrows/arrow-right-line.svg?raw'
import arrowUp from 'remixicon/icons/Arrows/arrow-up-line.svg?raw'
import cursor from 'remixicon/icons/Development/cursor-line.svg?raw'
import keyboard from 'remixicon/icons/Device/keyboard-line.svg?raw'
import space from 'remixicon/icons/Editor/space.svg?raw'
import info from 'remixicon/icons/Editor/info-i.svg?raw'
import equalizer from 'remixicon/icons/Media/equalizer-3-line.svg?raw'
import play from 'remixicon/icons/Media/play-line.svg?raw'
import skipBack from 'remixicon/icons/Media/skip-back-line.svg?raw'
import skipForward from 'remixicon/icons/Media/skip-forward-line.svg?raw'
import volumeDown from 'remixicon/icons/Media/volume-down-line.svg?raw'
import volumeMute from 'remixicon/icons/Media/volume-mute-line.svg?raw'
import volumeUp from 'remixicon/icons/Media/volume-up-line.svg?raw'
import sunFill from 'remixicon/icons/Weather/sun-fill.svg?raw'
import sunLine from 'remixicon/icons/Weather/sun-line.svg?raw'

const icons = {
  'arrow-down': arrowDown,
  'arrow-left': arrowLeft,
  'arrow-right': arrowRight,
  'arrow-up': arrowUp,
  cursor,
  keyboard,
  info,
  equalizer,
  play,
  'skip-back': skipBack,
  'skip-forward': skipForward,
  space,
  'volume-down': volumeDown,
  'volume-mute': volumeMute,
  'volume-up': volumeUp,
  'sun-fill': sunFill,
  'sun-line': sunLine,
}

export type IconName = keyof typeof icons

export function Icon({ name, class: cls = 'size-5' }: { name: IconName; class?: string }) {
  return <i class={`icon inline-block align-middle ${cls}`} aria-hidden="true" dangerouslySetInnerHTML={{ __html: icons[name] }} />
}
