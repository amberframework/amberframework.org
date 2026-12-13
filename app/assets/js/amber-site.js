(() => {
  const reducedMotion = window.matchMedia('(prefers-reduced-motion: reduce)').matches;
  const menuButton = document.querySelector('[data-menu-button]');
  const menu = document.querySelector('[data-site-menu]');

  const setMenuOpen = (open) => {
    if (!menuButton || !menu) return;
    menuButton.setAttribute('aria-expanded', String(open));
    menuButton.setAttribute('aria-label', open ? 'Close navigation' : 'Open navigation');
    menu.toggleAttribute('data-open', open);
  };

  if (menuButton && menu) {
    menuButton.addEventListener('click', () => {
      setMenuOpen(menuButton.getAttribute('aria-expanded') !== 'true');
    });

    document.addEventListener('keydown', (event) => {
      if (event.key === 'Escape' && menuButton.getAttribute('aria-expanded') === 'true') {
        setMenuOpen(false);
        menuButton.focus();
      }
    });

    document.addEventListener('click', (event) => {
      if (menuButton.getAttribute('aria-expanded') !== 'true') return;
      if (!menu.contains(event.target) && !menuButton.contains(event.target)) setMenuOpen(false);
    });
  }

  document.querySelectorAll('[data-version-select]').forEach((select) => {
    select.addEventListener('change', (event) => {
      window.location.assign(event.currentTarget.value);
    });
  });

  document.querySelectorAll('[data-responsibility-select]').forEach((select) => {
    const panel = select.closest('.role-analogy-copy');
    const library = panel?.querySelector('[data-translation-library]');
    const title = panel?.querySelector('[data-translation-title]');
    const copy = panel?.querySelector('[data-translation-copy]');
    const chips = panel?.querySelector('[data-translation-chips]');
    if (!panel || !library || !title || !copy || !chips) return;

    const updateTranslation = () => {
      const profile = Array.from(library.querySelectorAll('[data-translation-profile]'))
        .find((candidate) => candidate.getAttribute('data-translation-profile') === select.value);
      if (!profile) return;

      title.textContent = profile.querySelector('[data-profile-title]')?.textContent || '';
      copy.textContent = profile.querySelector('[data-profile-copy]')?.textContent || '';
      chips.replaceChildren(...Array.from(profile.querySelectorAll('[data-profile-chips] span')).map((source) => {
        const chip = document.createElement('span');
        chip.textContent = source.textContent;
        return chip;
      }));
    };

    select.addEventListener('change', updateTranslation);
    updateTranslation();
  });

  document.querySelectorAll('[data-copy-page]').forEach((button) => {
    button.addEventListener('click', async () => {
      const url = button.getAttribute('data-raw-url');
      if (!url) return;

      const label = button.querySelector('[data-copy-label]') || button;
      const original = label.textContent;
      try {
        const response = await fetch(url, {credentials: 'same-origin'});
        if (!response.ok) throw new Error(`Request failed: ${response.status}`);
        await navigator.clipboard.writeText(await response.text());
        label.textContent = 'Copied';
      } catch (error) {
        console.error('Unable to copy documentation page', error);
        label.textContent = 'Copy failed';
      }

      window.setTimeout(() => {
        label.textContent = original;
      }, 1800);
    });
  });

  document.querySelectorAll('[data-open-docs-ai]').forEach((link) => {
    const provider = link.getAttribute('data-open-docs-ai');
    const title = link.getAttribute('data-docs-title') || 'Amber Framework documentation';
    const rawPath = link.getAttribute('data-raw-url');
    if (!provider || !rawPath) return;

    const rawUrl = new URL(rawPath, window.location.origin).toString();
    const prompt = `Read the Amber Framework documentation page “${title}” at ${rawUrl}. Help me understand or apply it, and cite the relevant section when answering.`;
    const baseUrls = {
      claude: 'https://claude.ai/new',
      chatgpt: 'https://chatgpt.com/',
      gemini: 'https://gemini.google.com/app'
    };
    const baseUrl = baseUrls[provider];
    if (!baseUrl) return;
    const destination = new URL(baseUrl);
    destination.searchParams.set('q', prompt);
    link.setAttribute('href', destination.toString());

    if (provider === 'gemini') {
      link.addEventListener('click', () => {
        const label = link.querySelector('[data-ai-link-label]');
        const original = label?.textContent || 'Copy + open Gemini';

        navigator.clipboard.writeText(prompt).then(() => {
          if (label) label.textContent = 'Copied — paste in Gemini';
        }).catch((error) => {
          console.error('Unable to copy the Gemini prompt', error);
          if (label) label.textContent = 'Gemini opened — copy page manually';
        });

        window.setTimeout(() => {
          if (label) label.textContent = original;
        }, 2800);
      });
    }
  });

  document.querySelectorAll('[data-relative-date]').forEach((label) => {
    const source = label.getAttribute('data-relative-date');
    if (!source) return;
    const published = new Date(`${source}T00:00:00Z`);
    const days = Math.max(0, Math.floor((Date.now() - published.getTime()) / 86400000));
    if (days === 0) label.textContent = 'today';
    else if (days === 1) label.textContent = '1 day ago';
    else if (days < 45) label.textContent = `${days} days ago`;
    else if (days < 730) label.textContent = `${Math.max(1, Math.round(days / 30))} months ago`;
    else label.textContent = `${Math.floor(days / 365)} years ago`;
  });

  const crystalKeywords = new Set([
    'abstract', 'alias', 'annotation', 'as', 'as?', 'begin', 'break', 'case',
    'class', 'def', 'do', 'else', 'elsif', 'end', 'ensure', 'enum', 'extend',
    'false', 'for', 'fun', 'if', 'in', 'include', 'instance_sizeof', 'is_a?',
    'lib', 'macro', 'module', 'next', 'nil', 'of', 'out', 'pointerof',
    'private', 'protected', 'require', 'rescue', 'return', 'select', 'self',
    'sizeof', 'struct', 'super', 'then', 'true', 'type', 'typeof', 'union',
    'unless', 'until', 'verbatim', 'when', 'while', 'with', 'yield'
  ]);

  const escapeCode = (value) => value
    .replaceAll('&', '&amp;')
    .replaceAll('<', '&lt;')
    .replaceAll('>', '&gt;');

  const highlightCrystal = (source) => {
    const tokenPattern = /#[^\n]*|"(?:\\.|[^"\\])*"|'(?:\\.|[^'\\])*'|:[a-zA-Z_]\w*[!?=]?|@[a-zA-Z_]\w*|\b\d+(?:\.\d+)?(?:_[a-z0-9]+)?\b|\b[A-Z][A-Za-z0-9_]*(?:::[A-Z][A-Za-z0-9_]*)*\b|\b[a-z_]\w*[!?=]?(?=\s*\()|=>|->|\.\.|&&|\|\||==|!=|<=|>=|\b[a-zA-Z_][a-zA-Z0-9_?]*\b/g;
    let highlighted = '';
    let cursor = 0;

    for (const match of source.matchAll(tokenPattern)) {
      const token = match[0];
      const index = match.index;
      highlighted += escapeCode(source.slice(cursor, index));

      let kind = '';
      if (token.startsWith('#')) kind = 'comment';
      else if (token.startsWith('"') || token.startsWith("'")) kind = 'string';
      else if (token.startsWith(':')) kind = 'symbol';
      else if (token.startsWith('@')) kind = 'variable';
      else if (/^\d/.test(token)) kind = 'number';
      else if (/^[A-Z]/.test(token)) kind = 'constant';
      else if (crystalKeywords.has(token)) kind = 'keyword';
      else if (/^\s*\(/.test(source.slice(index + token.length))) kind = 'function';
      else if (/^(=>|->|\.\.|&&|\|\||==|!=|<=|>=)$/.test(token)) kind = 'operator';

      highlighted += kind
        ? `<span class="token token-${kind}">${escapeCode(token)}</span>`
        : escapeCode(token);
      cursor = index + token.length;
    }

    return highlighted + escapeCode(source.slice(cursor));
  };

  document.querySelectorAll('code.language-crystal, code.language-cr, code.language-ruby').forEach((code) => {
    if (code.hasAttribute('data-highlighted')) return;
    code.innerHTML = highlightCrystal(code.textContent || '');
    code.setAttribute('data-highlighted', 'crystal');
  });

  const highlightTokens = (source, tokenPattern, classify) => {
    let highlighted = '';
    let cursor = 0;

    for (const match of source.matchAll(tokenPattern)) {
      const token = match[0];
      const index = match.index;
      highlighted += escapeCode(source.slice(cursor, index));
      const kind = classify(token, index, source);
      highlighted += kind
        ? `<span class="token token-${kind}">${escapeCode(token)}</span>`
        : escapeCode(token);
      cursor = index + token.length;
    }

    return highlighted + escapeCode(source.slice(cursor));
  };

  const highlightYamlScalar = (source) => highlightTokens(
    source,
    /#[^\n]*|"(?:\\.|[^"\\])*"|'(?:\\.|[^'\\])*'|\b(?:true|false|null|yes|no|on|off)\b|\b\d+(?:\.\d+)?\b/g,
    (token) => {
      if (token.startsWith('#')) return 'comment';
      if (token.startsWith('"') || token.startsWith("'")) return 'string';
      if (/^\d/.test(token)) return 'number';
      return 'keyword';
    }
  );

  const highlightYaml = (source) => source.split('\n').map((line) => {
    const key = line.match(/^(\s*(?:-\s+)?)([A-Za-z_][\w.-]*)(\s*:)(.*)$/);
    if (!key) return highlightYamlScalar(line);
    return `${escapeCode(key[1])}<span class="token token-constant">${escapeCode(key[2])}</span><span class="token token-operator">${escapeCode(key[3])}</span>${highlightYamlScalar(key[4])}`;
  }).join('\n');

  const webKeywords = new Set([
    'const', 'let', 'var', 'function', 'return', 'class', 'extends', 'export',
    'default', 'import', 'from', 'new', 'if', 'else', 'for', 'while', 'async',
    'await', 'true', 'false', 'null', 'undefined', 'this', 'static'
  ]);

  const highlightWebCode = (source) => highlightTokens(
    source,
    /\/\*[\s\S]*?\*\/|\/\/[^\n]*|"(?:\\.|[^"\\])*"|'(?:\\.|[^'\\])*'|`(?:\\.|[^`\\])*`|\b\d+(?:\.\d+)?\b|=>|===|!==|==|!=|<=|>=|&&|\|\||\b[A-Za-z_$][\w$]*\b/g,
    (token, index, fullSource) => {
      if (token.startsWith('//') || token.startsWith('/*')) return 'comment';
      if (/^["'`]/.test(token)) return 'string';
      if (/^\d/.test(token)) return 'number';
      if (webKeywords.has(token)) return 'keyword';
      if (/^(=>|===|!==|==|!=|<=|>=|&&|\|\|)$/.test(token)) return 'operator';
      if (/^\s*\(/.test(fullSource.slice(index + token.length))) return 'function';
      return '';
    }
  );

  const highlightMarkup = (source) => highlightTokens(
    source,
    /<!--[\s\S]*?-->|<%=?|%>|<\/?[A-Za-z][^>]*>|"(?:\\.|[^"\\])*"|'(?:\\.|[^'\\])*'/g,
    (token) => {
      if (token.startsWith('<!--')) return 'comment';
      if (token === '<%' || token === '<%=' || token === '%>') return 'operator';
      if (token.startsWith('<')) return 'constant';
      return 'string';
    }
  );

  const shellKeywords = new Set([
    'cd', 'curl', 'echo', 'env', 'export', 'for', 'in', 'do', 'done', 'if',
    'then', 'else', 'fi', 'case', 'esac', 'while', 'function', 'source'
  ]);

  const highlightShell = (source) => highlightTokens(
    source,
    /#[^\n]*|"(?:\\.|[^"\\])*"|'(?:\\.|[^'\\])*'|--?[A-Za-z][\w-]*|\$\{?[A-Za-z_][A-Za-z0-9_]*\}?|\b[A-Za-z_][A-Za-z0-9_]*\b/g,
    (token) => {
      if (token.startsWith('#')) return 'comment';
      if (/^["']/.test(token)) return 'string';
      if (token.startsWith('-')) return 'symbol';
      if (token.startsWith('$')) return 'variable';
      if (shellKeywords.has(token)) return 'keyword';
      return '';
    }
  );

  const highlighters = new Map([
    ['yaml', highlightYaml],
    ['json', highlightWebCode],
    ['javascript', highlightWebCode],
    ['css', highlightWebCode],
    ['html', highlightMarkup],
    ['ecr', highlightMarkup],
    ['bash', highlightShell],
    ['shell', highlightShell],
    ['sh', highlightShell],
    ['zsh', highlightShell],
    ['powershell', highlightShell],
    ['pwsh', highlightShell]
  ]);

  document.querySelectorAll('.code-window code').forEach((code) => {
    if (code.hasAttribute('data-highlighted')) return;
    const language = [...code.classList]
      .find((name) => name.startsWith('language-'))
      ?.replace('language-', '');
    const highlighter = highlighters.get(language);
    if (!highlighter) return;
    code.innerHTML = highlighter(code.textContent || '');
    code.setAttribute('data-highlighted', language);
  });

  const terminalDemo = document.querySelector('[data-terminal-demo]');
  if (terminalDemo) {
    const terminal = terminalDemo.querySelector('.terminal-demo');
    const lines = [...terminalDemo.querySelectorAll('[data-terminal-line]')];
    const replay = terminalDemo.querySelector('[data-terminal-replay]');
    const terminalUrl = terminalDemo.querySelector('[data-terminal-url]');
    const terminalScreen = terminalDemo.querySelector('[data-terminal-screen]');
    // Scroll just enough to keep the line being written in view, as a real
    // terminal does, whatever the window width or the reader's font size.
    // Lines not yet written still take their space, so this follows the
    // line rather than jumping to the bottom of the screen.
    let followedLine = null;
    // True while the followed line is out of view because the reader moved
    // the screen (wheel, touch, keyboard or scrollbar); a layout change then
    // leaves their position alone.
    let readerScrolledAway = false;
    const bottomEdge = () => {
      const screenBox = terminalScreen.getBoundingClientRect();
      const bottomPadding = parseFloat(window.getComputedStyle(terminalScreen).paddingBottom) || 0;
      return screenBox.bottom - bottomPadding;
    };
    const followLine = (line) => {
      if (!terminalScreen || !line) return;
      followedLine = line;
      readerScrolledAway = false;
      const overflow = line.getBoundingClientRect().bottom - bottomEdge();
      if (overflow > 0) terminalScreen.scrollTop += overflow;
    };
    if (terminalScreen) {
      // Every scroll, the reader's or ours, rechecks whether the followed
      // line is still in view. A screen that only changed size does not
      // scroll, so it never counts as the reader scrolling away.
      // Visibility uses the screen's whole box; the padding only sets where
      // followLine puts the line.
      terminalScreen.addEventListener('scroll', () => {
        if (!followedLine) return;
        const lineBox = followedLine.getBoundingClientRect();
        const screenBox = terminalScreen.getBoundingClientRect();
        readerScrolledAway = lineBox.bottom > screenBox.bottom + 1 || lineBox.top < screenBox.top - 1;
      }, {passive: true});
      // The screen changes height between layouts (it grows with its content
      // below 1060px and is fixed above), so follow the line again after a
      // resize unless the reader has scrolled it out of view.
      const refollow = () => {
        if (!readerScrolledAway) followLine(followedLine);
      };
      window.addEventListener('resize', refollow, {passive: true});
      if ('ResizeObserver' in window) new ResizeObserver(refollow).observe(terminalScreen);
    }
    const spinnerFrames = ['⠋', '⠙', '⠹', '⠸', '⠼', '⠴', '⠦', '⠧', '⠇', '⠏'];
    let timers = [];
    let runId = 0;

    const clearTimers = () => {
      timers.forEach((timer) => window.clearTimeout(timer));
      timers = [];
    };

    const wait = (milliseconds) => new Promise((resolve) => {
      timers.push(window.setTimeout(resolve, milliseconds));
    });

    const resetSession = () => {
      const wasOpen = terminalDemo.classList.contains('is-browser-open');
      terminalDemo.classList.remove('is-browser-open');
      terminal.classList.add('is-animating');
      terminalUrl?.classList.remove('is-activated');
      lines.forEach((line) => {
        line.classList.remove('is-active', 'is-complete');
        const output = line.querySelector('[data-terminal-output]');
        const state = line.querySelector('[data-terminal-state]');
        if (output) output.textContent = '';
        if (state) state.textContent = line.classList.contains('terminal-line-ready') ? '◆' : '⠋';
      });
      if (terminalScreen) terminalScreen.scrollTop = 0;
      followedLine = null;
      readerScrolledAway = false;
      return wasOpen;
    };

    const showCompleteSession = () => {
      clearTimers();
      runId += 1;
      terminal.classList.remove('is-animating');
      terminalDemo.dataset.terminalState = 'complete';
      lines.forEach((line) => {
        const output = line.querySelector('[data-terminal-output]');
        if (output) output.textContent = line.dataset.terminalText || '';
        line.classList.add('is-complete');
      });
      followLine(lines[lines.length - 1]);
      terminalDemo.classList.add('is-browser-open');
    };

    const typeLine = async (line, activeRun) => {
      const output = line.querySelector('[data-terminal-output]');
      const state = line.querySelector('[data-terminal-state]');
      const text = line.dataset.terminalText || '';
      const handTyped = line.dataset.terminalMode === 'typed';
      let frameIndex = 0;
      let characterIndex = 0;

      line.classList.add('is-active');
      followLine(line);

      while (characterIndex < text.length && activeRun === runId) {
        const burst = handTyped ? (characterIndex % 9 === 0 ? 2 : 1) : 3;
        characterIndex = Math.min(text.length, characterIndex + burst);
        if (output) output.textContent = text.slice(0, characterIndex);
        followLine(line);
        if (state && !line.classList.contains('terminal-line-ready')) {
          state.textContent = spinnerFrames[frameIndex % spinnerFrames.length];
          frameIndex += 1;
        }
        const rhythm = handTyped
          ? [34, 46, 28, 76, 38, 30, 112][characterIndex % 7]
          : 24;
        await wait(rhythm);
      }

      if (activeRun !== runId) return false;
      line.classList.remove('is-active');
      line.classList.add('is-complete');
      if (state && !line.classList.contains('terminal-line-ready')) state.textContent = '✓';
      await wait(handTyped ? 210 : 110);
      return activeRun === runId;
    };

    const openGeneratedApp = async (activeRun) => {
      terminalUrl?.classList.add('is-activated');
      await wait(420);
      if (activeRun !== runId) return;
      terminalDemo.classList.add('is-browser-open');
      terminalDemo.dataset.terminalState = 'complete';
      await wait(480);
      terminalUrl?.classList.remove('is-activated');
    };

    // Starts the replay once the demo scrolls into view; any replay that
    // starts first (the Replay button) makes it unnecessary.
    let terminalStartObserver = null;

    const replaySession = async () => {
      terminalStartObserver?.disconnect();
      terminalStartObserver = null;
      if (reducedMotion) {
        showCompleteSession();
        return;
      }

      clearTimers();
      runId += 1;
      const activeRun = runId;
      terminalDemo.dataset.terminalState = 'running';
      const wasOpen = resetSession();
      await wait(wasOpen ? 820 : 260);

      for (const line of lines) {
        if (!await typeLine(line, activeRun)) return;
      }

      await openGeneratedApp(activeRun);
    };

    replay?.addEventListener('click', replaySession);
    terminalUrl?.addEventListener('click', () => openGeneratedApp(runId));

    if (reducedMotion) {
      showCompleteSession();
    } else if ('IntersectionObserver' in window) {
      terminalDemo.dataset.terminalState = 'waiting';
      resetSession();
      const startObserver = new IntersectionObserver((entries) => {
        // A queued entry can arrive after a Replay click retired this
        // observer; only a still-armed observer starts the replay.
        if (terminalStartObserver !== startObserver) return;
        if (!entries.some((entry) => entry.isIntersecting)) return;
        replaySession();
      }, {rootMargin: '0px 0px -50% 0px', threshold: 0});
      terminalStartObserver = startObserver;
      startObserver.observe(terminalDemo);
    } else {
      replaySession();
    }
  }

  document.querySelectorAll('[data-application-types]').forEach((section) => {
    const choices = [...section.querySelectorAll('[data-application-choice]')];
    const activate = (choice) => {
      const application = choice?.getAttribute('data-application-choice') || 'web';
      section.setAttribute('data-active-application', application);
      choices.forEach((candidate) => candidate.classList.toggle('is-centered', candidate === choice));
    };

    choices.forEach((choice) => {
      choice.addEventListener('pointerenter', (event) => {
        if (event.pointerType !== 'touch') activate(choice);
      });
      choice.addEventListener('focusin', () => activate(choice));
    });

    section.addEventListener('pointerleave', (event) => {
      if (event.pointerType !== 'touch') activate(choices[0]);
    });

    if ('IntersectionObserver' in window && window.matchMedia('(max-width: 820px)').matches) {
      const visibleRatios = new Map(choices.map((choice) => [choice, 0]));
      const centeredChoiceObserver = new IntersectionObserver((entries) => {
        entries.forEach((entry) => {
          visibleRatios.set(entry.target, entry.isIntersecting ? entry.intersectionRatio : 0);
        });
        const centered = [...visibleRatios.entries()].sort((a, b) => b[1] - a[1])[0];
        if (centered?.[1] > 0) activate(centered[0]);
      }, {rootMargin: '-28% 0px -28% 0px', threshold: [0.15, 0.35, 0.6]});
      choices.forEach((choice) => centeredChoiceObserver.observe(choice));
    }
  });

  const liveProof = document.querySelector('[data-live-proof]');
  if (liveProof && 'WebSocket' in window) {
    const label = liveProof.querySelector('[data-live-proof-label]');
    let retryTimer = 0;
    let liveSocket;

    const setLiveState = (state, message) => {
      liveProof.dataset.state = state;
      if (label) label.textContent = message;
    };

    const connectLiveProof = () => {
      window.clearTimeout(retryTimer);
      const protocol = window.location.protocol === 'https:' ? 'wss' : 'ws';
      liveSocket = new WebSocket(`${protocol}://${window.location.host}/ws`);

      liveSocket.addEventListener('open', () => {
        setLiveState('joining', 'Connected. Joining the live Amber channel…');
        liveSocket.send(JSON.stringify({event: 'join', topic: 'site:proof', payload: {}}));
        liveSocket.send(JSON.stringify({event: 'message', topic: 'site:proof', subject: 'site:probe', payload: {}}));
      });

      liveSocket.addEventListener('message', ({data}) => {
        try {
          const message = JSON.parse(data);
          if (message.topic !== 'site:proof') return;
          const connections = message.payload?.connections;
          const suffix = connections ? ` · ${connections} connected now` : '';
          setLiveState('live', `Live through Amber WebSockets${suffix}`);
        } catch (_error) {
          // Ignore unrelated non-JSON frames; the proof waits for a channel event.
        }
      });

      liveSocket.addEventListener('close', () => {
        setLiveState('reconnecting', 'Live channel paused. Reconnecting…');
        retryTimer = window.setTimeout(connectLiveProof, 2500);
      });

      liveSocket.addEventListener('error', () => {
        setLiveState('reconnecting', 'Live channel unavailable. Retrying…');
      });
    };

    connectLiveProof();
    window.addEventListener('pagehide', () => {
      window.clearTimeout(retryTimer);
      liveSocket?.close();
    }, {once: true});
  }

  if (!reducedMotion && 'IntersectionObserver' in window) {
    document.body.classList.add('motion-ready');
    const observer = new IntersectionObserver((entries) => {
      entries.forEach((entry) => {
        if (!entry.isIntersecting) return;
        entry.target.classList.add('is-visible');
        observer.unobserve(entry.target);
      });
    }, {rootMargin: '0px 0px -8% 0px', threshold: 0.08});

    document.querySelectorAll('.reveal').forEach((element) => observer.observe(element));
  } else {
    document.querySelectorAll('.reveal').forEach((element) => element.classList.add('is-visible'));
  }

  if (!reducedMotion) {
    document.querySelectorAll('[data-tilt]').forEach((card) => {
      card.addEventListener('pointermove', (event) => {
        if (event.pointerType === 'touch') return;
        const rect = card.getBoundingClientRect();
        const x = (event.clientX - rect.left) / rect.width;
        const y = (event.clientY - rect.top) / rect.height;
        card.style.setProperty('--tilt-y', `${(x - 0.5) * 4.5}deg`);
        card.style.setProperty('--tilt-x', `${(0.5 - y) * 4.5}deg`);
      });

      card.addEventListener('pointerleave', () => {
        card.style.setProperty('--tilt-x', '0deg');
        card.style.setProperty('--tilt-y', '0deg');
      });
    });

    document.querySelectorAll('[data-crystal-field]').forEach((field) => {
      let frame = 0;
      const update = (x, y) => {
        window.cancelAnimationFrame(frame);
        frame = window.requestAnimationFrame(() => {
          field.style.setProperty('--field-x', `${x}px`);
          field.style.setProperty('--field-y', `${y}px`);
        });
      };

      field.addEventListener('pointermove', (event) => {
        const rect = field.getBoundingClientRect();
        const x = ((event.clientX - rect.left) / rect.width - 0.5) * 24;
        const y = ((event.clientY - rect.top) / rect.height - 0.5) * 18;
        update(x, y);
      });

      field.addEventListener('pointerleave', () => update(0, 0));
      window.addEventListener('scroll', () => {
        const rect = field.getBoundingClientRect();
        const progress = Math.max(-1, Math.min(1, -rect.top / Math.max(rect.height, 1)));
        update(0, progress * 16);
      }, {passive: true});
    });
  }
})();
