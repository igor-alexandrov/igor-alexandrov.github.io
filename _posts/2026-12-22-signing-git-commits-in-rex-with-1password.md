---
title: Remote Git signing with 1Password and Rex
description: How I forward my Mac's 1Password SSH agent to a persistent Rex session on Linux over Tailscale and keep local Git signing working on both machines.
layout: post
tags:
  - Git
  - SSH
  - 1Password
  - Rex
  - Tailscale
featured: true
hidden: false
toc: true
---

![A laptop with a keyhole icon connected to a workstation showing a verified Git commit.](/assets/images/posts/2026-12-22/remote-git-signing.webp)

When I connected to my Linux workstation from my Mac using [Rex](https://www.superlogical.com/rex) and tried to sign a Git commit, 1Password asked me to approve it on the Linux workstation. Quite convenient if you are sitting in front of it. But then why would you connect to it remotely?

In this post I will show you how I forwarded the 1Password SSH agent from my Mac to the workstation and made it available in Rex even after reconnecting.

<!--more-->

I have 1Password installed on my Mac (Scout) and on my Linux workstation (Outpost). On both computers I use the same Ed25519 key to [sign Git commits](https://developer.1password.com/docs/ssh/git-commit-signing/). Besides working on Outpost directly, I use it as a remote host for Claude Code and Codex. With either of them, when I start a remote session from Scout, 1Password asks me to authorize commit signing on Scout. I expected exactly the same behavior from Rex.

A couple of days ago I was trying to explain to Codex that my SSH key was unavailable in Rex. To demonstrate this I ran `ssh-add -l` and sent the output to Codex. Both my SSH keys were there.

After trying several commands suggested by Codex I had to be a bit more specific.

> They all request authorization on Outpost

## SSH agent forwarding

I already had SSH agent forwarding configured on Scout. Both computers are in my Tailscale network and my `~/.ssh/config` file looks similar to the one below (I changed the hostname and added an alias to make it shorter).

<pre class="language-bash"><code>
Host outpost-signing
  HostName outpost.example.ts.net
  User igor
  ForwardAgent yes
  IdentityAgent "~/Library/Group Containers/2BUA8C4S2C.com.1password/t/agent.sock"
</code></pre>

If you connect to Outpost via SSH from Scout and check the value of the `SSH_AUTH_SOCK` environment variable you will get something similar to this.

<pre class="language-bash"><code>
$ ssh outpost-signing
$ echo "$SSH_AUTH_SOCK"
/tmp/ssh-XXXXXXXXXX/agent.12345
</code></pre>

Now let's do the same in Rex. Same user, same Linux workstation.

<pre class="language-bash"><code>
$ echo "$SSH_AUTH_SOCK"
/home/igor/.1password/agent.sock
$ echo "$SSH_TTY"

$ git config --get gpg.ssh.program
/opt/1Password/op-ssh-sign
</code></pre>

As you can see, I managed to check the one thing that was of no use to me in this particular case – the list of my SSH keys. In the first case I got it from 1Password running on Scout, in the second one from 1Password running on Outpost.

What I like about [Rex](https://www.superlogical.com/rex/docs/what-is-rex) is that I can disconnect from Outpost and later on continue working in the same terminal. Which also means that whatever I do with my SSH connection in the first terminal, the shell in the second one is already running with `SSH_AUTH_SOCK` set to `/home/igor/.1password/agent.sock`.

## First try

Since both terminals are on the same machine and I am logged in as the same user, what prevents me from using the socket from the first terminal in the second one?

I left the first terminal open, copied the value of `SSH_AUTH_SOCK` and tried to create an empty commit in Rex.

<pre class="language-bash"><code>
(
  export SSH_AUTH_SOCK=/tmp/ssh-XXXXXXXXXX/agent.12345
  cd "$(mktemp -d)" || exit 1
  git init -q
  git -c gpg.ssh.program=ssh-keygen commit --allow-empty -S -m "Rex signing test"
)
</code></pre>

It worked! I got an authorization request on Scout.

There are actually two changes in the example above. Besides setting `SSH_AUTH_SOCK` I changed the program Git uses to sign commits. If you take a look at the [1Password documentation](https://developer.1password.com/docs/ssh/agent/forwarding/#use-case-remote-workstation) you will find out that `op-ssh-sign` checks for the presence of both `SSH_AUTH_SOCK` and `SSH_TTY`. And, as you probably noticed, the result of `echo "$SSH_TTY"` in Rex was an empty string.

I already had `gpg.format` set to `ssh` and my public key specified in `user.signingkey`. So I could use `ssh-keygen` to sign the commit via the forwarded agent. I passed `gpg.ssh.program` as a parameter to `git commit` since I still wanted to use `op-ssh-sign` when working on Outpost directly.

## How to automate this?

I use Rex to be able to close the terminal on my Mac whenever I want. Now, in order to use Rex I have to keep one more terminal open on my Mac. Besides this, each time I reconnect to Outpost I have to copy and paste the new value of `SSH_AUTH_SOCK` to all the terminals I have open in Rex.

The second problem can be solved with one line of code.

<pre class="language-bash"><code>
ln -sfn "$SSH_AUTH_SOCK" "$HOME/.ssh/scout-agent.sock"
</code></pre>

I can run this command on Outpost every time I connect to it from Scout. The socket will be different each time, but I can use `/home/igor/.ssh/scout-agent.sock` in all my Rex terminals, including the ones I opened yesterday.

As for the first problem, I still need an open SSH connection. So I decided to start it in the background on my Mac. Below is the content of my `~/.local/bin/outpost-agent-bridge` file on Scout.

<pre class="language-bash"><code>
#!/bin/bash
set -eu

exec /usr/bin/ssh \
  -A -T \
  -o BatchMode=yes \
  -o ConnectTimeout=10 \
  -o ServerAliveInterval=15 \
  -o ServerAliveCountMax=3 \
  -o ControlMaster=no \
  -o ControlPath=none \
  outpost-signing '
    set -eu
    test -S "${SSH_AUTH_SOCK:-}" || exit 1
    ln -sfn "$SSH_AUTH_SOCK" "$HOME/.ssh/scout-agent.sock"
    exec sleep infinity
  '
</code></pre>

Why do I need `sleep infinity`? Try to remove this line. As soon as `ln` creates the symlink, the remote command will finish and SSH will close the connection. You will end up with a perfectly valid symlink to a socket that no longer exists.

By the way, when I tried to run the script for the first time I got the following error.

<pre class="language-bash"><code>
/Users/igor/.local/bin/outpost-agent-bridge: line 13: unexpected EOF while looking for matching `''
</code></pre>

Pay attention to the opening single quote right after `outpost-signing` and the closing one on the last line of the script. I want both `$SSH_AUTH_SOCK` and `$HOME` to be evaluated on Outpost. Even though my username is the same on both computers, my home directory on Scout is `/Users/igor` and on Outpost it is `/home/igor`.

Before configuring macOS to run the script in the background I ran it manually on Scout.

<pre class="language-bash"><code>
chmod +x ~/.local/bin/outpost-agent-bridge
~/.local/bin/outpost-agent-bridge
</code></pre>

Now you can use the same `ssh-add -l` command on Outpost. This time we explicitly specify which socket to use.

<pre class="language-bash"><code>
SSH_AUTH_SOCK="$HOME/.ssh/scout-agent.sock" ssh-add -l
</code></pre>

<figure>
  <figcaption>SSH agent forwarding</figcaption>
  <em>I use this setup on my own workstation. Any process on Outpost that has access to the <a href="https://man.openbsd.org/ssh#A">forwarded socket</a> can ask my agent to use the keys, including for SSH authentication. Which requests I have to approve depends on my 1Password settings. I wouldn't do this on a shared server.</em>
</figure>

### macOS configuration

I stopped the script with `Ctrl+C`. I want macOS to start it when I log in and restart it if the SSH connection is lost. For this purpose I created a file called `~/Library/LaunchAgents/com.igor.outpost-agent-bridge.plist` on Scout.

<pre class="language-markup"><code>
&lt;?xml version="1.0" encoding="UTF-8"?&gt;
&lt;plist version="1.0"&gt;
&lt;dict&gt;
    &lt;key&gt;Label&lt;/key&gt;
    &lt;string&gt;com.igor.outpost-agent-bridge&lt;/string&gt;
    &lt;key&gt;ProgramArguments&lt;/key&gt;
    &lt;array&gt;
        &lt;string&gt;/Users/igor/.local/bin/outpost-agent-bridge&lt;/string&gt;
    &lt;/array&gt;
    &lt;key&gt;RunAtLoad&lt;/key&gt;
    &lt;true/&gt;
    &lt;key&gt;KeepAlive&lt;/key&gt;
    &lt;true/&gt;
    &lt;key&gt;ThrottleInterval&lt;/key&gt;
    &lt;integer&gt;15&lt;/integer&gt;
&lt;/dict&gt;
&lt;/plist&gt;
</code></pre>

Don't forget to change the absolute path to the script in `ProgramArguments`. After this you can load the configuration and check the status of the job.

<pre class="language-bash"><code>
plist="$HOME/Library/LaunchAgents/com.igor.outpost-agent-bridge.plist"
plutil -lint "$plist"
launchctl bootstrap "gui/$(id -u)" "$plist"
launchctl print "gui/$(id -u)/com.igor.outpost-agent-bridge"
</code></pre>

`ServerAliveInterval` and `ServerAliveCountMax` in the script above allow the SSH client to detect that Outpost is unavailable and exit. With `KeepAlive` enabled, `launchd` will start the script again. Once the connection is established, the symlink on Outpost will point to the new socket.

If for any reason you want to stop forwarding, run the command below on your Mac.

<pre class="language-bash"><code>
launchctl bootout "gui/$(id -u)/com.igor.outpost-agent-bridge"
</code></pre>

### Outpost configuration

At this point I could sign a commit from Rex specifying both `SSH_AUTH_SOCK` and `gpg.ssh.program` manually. I opened a new terminal in Rex and tried to sign a commit without specifying anything. 1Password asked me to approve it on Outpost again.

<pre class="language-bash"><code>
$ echo "$SSH_AUTH_SOCK"
/home/igor/.1password/agent.sock
$ git config --show-origin --get gpg.ssh.program
file:/home/igor/.config/git/config      /opt/1Password/op-ssh-sign
$ grep -n SSH_AUTH_SOCK ~/.zshrc
114:#    "IdentityAgent SSH_AUTH_SOCK" in ~/.ssh/config makes git follow it, and
117:  export SSH_AUTH_SOCK="$HOME/.1password/agent.sock"
</code></pre>

As you can see, on line _117_ of my `~/.zshrc` I explicitly set the path to the local 1Password socket. And I still need this line.

How can I tell if I am running Zsh in Rex? For some reason `REX_SESSION`, the first variable I tried to use, was empty. However, `REX_BLOCK` was set in all the terminals I checked. So I added the following code **at the very end** of my `~/.zshrc` on Outpost.

<pre class="language-bash"><code>
if [[ -n "$REX_BLOCK" &amp;&amp; -z "$SSH_CONNECTION" ]]; then
  export SSH_AUTH_SOCK="$HOME/.ssh/scout-agent.sock"

  () {
    local n=${GIT_CONFIG_COUNT:-0}
    export "GIT_CONFIG_KEY_${n}=gpg.ssh.program"
    export "GIT_CONFIG_VALUE_${n}=ssh-keygen"
    export GIT_CONFIG_COUNT=$((n + 1))
  }
fi
</code></pre>

The first part is pretty straightforward. If I am in Rex and `SSH_CONNECTION` is empty, I use the symlink created by the script on my Mac.

The second part deserves some explanation. Git allows you to [pass configuration options via environment variables](https://git-scm.com/docs/git-config#Documentation/git-config.txt-GITCONFIGCOUNT). E.g. if you want to pass one option, you set `GIT_CONFIG_COUNT` to `1` and specify the name and the value of the option in `GIT_CONFIG_KEY_0` and `GIT_CONFIG_VALUE_0` accordingly. In the example above I simply add one more option to whatever is already configured. The anonymous Zsh function allows me to keep `n` local.

Let's open a new terminal in Rex and try to commit something.

<pre class="language-bash"><code>
$ echo "$SSH_AUTH_SOCK"
/home/igor/.ssh/scout-agent.sock
$ git config --get gpg.ssh.program
ssh-keygen
$ (
  cd "$(mktemp -d)" || exit 1
  git init -q
  git commit --allow-empty -S -m "Automated Rex signing test"
)
[master (root-commit) 76a7ce0] Automated Rex signing test
</code></pre>

## Conclusions

I use the same Git configuration for all my projects on Outpost. I can even open the same project in two terminals and depending on which one I use to run `git commit`, approve it on two different computers.

There is one drawback in my implementation. If I sit in front of Outpost and open Rex on Outpost, where do you think I will have to approve the commit? On my Mac. So when I work on Outpost directly I still use a regular terminal.
