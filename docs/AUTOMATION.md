# Automation

The app registers the `freeflow` URL scheme. Commands target the owning application bundle identifier, never a PID. Values must be URL-encoded. Examples:

```sh
open 'freeflow://volume?app=com.spotify.client&value=0.4'
open 'freeflow://mute?app=com.spotify.client&value=true'
open 'freeflow://route?app=com.spotify.client&value=default'
open 'freeflow://profile?value=Work'
```

For a pinned output, pass its persistent UID as the route value. Volume accepts finite values from 0 to 1; mute accepts true or false. Commands update saved controls even if the application is inactive. Unknown commands and duplicate query parameters are rejected. Profile commands apply an existing local profile.

These URLs can be invoked from a Shortcuts Open URLs action or a shell. Native App Intents are not required by this URL-based interface. Delivery through Launch Services and profile application need manual acceptance in the installed build. As with other local automation interfaces, another local application can invoke these commands; no audio content is exposed.
