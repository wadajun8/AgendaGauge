/**
 * AgendaGauge data feed (JSON v3)
 *
 * 仕様: docs/json-spec.md
 * 手順: docs/setup.md
 *
 * Google カレンダーと Google Tasks を読み、Rainmeter スキン用の JSON を返すウェブアプリ。
 * 合言葉（TOKEN）はスクリプト プロパティに置き、コードには書かない。
 */

const FEED_VERSION = 3;
const TZ = 'Asia/Tokyo';
const CACHE_SECONDS = 60;
const CACHE_KEY = 'feed-v3';
const TASKS_URL = 'https://tasks.google.com/';

// 表示しない予定の種類（集中時間・不在・勤務場所・誕生日）
const HIDDEN_EVENT_TYPES = new Set(['focusTime', 'outOfOffice', 'workingLocation', 'birthday']);

/* ------------------------------------------------------------------ */
/* ウェブアプリの入口                                                   */
/* ------------------------------------------------------------------ */

function doGet(e) {
  const expected = PropertiesService.getScriptProperties().getProperty('TOKEN');
  const given = e && e.parameter ? String(e.parameter.token || '') : '';
  if (!expected || given !== expected) {
    return jsonOutput_(JSON.stringify({ version: FEED_VERSION, error: 'unauthorized' }));
  }

  const cache = CacheService.getScriptCache();
  const cached = cache.get(CACHE_KEY);
  if (cached) return jsonOutput_(cached);

  try {
    const text = JSON.stringify(buildFeed_(new Date()));
    try {
      // CacheService は1件 100KB まで。超えたら保存せずにそのまま返す
      if (Utilities.newBlob(text).getBytes().length < 95000) cache.put(CACHE_KEY, text, CACHE_SECONDS);
    } catch (cacheErr) {
      console.warn(`cache skipped: ${cacheErr}`);
    }
    return jsonOutput_(text);
  } catch (err) {
    console.error(err);
    return jsonOutput_(JSON.stringify({ version: FEED_VERSION, error: 'internal' }));
  }
}

/* ------------------------------------------------------------------ */
/* 手動で実行する関数（エディタの「実行」から使う）                      */
/* ------------------------------------------------------------------ */

/** 新しい合言葉を作って保存し、ログに表示する。古い合言葉は使えなくなる。 */
function setupToken() {
  const token = (Utilities.getUuid() + Utilities.getUuid()).replace(/-/g, '');
  PropertiesService.getScriptProperties().setProperty('TOKEN', token);
  CacheService.getScriptCache().remove(CACHE_KEY);
  console.log('TOKEN: ' + token);
}

/** 保存されている合言葉をログに表示する。 */
function showToken() {
  console.log('TOKEN: ' + PropertiesService.getScriptProperties().getProperty('TOKEN'));
}

/** データが取れるか確かめる（件数と、今日の最初の予定のタイトルだけをログに出す）。 */
function testFeed() {
  const feed = buildFeed_(new Date());
  feed.days.forEach((d) => {
    console.log(`${d.date}: events=${d.events.length}, all_day=${d.all_day.length}` +
      (d.events.length ? `, first="${d.events[0].title}"` : ''));
  });
  console.log(`tasks=${feed.tasks.length}`);
}

/* ------------------------------------------------------------------ */
/* データの組み立て                                                     */
/* ------------------------------------------------------------------ */

function buildFeed_(now) {
  const todayKey = fmt_(now, 'yyyy-MM-dd');
  const todayStart = midnight_(todayKey);
  const tomorrowKey = fmt_(new Date(todayStart.getTime() + 36 * 3600e3), 'yyyy-MM-dd');
  const tomorrowStart = midnight_(tomorrowKey);
  const dayAfterKey = fmt_(new Date(tomorrowStart.getTime() + 36 * 3600e3), 'yyyy-MM-dd');
  const dayAfterStart = midnight_(dayAfterKey);

  const ranges = [
    { key: todayKey, start: todayStart, end: tomorrowStart },
    { key: tomorrowKey, start: tomorrowStart, end: dayAfterStart },
  ];
  const days = ranges.map((r) => ({
    date: r.key,
    label: dayLabel_(r.start),
    day_url: dayUrl_(r.key),
    all_day: [],
    events: [],
  }));

  listCalendars_().forEach((cal, calIndex) => {
    listEvents_(cal.id, todayStart, dayAfterStart).forEach((ev) => {
      if (!isVisible_(ev)) return;
      const title = titleOf_(ev);
      const url = ev.htmlLink || '';

      if (ev.start.date) {
        // 終日予定。end.date はその日を含まない（例：11/30 だけの予定は end.date = 12/01）
        ranges.forEach((r, i) => {
          if (ev.start.date <= r.key && r.key < ev.end.date) {
            days[i].all_day.push({ title, url, order: calIndex });
          }
        });
        return;
      }

      const start = new Date(ev.start.dateTime);
      const end = new Date(ev.end.dateTime);
      ranges.forEach((r, i) => {
        if (start < r.end && end > r.start) {
          days[i].events.push({
            title,
            location: firstLine_(ev.location),
            start: fmt_(start, 'HH:mm'),
            end: fmt_(end, 'HH:mm'),
            start_epoch: Math.floor(start.getTime() / 1000),
            end_epoch: Math.floor(end.getTime() / 1000),
            continued: start < r.start,
            url,
            order: calIndex,
          });
        }
      });
    });
  });

  days.forEach((d) => {
    d.events.sort((a, b) => a.start_epoch - b.start_epoch || a.end_epoch - b.end_epoch || a.order - b.order);
    d.all_day.sort((a, b) => a.order - b.order);
    d.events.forEach((x) => delete x.order);
    d.all_day.forEach((x) => delete x.order);
  });

  return {
    version: FEED_VERSION,
    generated_epoch: Math.floor(now.getTime() / 1000),
    generated_at: fmt_(now, "yyyy-MM-dd'T'HH:mm:ssXXX"),
    timezone: TZ,
    calendar_url: dayUrl_(todayKey),
    tasks_url: TASKS_URL,
    days,
    tasks: listTasks_(),
  };
}

/* ------------------------------------------------------------------ */
/* Google カレンダー                                                    */
/* ------------------------------------------------------------------ */

/** 表示中（チェックが入っている）カレンダー。メインのカレンダーを先頭にする。 */
function listCalendars_() {
  const all = collectPages_((pageToken) =>
    Calendar.CalendarList.list({ minAccessRole: 'reader', maxResults: 250, pageToken }));
  return all
    .filter((c) => c.selected && !c.hidden && !c.deleted)
    .sort((a, b) => (b.primary ? 1 : 0) - (a.primary ? 1 : 0));
}

function listEvents_(calendarId, timeMin, timeMax) {
  try {
    return collectPages_((pageToken) => Calendar.Events.list(calendarId, {
      timeMin: timeMin.toISOString(),
      timeMax: timeMax.toISOString(),
      singleEvents: true,
      orderBy: 'startTime',
      maxResults: 250,
      pageToken,
    }));
  } catch (err) {
    // 1つのカレンダーが読めなくても、ほかのカレンダーは表示する
    console.warn(`calendar skipped: ${err}`);
    return [];
  }
}

function isVisible_(ev) {
  if (ev.status === 'cancelled') return false;
  if (HIDDEN_EVENT_TYPES.has(ev.eventType)) return false;
  const me = (ev.attendees || []).find((a) => a.self);
  if (me && me.responseStatus === 'declined') return false;
  return Boolean(ev.start && ev.end);
}

/* ------------------------------------------------------------------ */
/* Google Tasks                                                         */
/* ------------------------------------------------------------------ */

/** すべてのリストの未完了タスク。期日での絞り込みはスキン側で行う。 */
function listTasks_() {
  const lists = collectPages_((pageToken) => Tasks.Tasklists.list({ maxResults: 100, pageToken }));
  const out = [];
  lists.forEach((list) => {
    const items = collectPages_((pageToken) => Tasks.Tasks.list(list.id, {
      showCompleted: false,
      showDeleted: false,
      showHidden: false,
      maxResults: 100,
      pageToken,
    }));
    items.forEach((t) => {
      const title = String(t.title || '').trim();
      if (!title || t.status === 'completed') return;
      out.push({
        title,
        due: t.due ? String(t.due).slice(0, 10) : '',
        url: t.webViewLink || TASKS_URL,
      });
    });
  });
  return out;
}

/* ------------------------------------------------------------------ */
/* 小さな道具                                                           */
/* ------------------------------------------------------------------ */

function collectPages_(fetchPage) {
  const out = [];
  let pageToken;
  do {
    const res = fetchPage(pageToken) || {};
    (res.items || []).forEach((x) => out.push(x));
    pageToken = res.nextPageToken;
  } while (pageToken);
  return out;
}

function jsonOutput_(text) {
  return ContentService.createTextOutput(text).setMimeType(ContentService.MimeType.JSON);
}

function fmt_(date, pattern) {
  return Utilities.formatDate(date, TZ, pattern);
}

function midnight_(key) {
  return Utilities.parseDate(`${key} 00:00:00`, TZ, 'yyyy-MM-dd HH:mm:ss');
}

function dayLabel_(date) {
  const weekdays = ['MON', 'TUE', 'WED', 'THU', 'FRI', 'SAT', 'SUN'];
  return `${fmt_(date, 'MM.dd')} ${weekdays[Number(fmt_(date, 'u')) - 1]}`;
}

function dayUrl_(key) {
  const [y, m, d] = key.split('-').map(Number);
  return `https://calendar.google.com/calendar/r/day/${y}/${m}/${d}`;
}

function titleOf_(ev) {
  return String(ev.summary || '').trim() || '(no title)';
}

function firstLine_(text) {
  return String(text || '').split(/\r?\n/)[0].trim();
}
