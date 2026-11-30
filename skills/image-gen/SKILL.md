---
name: image-gen
description: Generate images locally with the image CLI and Krea 2 Turbo. Use for image generation, prompt refinement, and consistent illustration sets without a hosted image service.
compatibility: Requires the image command and access to the local stable-diffusion.cpp server.
---

# local image generation

## command

The installed `image` command uses Krea 2 Turbo on the local stable-diffusion.cpp server. Use it instead of installing another inference stack.

```bash
image -h
image -o /tmp/art.png -s 768x864 'your image prompt'
image -o /tmp/preview.png -s 1024x576 'your image prompt'
```

The CLI generates PNG only. Keep it as the lossless master and convert delivery copies to AVIF locally when needed.

## resolution and runtime

The local RTX A2000 has 12 GB VRAM. User measurements: `1024x578` took 36 seconds; `2048x2048` took 5 minutes 50 seconds. Times vary with load and settings.

- Start near `1024x576` for quick landscape drafts. Turbo supports up to 2k resolution.
- Run one generation request at a time. Requests share one GPU.
- Give the shell tool enough time: about 180 seconds for a small draft and at least 420 seconds for a 2k image. A sequential batch needs the total time for all images.
- A client timeout might not stop server generation. Check before submitting the same request again.

## krea prompts

Use one clear natural-language paragraph. Long, useful descriptions work well; keyword piles are not necessary.

- Describe the subject and action, medium, composition, palette, and lighting.
- Keep each subject's attributes together. Preserve the requested medium and spatial relationships.
- Add useful detail, not unrelated props. Lightly refine prompts that are already detailed.
- For a set, reuse the style paragraph, size, palette, framing, and lighting. Change only the scene.
- Put exact visible words in quotes. Inspect them: generated paragraphs can contain spelling errors.
- When exact typography matters, generate the art without text and add the text locally. Request no lettering, logos, watermarks, or frames in the art.

Read the local prompt guide (`~/docs/krea-2/docs/prompting.md`) and expansion instructions (`~/docs/krea-2/docs/expansion.txt`) when more prompt detail is needed.

The optional magazine-card recipe is in `references/magazine-layout.md`. It is not the default style for other image requests.
