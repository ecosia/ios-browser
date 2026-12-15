# AI Chat

How people reach and use Ecosia's AI Chat inside the app: a web product shown in the browser, wrapped in native app UI.

## Language

**AI Chat**:
Ecosia's conversational AI product, served as a web page under the `/ai-chat` path of the Ecosia host the app is set to.
_Avoid_: AIC, AI search, chat page

**Browser chrome**:
The native bars around web content: the address toolbar together with the navigation toolbar.
_Avoid_: address bar (when both bars are meant), app navigation, browser bars

**Address toolbar**:
The native bar holding the URL and search field.
_Avoid_: URL bar, omnibox (the omnibox is the new tab page's search field)

**Navigation toolbar**:
The native bar holding back, forward, tabs and menu.
_Avoid_: bottom bar, tab bar

**Focused chat**:
AI Chat shown with the browser chrome hidden.
_Avoid_: fullscreen chat, chrome-less mode, immersive mode

**Entry point**:
A place in the app from which a person starts a chat, such as the new tab page, an autocomplete suggestion, the results page's Chat tab or an AI overview.
_Avoid_: trigger, origin

**Page patch**:
CSS or JS that the app injects into AI Chat to stand in for a change that would really be made in the web product; it never ships.
_Avoid_: hack, web override, user script

**Answer experience variant**:
One of the approaches to showing AI Chat being explored and compared, selectable in the app's debug settings.
_Avoid_: mode, experiment (an experiment is an Unleash-controlled rollout)
