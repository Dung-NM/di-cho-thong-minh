/** Lỗi nghiệp vụ: message viết cho người dùng đọc, code cho app xử lý. */
export class ApiError extends Error {
  constructor(status, code, message, field = null) {
    super(message);
    this.status = status;
    this.code = code;
    this.field = field; // ô nhập bị sai, nếu có
  }
}

export const fail = (status, code, message, field) => {
  throw new ApiError(status, code, message, field);
};
