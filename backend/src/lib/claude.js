// Hỏi Claude (Anthropic), tính tiền theo lượng dùng.
import Anthropic from '@anthropic-ai/sdk';

export const TIMEOUT_MS = 40_000;

class Unfinished extends Error {}

let client;
/** Kiểm thử thay hàm này để không gọi mạng. */
export const claude = {
  send: (params) => (client ??= new Anthropic({ timeout: TIMEOUT_MS, maxRetries: 1 })).messages.create(params),
};

/** Trả về câu trả lời dạng chữ theo đúng schema. Phần `catalog` ít đổi nên đứng trước và được nhớ đệm. */
export async function askClaude({ model, system, catalog, ask, schema }) {
  const reply = await claude.send({
    model,
    max_tokens: 16_000,
    // Mức thấp nhất cho đỡ tốn; món sai đã có rules/ideas.js loại.
    output_config: { effort: 'low', format: { type: 'json_schema', schema } },
    system: [{ type: 'text', text: system }, ...(catalog ? [{ type: 'text', text: catalog, cache_control: { type: 'ephemeral' } }] : [])],
    messages: [{ role: 'user', content: ask }],
  });
  if (reply.stop_reason !== 'end_turn') throw new Unfinished(`không trả lời trọn vẹn: ${reply.stop_reason}`);
  return reply.content.findLast((b) => b.type === 'text')?.text ?? '';
}

/** Lỗi nói bằng lời, không kèm nội dung lỗi gốc vì trong đó có thể có dữ liệu của người dùng. */
export function claudeTrouble(e) {
  if (e instanceof Unfinished) return e.message;
  if (e instanceof Anthropic.AuthenticationError) return 'khóa không đúng hoặc đã hết hiệu lực, xem lại backend/.env';
  if (e instanceof Anthropic.RateLimitError) return 'đang quá giới hạn số lần gọi';
  if (e instanceof Anthropic.APIConnectionError) return 'không kết nối được';
  if (e instanceof Anthropic.APIError) return `lỗi ${e.status} ${e.type ?? ''}`;
  return null;
}
