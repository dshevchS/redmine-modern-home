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

  const initialize = () => {
    setDefaultAssignee();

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
