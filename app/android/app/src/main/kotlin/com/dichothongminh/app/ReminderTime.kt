package com.dichothongminh.app

import java.util.Calendar
import java.util.Locale

/** Giờ nhắc mỗi ngày, theo giờ của điện thoại. */
const val REMIND_HOUR = 8

/** Lỡ giờ nhắc (máy tắt, hết pin) thì nhắc bù trong ngày, nhưng không muộn hơn giờ này. */
const val LATEST_HOUR = 21

fun dayKey(t: Calendar): String = String.format(Locale.ROOT, "%04d-%02d-%02d", t.get(Calendar.YEAR), t.get(Calendar.MONTH) + 1, t.get(Calendar.DAY_OF_MONTH))

/** Lần nhắc kế tiếp, tính bằng mili giây. [doneDay] là ngày gần nhất đã tới lượt nhắc; bằng [now] nghĩa là nhắc bù ngay. */
fun nextReminder(now: Calendar, doneDay: String?): Long {
    val hour = now.get(Calendar.HOUR_OF_DAY)
    val doneToday = doneDay == dayKey(now)
    if (!doneToday && hour in REMIND_HOUR until LATEST_HOUR) return now.timeInMillis
    val at = now.clone() as Calendar
    if (doneToday || hour >= LATEST_HOUR) at.add(Calendar.DAY_OF_MONTH, 1)
    at.set(Calendar.HOUR_OF_DAY, REMIND_HOUR)
    at.set(Calendar.MINUTE, 0)
    at.set(Calendar.SECOND, 0)
    at.set(Calendar.MILLISECOND, 0)
    return at.timeInMillis
}
