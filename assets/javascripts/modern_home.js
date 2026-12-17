(() => {
  const setDefaultAssignee = () => {
    const marker = document.querySelector('.modern-home-default-assignee[data-user-id]');
    const assignee = document.getElementById('issue_assigned_to_id');
    if (!marker || !assignee || assignee.value) return;

    const userId = marker.dataset.userId;
    if (!Array.from(assignee.options).some(option => option.value === userId)) return;

    assignee.value = userId;
    assignee.dispatchEvent(new Event('change', { bubbles: true }));
  };

  const highlightUnreadIssues = () => {
    document.querySelectorAll('.modern-home-assigned-issues[data-unread-issue-ids]').forEach(container => {
      const unreadIds = new Set(container.dataset.unreadIssueIds.split(',').filter(Boolean));
      container.querySelectorAll('tbody tr').forEach(row => {
        const link = row.querySelector('a[href*="/issues/"]');
        const match = link?.getAttribute('href')?.match(/\/issues\/(\d+)(?:[/?#]|$)/);
        if (match && unreadIds.has(match[1])) {
          row.classList.add('modern-home-unread');
        }
      });

      if (container.dataset.clickHandlerAttached) return;

      container.dataset.clickHandlerAttached = 'true';
      container.addEventListener('click', event => {
        const link = event.target.closest('a[href*="/issues/"]');
        if (link) link.closest('tr')?.classList.remove('modern-home-unread');
      });
    });
  };

  const initColorPreferencePicker = () => {
    const select = document.querySelector('select[data-modern-home-color-select]');
    const swatches = Array.from(document.querySelectorAll('[data-modern-home-swatch]'));
    if (!select || swatches.length === 0) return;

    const applyPreview = key => {
      const swatch = swatches.find(btn => btn.dataset.modernHomeSwatch === key);
      swatches.forEach(btn => btn.classList.toggle('is-active', btn === swatch));
      if (!swatch) return;

      const root = document.documentElement;
      const hex = swatch.dataset.hex;
      const rgb = swatch.dataset.rgb;
      const accentHex = swatch.dataset.accentHex;
      const headerHover = swatch.dataset.headerHover;
      const heroKicker = swatch.dataset.heroKicker;
      const heroRing = swatch.dataset.heroRing;

      root.style.setProperty('--corporate-primary-rgb', rgb);
      root.style.setProperty('--corporate-primary', hex);
      root.style.setProperty('--corporate-accent', accentHex);
      root.style.setProperty('--corporate-soft', `rgba(${rgb}, 0.07)`);
      root.style.setProperty('--corporate-shadow', `0 8px 24px rgba(${rgb}, 0.08)`);
      root.style.setProperty('--corporate-header-hover', headerHover);
      root.style.setProperty('--color-current-marker', accentHex);
      root.style.setProperty('--user-main-color', hex);
      root.style.setProperty('--user-main-color-rgb', rgb);
      root.style.setProperty('--user-accent-color', accentHex);
      root.style.setProperty('--user-hero-kicker', heroKicker);
      root.style.setProperty('--user-hero-ring', heroRing);
    };

    swatches.forEach(btn => {
      btn.addEventListener('click', () => {
        const key = btn.dataset.modernHomeSwatch;
        select.value = key;
        applyPreview(key);
      });
    });

    select.addEventListener('change', () => applyPreview(select.value));
  };

  const initialize = () => {
    setDefaultAssignee();
    initColorPreferencePicker();

    const content = document.querySelector('#content') || document.body;
    if (document.body.classList.contains('controller-issues') &&
        document.body.classList.contains('action-new')) {
      new MutationObserver(setDefaultAssignee).observe(content, {
        childList: true,
        subtree: true
      });
    }

    if (document.querySelector('.modern-home-assigned-issues')) {
      highlightUnreadIssues();
      new MutationObserver(highlightUnreadIssues).observe(content, {
        childList: true,
        subtree: true
      });
    }
  };

  if (document.readyState === 'loading') {
    document.addEventListener('DOMContentLoaded', initialize, { once: true });
  } else {
    initialize();
  }
})();
