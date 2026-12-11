const KMA_URL =
  'https://apis.data.go.kr/1360000/VilageFcstInfoService_2.0/getVilageFcst';
const DEMO_LOCATIONS = [
  [37.5446, 127.0560],
  [37.5346, 127.0003],
  [37.4979, 127.0276],
  [37.5621, 126.9251],
  [37.5663, 126.9910],
  [37.5805, 126.9690],
];

function koreaDateParts(date) {
  const parts = new Intl.DateTimeFormat('en-CA', {
    timeZone: 'Asia/Seoul',
    year: 'numeric',
    month: '2-digit',
    day: '2-digit',
    hour: '2-digit',
    hourCycle: 'h23',
  }).formatToParts(date);
  return Object.fromEntries(parts.map(({ type, value }) => [type, value]));
}

function latestBaseTime(now = new Date()) {
  const availableAt = new Date(now.getTime() - 10 * 60 * 1000);
  const parts = koreaDateParts(availableAt);
  const issueHours = [2, 5, 8, 11, 14, 17, 20, 23];
  const issueHour = issueHours.filter((hour) => hour <= Number(parts.hour)).pop();
  if (issueHour !== undefined) {
    return { date: `${parts.year}${parts.month}${parts.day}`, time: `${String(issueHour).padStart(2, '0')}00` };
  }

  availableAt.setTime(availableAt.getTime() - 24 * 60 * 60 * 1000);
  const previous = koreaDateParts(availableAt);
  return { date: `${previous.year}${previous.month}${previous.day}`, time: '2300' };
}

function toKmaGrid(latitude, longitude) {
  const pi = Math.asin(1) * 2;
  const degrees = pi / 180;
  const re = 6371.00877 / 5.0;
  const slat1 = 30 * degrees;
  const slat2 = 60 * degrees;
  const olon = 126 * degrees;
  const olat = 38 * degrees;
  const xo = 43;
  const yo = 136;
  const sn = Math.log(Math.cos(slat1) / Math.cos(slat2)) /
    Math.log(Math.tan(pi / 4 + slat2 / 2) / Math.tan(pi / 4 + slat1 / 2));
  const sf = Math.pow(Math.tan(pi / 4 + slat1 / 2), sn) * Math.cos(slat1) / sn;
  const ro = re * sf / Math.pow(Math.tan(pi / 4 + olat / 2), sn);
  let ra = re * sf / Math.pow(Math.tan(pi / 4 + latitude * degrees / 2), sn);
  let theta = longitude * degrees - olon;
  if (theta > pi) theta -= 2 * pi;
  if (theta < -pi) theta += 2 * pi;
  theta *= sn;
  return {
    nx: Math.floor(ra * Math.sin(theta) + xo + 0.5),
    ny: Math.floor(ro - ra * Math.cos(theta) + yo + 0.5),
  };
}

function parseForecast(items, date, time, issuedAt) {
  if (!Array.isArray(items)) return null;
  const day = date.replaceAll('-', '');
  const hour = `${time.split(':')[0].padStart(2, '0')}00`;
  const dayItems = items.filter((item) => item.fcstDate === day);
  if (dayItems.length === 0) return null;

  const candidates = [...new Set(dayItems.map((item) => item.fcstTime))]
    .map((fcstTime) => ({
      fcstTime,
      distance: Math.abs(Number(fcstTime.slice(0, 2)) - Number(hour.slice(0, 2))),
    }))
    .sort((a, b) => a.distance - b.distance);
  const selected = candidates[0];
  if (!selected || selected.distance > 1) return null;
  const values = new Map(dayItems
    .filter((item) => item.fcstTime === selected.fcstTime)
    .map((item) => [item.category, item.fcstValue]));
  const temperature = Number(values.get('TMP'));
  if (!Number.isFinite(temperature)) return null;

  const sky = Number(values.get('SKY'));
  const precipitation = Number(values.get('PTY'));
  const rainChance = Number(values.get('POP'));
  const weatherCode = precipitation > 0
    ? precipitation === 3 ? 71 : precipitation === 4 ? 80 : 61
    : sky === 1 ? 0 : sky === 3 ? 3 : sky === 4 ? 3 : 2;
  return {
    temperature: Math.round(temperature),
    rainChance: Number.isFinite(rainChance) ? Math.round(rainChance) : precipitation > 0 ? 100 : 0,
    weatherCode,
    forecastTime: `${date}T${selected.fcstTime.slice(0, 2)}:00`,
    issuedAt: `${issuedAt.slice(0, 4)}-${issuedAt.slice(4, 6)}-${issuedAt.slice(6, 8)} ${issuedAt.slice(9, 11)}:${issuedAt.slice(11, 13)}`,
    source: 'KMA',
  };
}

function sendJson(res, status, body) {
  res.statusCode = status;
  res.setHeader('Content-Type', 'application/json; charset=utf-8');
  res.setHeader('Access-Control-Allow-Origin', '*');
  res.setHeader('Cache-Control', status === 200
    ? 'public, s-maxage=1800, stale-while-revalidate=3600'
    : 'no-store');
  res.end(JSON.stringify(body));
}

async function handler(req, res) {
  if (req.method === 'OPTIONS') {
    res.statusCode = 204;
    res.setHeader('Access-Control-Allow-Origin', '*');
    res.setHeader('Access-Control-Allow-Methods', 'GET, OPTIONS');
    res.setHeader('Access-Control-Allow-Headers', 'Content-Type');
    return res.end();
  }
  if (req.method !== 'GET') return sendJson(res, 405, { error: 'Method not allowed' });

  const latitude = Number(req.query?.lat);
  const longitude = Number(req.query?.lon);
  const date = String(req.query?.date ?? '');
  const time = String(req.query?.time ?? '');
  if (!Number.isFinite(latitude) || latitude < 32 || latitude > 39.8 ||
      !Number.isFinite(longitude) || longitude < 124 || longitude > 132 ||
      !/^\d{4}-\d{2}-\d{2}$/.test(date) || !/^\d{2}:\d{2}$/.test(time) ||
      Number(time.slice(0, 2)) > 23 || Number(time.slice(3, 5)) > 59) {
    return sendJson(res, 400, { error: 'Invalid forecast location or visit time' });
  }
  const visitDay = new Date(`${date}T00:00:00Z`);
  if (Number.isNaN(visitDay.getTime()) || visitDay.toISOString().slice(0, 10) !== date) {
    return sendJson(res, 400, { error: 'Invalid forecast date' });
  }
  const todayParts = koreaDateParts(new Date());
  const today = `${todayParts.year}-${todayParts.month}-${todayParts.day}`;
  const dayOffset = (visitDay.getTime() - new Date(`${today}T00:00:00Z`).getTime()) /
    (24 * 60 * 60 * 1000);
  if (dayOffset < 0 || dayOffset > 3) {
    return sendJson(res, 400, { error: 'Forecast is available for the next three days' });
  }
  const location = DEMO_LOCATIONS.find(([lat, lon]) =>
    lat.toFixed(4) === latitude.toFixed(4) && lon.toFixed(4) === longitude.toFixed(4));
  if (!location) return sendJson(res, 400, { error: 'Forecast is available for demo restaurants only' });

  const serviceKey = process.env.KMA_SERVICE_KEY;
  if (!serviceKey) return sendJson(res, 503, { error: 'Weather provider is not configured' });

  try {
    const { date: baseDate, time: baseTime } = latestBaseTime();
    const { nx, ny } = toKmaGrid(location[0], location[1]);
    const url = new URL(KMA_URL);
    url.search = new URLSearchParams({
      serviceKey,
      pageNo: '1',
      numOfRows: '1000',
      dataType: 'JSON',
      base_date: baseDate,
      base_time: baseTime,
      nx: String(nx),
      ny: String(ny),
    }).toString();
    const response = await fetch(url, { signal: AbortSignal.timeout(7000) });
    if (!response.ok) return sendJson(res, 502, { error: 'Weather provider request failed' });
    const payload = await response.json();
    const data = payload?.response;
    if (data?.header?.resultCode !== '00') {
      return sendJson(res, 502, { error: 'Weather provider returned an error' });
    }
    const items = data?.body?.items?.item;
    const forecast = parseForecast(items, date, time, `${baseDate} ${baseTime}`);
    if (!forecast) return sendJson(res, 404, { error: 'Forecast not available for this visit time' });
    return sendJson(res, 200, forecast);
  } catch (_) {
    return sendJson(res, 502, { error: 'Weather provider is temporarily unavailable' });
  }
}

module.exports = handler;
module.exports.latestBaseTime = latestBaseTime;
module.exports.toKmaGrid = toKmaGrid;
module.exports.parseForecast = parseForecast;
