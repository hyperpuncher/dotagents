# illustrated magazine cards

Generate art without text, then add typography locally. This keeps spelling and layout consistent across a set.

## art prompt

Use this paragraph for every image in a set and change only the scene. Generate at `768x864`.

> Vertical editorial illustration for a playful entertainment magazine, one coherent art direction: sophisticated hand-painted gouache with subtly textured brushwork, realistic recognizable facial likeness, simplified clean shapes in the background, warm natural skin tones, restrained cream and muted plum color palette with natural green and gold accents, soft directional studio lighting. Medium waist-up portrait, subject large in frame, face and main prop clearly visible, composition fills the entire canvas edge to edge. Rich professional illustrated portrait, not a photograph, not 3D, not a caricature. No lettering, no words, no text, no typography, no logos, no watermarks, no border, no frame. Scene: [subject and action].

## layout

| element        | value                                                           |
| -------------- | --------------------------------------------------------------- |
| canvas         | `1600x900`, white                                               |
| illustration   | right `800x900`, edge to edge, no inset                         |
| text           | 70 pixels from the left, maximum 650 wide                       |
| name           | Liberation Sans Bold, 30, `#4c1c68`, kerning 4, top 78          |
| headline       | Anton, 96, kerning -1, three manual lines, tops 155, 268, 381   |
| headline color | lines one and two `#111111`, line three `#4c1c68`               |
| paragraph      | Liberation Sans Regular, 39, `#282828`, line spacing 8, top 550 |

Point sizes assume ImageMagick's default density. Keep the small spaced name and the much larger headline. Break headline lines by hand, not by wrapping.

Fonts:

- [Liberation Sans Bold](file:///usr/share/fonts/liberation/LiberationSans-Bold.ttf)
- [Liberation Sans Regular](file:///usr/share/fonts/liberation/LiberationSans-Regular.ttf)
- Anton, if missing: `curl --fail -L 'https://raw.githubusercontent.com/google/fonts/main/ofl/anton/Anton-Regular.ttf' -o /tmp/krea-work/Anton-Regular.ttf`

## compose

Replace the example strings. The example is fictional.

```bash
art=/tmp/krea-work/art.png
out=/tmp/krea-work/card.png
font=/tmp/krea-work/Anton-Regular.ttf
name='THE GARDENER'
line1='GIVES THE'
line2='HOUSEPLANTS A'
line3='PRIVATE CONCERT!'
body='Before each tour, the gardener sings to the houseplants. The tallest fern always gets the front row.'

magick -size 1600x900 xc:white \
	\( "$art" -resize '800x900^' -gravity center -extent 800x900 \) \
	-gravity northwest -geometry +800+0 -composite \
	\( -background white -fill '#4c1c68' \
		-font /usr/share/fonts/liberation/LiberationSans-Bold.ttf \
		-pointsize 30 -kerning 4 label:"$name" -trim +repage \) \
	-gravity northwest -geometry +70+78 -composite \
	\( -background white -fill '#111111' -font "$font" \
		-pointsize 96 -kerning -1 label:"$line1" -trim +repage \) \
	-gravity northwest -geometry +70+155 -composite \
	\( -background white -fill '#111111' -font "$font" \
		-pointsize 96 -kerning -1 label:"$line2" -trim +repage \) \
	-gravity northwest -geometry +70+268 -composite \
	\( -background white -fill '#4c1c68' -font "$font" \
		-pointsize 96 -kerning -1 label:"$line3" -trim +repage \) \
	-gravity northwest -geometry +70+381 -composite \
	\( -background white -fill '#282828' \
		-font /usr/share/fonts/liberation/LiberationSans-Regular.ttf \
		-pointsize 39 -kerning 0 -interline-spacing 8 -size 650x300 \
		-gravity northwest caption:"$body" \) \
	-gravity northwest -geometry +70+550 -composite "$out"
```

## gotchas

- Set `-gravity northwest` before every placement. The centered gravity used to crop the art otherwise moves later layers and clips the image.
- Measure each headline line; it must fit 650 pixels. Adjust the copy, not the font.
- The paragraph canvas can clip long copy. Keep it short and inspect the full-size result.
- `label:` is literal text. Do not pass unreviewed text containing `%` or other ImageMagick escapes.
