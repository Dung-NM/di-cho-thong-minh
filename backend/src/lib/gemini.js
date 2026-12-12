// Hỏi Gemini (Google), có bậc miễn phí. Tài liệu: https://ai.google.dev/gemini-api/docs/structured-output
import { setTimeout as sleep } from 'node:timers/promises';
import { config } from '../config.js';
import { TIMEOUT_MS } from './claude.js';

const URL = 'https://generativelanguage.googleapis.com/v1beta/interactions';

class GeminiError extends Error {}

/** Kiểm thử thay hàm này để không gọi mạng. */
export const gemini = {
  send: (body, signal) => fetch(URL, {
    method: 'POST',
    headers: { 'content-type': 'application/json', 'x-goog-api-key': config.ai.geminiKey, 'api-revision': '2026-05-20' },
    body: JSON.stringify(body),
    signal,
  }),
};

/** Trả về câu trả lời dạng chữ theo đúng schema. */
export async function askGemini({ model, system, catalog, ask, schema }) {
  const body = {
    model,
    store: false, // không nhờ Google giữ lại cuộc hỏi đáp
    system_instruction: [system, catalog].filter(Boolean).join('\n\n'),
    input: ask,
    generation_config: { thinking_level: 'low', max_output_tokens: 16_000 },
    response_format: { type: 'text', mime_type: 'application/json', schema },
  };
  const signal = AbortSignal.timeout(TIMEOUT_MS);
  let res = await gemini.send(body, signal);
  if (res.status >= 500) { // máy chủ của Google đang bận: thử thêm đúng một lần
    await sleep(1000);
    res = await gemini.send(body, signal);
  }
  const reply = await res.json().catch(() => null);
  if (!res.ok) throw new GeminiError(troubleOf(res.status, [reply].flat()[0]?.error));
  if (reply?.status !== 'completed') throw new GeminiError(`không trả lời trọn vẹn: ${reply?.status}`);
  const parts = (reply.steps ?? []).filter((s) => s.type === 'model_output').flatMap((s) => s.content ?? []);
  return parts.filter((p) => p.type === 'text').map((p) => p.text).join('');
}

function troubleOf(status, error) {
  const badKey = status === 401 || status === 403 || (Array.isArray(error?.details) && error.details.some((d) => d.reason === 'API_KEY_INVALID'));
  if (badKey) return 'Google không nhận khóa GEMINI_API_KEY, xem lại backend/.env (khóa mới tạo có khi phải chờ một phút)';
  if (status === 429) return 'hết lượt miễn phí của Gemini lúc này, chờ một lát hoặc sang ngày mai';
  if (status === 404) return 'Google không có mẫu này, xem lại AI_MODEL trong backend/.env';
  return `Gemini lỗi ${status}`;
}

export function geminiTrouble(e) {
  if (e instanceof GeminiError) return e.message;
  if (e.name === 'TimeoutError') return 'Gemini trả lời quá lâu';
  if (e instanceof TypeError) return 'không kết nối được tới Gemini';
  return null;
}
