# Images the user provided

This build has no tool that can resize an image, strip its metadata or turn it into base64, and it must
not guess one. So it does not embed photos.

When the user gives images, treat them as content that belongs on the page:

- Say plainly, before building, that this build cannot embed the images, and that the full plugin can.
- Build the page with a `<figure>` where each image would go, with a visible note that the image is
  not included, an `alt` that describes what the user said about it, and a `<figcaption>`. Take names,
  places and dates only from what the user said.
- Never write, complete or repair base64 from memory, never invent an image address, never replace a
  photo with a drawing, and never fetch a private or signed-in address to get the picture.
- Do not say that a publisher forbids images. The limit here is this build.
