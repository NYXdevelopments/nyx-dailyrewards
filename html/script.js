const app = document.getElementById('app');
const rewardStack = document.getElementById('rewardStack');
const statusPill = document.getElementById('statusPill');
const serverLabel = document.getElementById('serverLabel');
const title = document.getElementById('title');
const rewardToast = document.getElementById('rewardToast');
const toastTitle = document.getElementById('toastTitle');
const toastMessage = document.getElementById('toastMessage');

let currentState = null;
let resourceName = typeof GetParentResourceName === 'function' ? GetParentResourceName() : 'nyx-dailyrewards';
let toastTimer = null;
let liveTimer = null;

function post(name, data = {}) {
    return fetch(`https://${resourceName}/${name}`, {
        method: 'POST',
        headers: { 'Content-Type': 'application/json; charset=UTF-8' },
        body: JSON.stringify(data)
    }).then((response) => response.json());
}

function secondsToClock(seconds) {
    const safe = Math.max(0, Number(seconds) || 0);
    const hours = Math.floor(safe / 3600);
    const minutes = Math.floor((safe % 3600) / 60);
    const secs = safe % 60;

    if (hours > 0) return `${hours}h ${minutes}m`;
    if (minutes > 0) return `${minutes}m ${secs}s`;
    return `${secs}s`;
}

function rewardMeta(reward) {
    if (reward.type === 'cash') {
        return reward.account === 'bank' ? 'Bank balance' : 'Cash money';
    }

    return reward.name || 'Inventory item';
}

function stateLabel(rewardState) {
    if (rewardState.claimed) return 'Done';
    if (rewardState.available) return 'Ready';
    return 'Locked';
}

function setCurrentState(state) {
    currentState = state;

    if (!currentState || !currentState.stats) {
        return;
    }

    currentState.syncedAt = Date.now();
    currentState.baseStats = {
        totalSeconds: Number(currentState.stats.totalSeconds) || 0,
        todaySeconds: Number(currentState.stats.todaySeconds) || 0
    };
}

function applyLiveTime() {
    if (!currentState || !currentState.stats || !currentState.baseStats) {
        return;
    }

    const elapsed = Math.floor((Date.now() - currentState.syncedAt) / 1000);
    const threshold = Number(currentState.stats.thresholdSeconds) || 0;
    const totalSeconds = currentState.baseStats.totalSeconds + elapsed;
    const todaySeconds = currentState.baseStats.todaySeconds + elapsed;
    const remaining = Math.max(threshold - todaySeconds, 0);

    currentState.stats.totalSeconds = totalSeconds;
    currentState.stats.todaySeconds = todaySeconds;
    currentState.hour.remaining = remaining;

    if (!currentState.hour.claimed && remaining <= 0) {
        currentState.hour.available = true;
    }
}

function startLiveTimer() {
    if (liveTimer) {
        clearInterval(liveTimer);
    }

    liveTimer = setInterval(() => {
        if (app.classList.contains('is-hidden')) {
            return;
        }

        applyLiveTime();
        render();
    }, 1000);
}

function stopLiveTimer() {
    if (!liveTimer) {
        return;
    }

    clearInterval(liveTimer);
    liveTimer = null;
}

function cardClass(rewardState) {
    if (rewardState.claimed) return 'task-card is-claimed';
    if (rewardState.available) return 'task-card is-ready';
    return 'task-card';
}

function rewardMarkup(reward) {
    const icon = reward.type === 'cash' ? '$' : reward.label.slice(0, 1).toUpperCase();

    return `
        <article class="reward-item">
            <div class="reward-icon">${icon}</div>
            <div>
                <strong>${reward.label}</strong>
                <small>${rewardMeta(reward)}</small>
            </div>
            <div class="amount">x${reward.amount}</div>
        </article>
    `;
}

function progressMarkup(rewardState) {
    if (!currentState || !currentState.stats || rewardState.title !== currentState.hour.title) {
        return '';
    }

    const stats = currentState.stats;
    const progress = Math.min((stats.todaySeconds / stats.thresholdSeconds) * 100, 100);
    const label = rewardState.available ? 'Unlocked' : secondsToClock(rewardState.remaining);

    return `
        <div class="task-foot">
            <div class="meter"><span style="width: ${progress}%"></span></div>
            <div class="stat-line"><span>${rewardState.available ? 'Status' : 'Remaining'}</span><strong>${label}</strong></div>
        </div>
    `;
}

function rewardCard(id, badge, type, rewardState) {
    const disabled = !rewardState.available;

    return `
        <article id="${id}" class="${cardClass(rewardState)}">
            <div class="task-head">
                <div class="task-badge">${badge}</div>
                <div>
                    <h2>${rewardState.title}</h2>
                    <p>${rewardState.subtitle}</p>
                </div>
                <span class="state-chip">${stateLabel(rewardState)}</span>
            </div>

            <div class="reward-list">
                ${rewardState.rewards.map(rewardMarkup).join('')}
            </div>

            ${progressMarkup(rewardState)}

            <div class="task-foot">
                <button class="claim-btn" data-collect="${type}" ${disabled ? 'disabled' : ''}>
                    ${rewardState.claimed ? 'Collected' : rewardState.available ? 'Collect Gift' : 'Not Ready'}
                </button>
            </div>
        </article>
    `;
}

function statsCard() {
    const stats = currentState.stats;
    const progress = Math.min((stats.todaySeconds / stats.thresholdSeconds) * 100, 100);

    return `
        <article id="statsCard" class="task-card">
            <div class="task-head">
                <div class="task-badge">HR</div>
                <div>
                    <h2>Playtime</h2>
                    <p>Tracked from character load until disconnect.</p>
                </div>
                <span class="state-chip">${Math.round(progress)}%</span>
            </div>

            <div class="task-foot">
                <div class="meter"><span style="width: ${progress}%"></span></div>
            </div>

            <div class="stat-lines">
                <div class="stat-line"><span>Total played</span><strong>${secondsToClock(stats.totalSeconds)}</strong></div>
                <div class="stat-line"><span>Today played</span><strong>${secondsToClock(stats.todaySeconds)}</strong></div>
                <div class="stat-line"><span>Hour goal</span><strong>${secondsToClock(stats.thresholdSeconds)}</strong></div>
            </div>
        </article>
    `;
}

function render() {
    if (!currentState) return;

    applyLiveTime();

    const anyReady = currentState.login.available || currentState.hour.available;
    statusPill.textContent = anyReady ? 'Gift Ready' : 'Done';

    rewardStack.innerHTML = [
        rewardCard('loginCard', '01', 'login', currentState.login),
        rewardCard('hourCard', '02', 'hour', currentState.hour),
        statsCard()
    ].join('');
}

function showToast(data) {
    toastTitle.textContent = data.title || '1 Hour Gift Ready';
    toastMessage.textContent = data.message || 'Open daily rewards to collect your gift.';

    rewardToast.classList.remove('is-hidden', 'is-visible');
    void rewardToast.offsetWidth;
    rewardToast.classList.add('is-visible');

    if (toastTimer) {
        clearTimeout(toastTimer);
    }

    toastTimer = setTimeout(() => {
        rewardToast.classList.remove('is-visible');
        rewardToast.classList.add('is-hidden');
    }, 4300);
}

document.getElementById('closeBtn').addEventListener('click', () => post('close'));

document.addEventListener('click', (event) => {
    const button = event.target.closest('[data-collect]');
    if (!button) return;

    button.disabled = true;
    post('collect', { rewardType: button.dataset.collect });
});

document.addEventListener('keyup', (event) => {
    if (event.key === 'Escape') {
        post('close');
    }
});

window.addEventListener('message', (event) => {
    const data = event.data || {};

    if (data.ui) {
        if (data.ui.HeaderLabel !== undefined) {
            serverLabel.textContent = data.ui.HeaderLabel;
            serverLabel.classList.toggle('is-hidden', !data.ui.ShowHeaderLabel || !data.ui.HeaderLabel);
        }

        if (data.ui.Title) title.textContent = data.ui.Title;
        if (data.ui.Accent) document.documentElement.style.setProperty('--accent', data.ui.Accent);
    }

    if (data.action === 'notify') {
        resourceName = data.resourceName || resourceName;
        showToast(data);
    }

    if (data.action === 'open') {
        resourceName = data.resourceName || resourceName;
        setCurrentState(data.state);
        app.classList.remove('is-hidden');
        render();
        startLiveTimer();
    }

    if (data.action === 'close') {
        app.classList.add('is-hidden');
        stopLiveTimer();
    }

    if (data.action === 'state') {
        setCurrentState(data.state);
        render();
        if (!app.classList.contains('is-hidden')) {
            startLiveTimer();
        }
    }
});
