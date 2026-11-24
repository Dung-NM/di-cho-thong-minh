package com.dichothongminh.app

import java.util.Calendar
import java.util.TimeZone
import org.junit.Assert.assertEquals
import org.junit.Test

class ReminderTimeTest {
    private fun at(month: Int, day: Int, hour: Int, minute: Int = 0, year: Int = 2026): Calendar =
        Calendar.getInstance(TimeZone.getTimeZone("Asia/Ho_Chi_Minh")).apply {
            clear()
            set(year, month - 1, day, hour, minute)
        }

    private fun check(now: Calendar, done: String?, want: Calendar) = assertEquals(want.time, java.util.Date(nextReminder(now, done)))

    @Test
    fun `trước 8 giờ thì hẹn 8 giờ hôm nay`() = check(at(12, 27, 7, 59), "2026-12-26", at(12, 27, 8))

    @Test
    fun `hôm nay xong rồi thì hẹn ngày mai, kể cả qua năm mới`() {
        check(at(12, 27, 8, 0), "2026-12-27", at(12, 28, 8))
        check(at(12, 31, 20), "2026-12-31", at(1, 1, 8, year = 2027))
        check(at(12, 27, 1), "2026-12-27", at(12, 28, 8))
    }

    @Test
    fun `lỡ giờ vì tắt máy thì nhắc bù ngay trong ngày`() {
        check(at(12, 27, 10, 30), "2026-12-26", at(12, 27, 10, 30))
        check(at(12, 27, 20, 59), "2026-12-20", at(12, 27, 20, 59))
    }

    @Test
    fun `lỡ giờ mà đã khuya thì để sáng hôm sau`() {
        check(at(12, 27, 21), "2026-12-26", at(12, 28, 8))
        check(at(12, 27, 2), "2026-12-25", at(12, 27, 8))
    }

    @Test
    fun `chưa nhắc lần nào`() = check(at(12, 27, 6), null, at(12, 27, 8))

    @Test
    fun `chỉnh đồng hồ lùi lại thì ngày đó vẫn được nhắc`() = check(at(12, 26, 7), "2026-12-27", at(12, 26, 8))
}
