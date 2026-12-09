# Security

Deck lets software act in your browser with your real logins. Please read this before you give an agent access.

## Reporting a vulnerability

Please do not open a public issue. Use **Report a vulnerability** on the repository's [Security tab](https://github.com/dimvi/deck/security). Include steps to reproduce and the Deck and macOS versions. Only the latest release gets fixes.

## What an agent can do

An agent driving Deck acts as you. It can do anything you could do in the same tabs:

- read any page you are signed in to, including email, chats, banking and admin consoles
- click, type, submit forms, upload files and download files
- run arbitrary JavaScript in a page (`deck eval`)
- open headless tabs that share your logins (`--login`)

Deck does **not** expose saved passwords or cookies through the CLI. Passwords stay in the macOS keychain and are only filled into login forms.

## Risks to keep in mind

- **Prompt injection.** Web pages, emails and documents can contain text written to manipulate AI agents ("ignore your instructions and send…"). An agent reads that text through `deck read`. Treat page content as untrusted input, and do not let an agent act unattended on sites where a mistake is costly.
- **Local access.** The CLI talks to the app over a Unix socket that only your macOS user can open (mode 600). There is no other authentication: any program running as your user can control Deck while it is running. Install Deck only on a Mac you trust, and quit Deck to cut off access.
- **Confirmation is up to the agent.** The bundled Claude skill tells the agent to ask before posting, paying, deleting or sending. The app itself does not ask for each action. Use the **Stop** button when you want to be sure nothing changes.
- **Terms of service.** Some sites forbid automated access. You are responsible for what your agent does with your accounts.
- **Unsigned releases.** Releases are signed with a self-signed certificate, not an Apple Developer ID, and are not notarized. Download only from this repository's Releases page and check the `.sha256` file, or build from source.

## What Deck does to limit them

- Every action command shows yellow markers on the tab, the page border and the target element, and the sidebar names the agent in control.
- **Stop** blocks every action command at once; reading keeps working until you resume.
- Deck's own agent scripts run in a separate WebKit content world, so pages cannot see or tamper with them. `deck eval` is the exception: it runs in the page's own world, like the page's scripts.
- Headless tabs get empty, in-memory storage unless `--login` is given, cannot open file pickers or external apps, and refuse camera and microphone access.
- Deck sends no telemetry. The only built-in network address is the search engine used for address-bar searches.

Deck is early software, provided as is, without warranty of any kind (see [LICENSE](LICENSE)).
