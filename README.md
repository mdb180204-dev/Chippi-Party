# Chippi-Party
Chippi Party Voice Room App


## Room Music (Feature Branch)

- Room Owners can share a YouTube video through the embedded YouTube player.
- Room Owners can select a local audio file and publish it into the live Agora room.
- Playback commands and track metadata are synchronized through Firestore room state.
- Audio file bytes remain on the host device; they are not uploaded to Firebase Storage or Firestore.
- YouTube video playback uses the embedded player and does not download or extract video/audio.
